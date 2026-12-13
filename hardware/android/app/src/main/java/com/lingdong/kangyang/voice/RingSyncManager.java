package com.lingdong.kangyang.voice;

import com.yucheng.ycbtsdk.Constants;
import com.yucheng.ycbtsdk.YCBTClient;

import android.content.Context;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.Collections;
import java.util.HashMap;
import java.util.Map;

/**
 * IZ18 密码校验成功后的后端闭环：自动绑定设备并上报指标。
 *
 * <p>后端契约（FastAPI zhongyi-agentic）：
 * <pre>
 * 1) 登录态 POST /api/v1/devices {member_id,name,platform,device_model,external_id}
 *    → {device, pairing_code}
 * 2) 无登录态 POST /api/v1/devices/pair {pairing_code,external_id}
 *    → {device_id, ingest_token（仅返回一次）, member_id, status:"active"}
 * 3) 无登录态 POST /api/v1/devices/ingest（header X-Device-Token）
 *    {metrics:[{metric_type,value|value_text,unit,start_at,source}], source, data_type}
 *    → {device_id,total,inserted,duplicates,invalid,status}
 * </pre>
 * 绑定信息持久化在 {@link RingDeviceStore}，后续连接直接复用 ingest_token。</p>
 */
public final class RingSyncManager {
    private static final String TAG = "RingSync";
    private static final Handler MAIN = new Handler(Looper.getMainLooper());
    private static volatile boolean syncing;

    public interface Callback {
        /** 同步过程提示（主线程）。 */
        void onStatus(String message);

        /** 上报完成（主线程）；summary 可直接展示。 */
        void onSynced(String summary);

        /** 失败（主线程）。 */
        void onError(String message);
    }

    private RingSyncManager() {
    }

    public static boolean isSyncing() {
        return syncing;
    }

    /**
     * 把一次读到的指标上报后端；若无绑定则先自动创建+配对。
     *
     * @param mac     智能穿戴设备 MAC（绑定 external_id）
     * @param metrics 已按后端白名单构造的指标数组
     */
    public static void sync(Context context, String mac, JSONArray metrics, Callback callback) {
        try {
            RingDeviceStore bound = new RingDeviceStore(context);
            String boundMac = bound.mac();
            if (bound.isBound() && boundMac != null && !boundMac.isEmpty()
                    && mac != null && !boundMac.equalsIgnoreCase(mac)) {
                Log.w(TAG, "sync blocked: boundMac=" + boundMac + " incomingMac=" + mac);
                finishError(context, "当前账号已绑定其他设备，请先在设备页解绑后再同步", callback);
                return;
            }
        } catch (Throwable ignored) {
        }
        if (metrics == null || metrics.length() == 0) {
            post(callback, cb -> cb.onError("没有可上报的数据"));
            return;
        }
        if (syncing) {
            post(callback, cb -> cb.onStatus("上一次同步尚未完成…"));
            return;
        }
        syncing = true;
        Context app = context.getApplicationContext();
        RingDeviceStore store = new RingDeviceStore(app);
        // 手环（C16）当日累计指标做后端校准：把"后端账号当日总和"校正到设备当日累计，
        // 清掉历史上重复上报/多设备相加造成的虚高（实测 4,770 步 vs 手环 ~200 步）。
        if (!store.deviceId().isEmpty() && WearableProfiles.isBandDevice(app)) {
            reconcileDayTotals(app, store, metrics, mac, callback);
            return;
        }
        routeSync(app, store, mac, metrics, callback);
    }

    private static void routeSync(Context app, RingDeviceStore store, String mac,
                                  JSONArray metrics, Callback callback) {
        if (!store.deviceId().isEmpty()) {
            if (!store.ingestToken().isEmpty()) {
                ingest(app, store, metrics, callback, false);
            } else {
                // 换新手机/重装后由 RingDeviceRestore 恢复 device_id 但没有 ingest_token（服务端只返回一次），
                // 直接走登录态 /devices/{id}/sync 兜底，避免重新 POST /devices 建重复设备。
                syncViaBearer(app, store, store.deviceId(), metrics, callback);
            }
        } else {
            bind(app, mac, metrics, callback);
        }
    }

    /**
     * 后端当日累计校准：desired（设备当日累计/绑定后增量）与后端账号当日 sum 的差值作为一条"修正指标"上报。
     *
     * <p>后端对 steps/active_energy/distance 按 sum 聚合，且历史版本存在重复上报整日总量、多设备相加的问题；
     * 仅靠本地增量无法消除已经写入后端的虚高。校准后任何页面读取当日累计都等于设备口径。
     * 修正值允许为负（后端只做数值范围校验），会在明细里留下一条负值修正记录。</p>
     */
    private static void reconcileDayTotals(Context app, RingDeviceStore store, JSONArray metrics,
                                           String mac, Callback callback) {
        String today = java.time.LocalDate.now().toString();
        String totalDate = store.dayTotalDate();
        int desiredSteps = store.dayStepsTotal();
        double desiredKcal = store.dayKcalTotal();
        double desiredDistance = store.dayDistanceTotal();
        if (!today.equals(totalDate) || (desiredSteps < 0 && desiredKcal < 0 && desiredDistance < 0)) {
            routeSync(app, store, mac, metrics, callback);
            return;
        }
        String memberId = new SessionStore(app).memberId();
        if (memberId == null || memberId.trim().isEmpty()) {
            routeSync(app, store, mac, metrics, callback);
            return;
        }
        java.time.OffsetDateTime now = java.time.OffsetDateTime.now();
        String from = now.withHour(0).withMinute(0).withSecond(0).withNano(0)
                .format(java.time.format.DateTimeFormatter.ISO_OFFSET_DATE_TIME);
        String to = now.format(java.time.format.DateTimeFormatter.ISO_OFFSET_DATE_TIME);
        final double[] sums = {-1, -1, -1}; // steps / kcal / km
        fetchTodaySum(app, memberId, "steps", from, to, new SumCallback() {
            @Override public void onSum(double sum) {
                sums[0] = sum;
                fetchTodaySum(app, memberId, "active_energy", from, to, new SumCallback() {
                    @Override public void onSum(double kcal) {
                        sums[1] = kcal;
                        fetchTodaySum(app, memberId, "distance", from, to, new SumCallback() {
                            @Override public void onSum(double distance) {
                                sums[2] = distance;
                                applyCorrections(app, store, metrics, desiredSteps, desiredKcal,
                                        desiredDistance, sums, mac, callback);
                            }

                            @Override public void onError(String message) {
                                Log.w(TAG, "reconcile distance sum failed: " + message);
                                routeSync(app, store, mac, metrics, callback);
                            }
                        });
                    }

                    @Override public void onError(String message) {
                        Log.w(TAG, "reconcile energy sum failed: " + message);
                        routeSync(app, store, mac, metrics, callback);
                    }
                });
            }

            @Override public void onError(String message) {
                Log.w(TAG, "reconcile steps sum failed: " + message);
                routeSync(app, store, mac, metrics, callback);
            }
        });
    }

    private interface SumCallback {
        void onSum(double sum);

        void onError(String message);
    }

    /** 读后端某指标当日 sum（本地时区 0 点→现在）。 */
    private static void fetchTodaySum(Context app, String memberId, String type,
                                      String from, String to, SumCallback callback) {
        String url = "/api/v1/members/" + android.net.Uri.encode(memberId)
                + "/wearables/metrics?metric_type=" + android.net.Uri.encode(type)
                + "&from=" + android.net.Uri.encode(from) + "&to=" + android.net.Uri.encode(to)
                + "&limit=500";
        new ApiClient(app).get(url, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                try {
                    org.json.JSONArray items = data == null ? null : data.optJSONArray("items");
                    if (items == null && data != null) items = data.optJSONArray("data");
                    double sum = 0;
                    if (items != null) {
                        for (int i = 0; i < items.length(); i++) {
                            JSONObject item = items.optJSONObject(i);
                            if (item == null) continue;
                            sum += item.optDouble("value", 0);
                        }
                    }
                    callback.onSum(sum);
                } catch (Throwable e) {
                    callback.onError(e.getClass().getSimpleName());
                }
            }

            @Override public void onError(String message) {
                callback.onError(message);
            }
        });
    }

    /** 用 desired - 后端sum 生成修正指标（可能为负），替换本地增量指标后上报。 */
    private static void applyCorrections(Context app, RingDeviceStore store, JSONArray metrics,
                                         int desiredSteps, double desiredKcal, double desiredDistance,
                                         double[] sums, String mac, Callback callback) {
        try {
            JSONArray corrected = new JSONArray();
            for (int i = 0; i < metrics.length(); i++) {
                JSONObject item = metrics.optJSONObject(i);
                if (item == null) continue;
                String type = item.optString("metric_type", "");
                if ("steps".equals(type) || "active_energy".equals(type) || "distance".equals(type)) {
                    continue; // 用校准值替换
                }
                corrected.put(item);
            }
            String now = java.time.OffsetDateTime.now().format(
                    java.time.format.DateTimeFormatter.ISO_OFFSET_DATE_TIME);
            String source = syncDataType(app);
            if (desiredSteps >= 0) {
                double correction = desiredSteps - sums[0];
                Log.i(TAG, "reconcile steps desired=" + desiredSteps + " backendSum=" + sums[0]
                        + " correction=" + correction);
                if (Math.abs(correction) >= 0.5) {
                    JSONObject m = new JSONObject();
                    m.put("metric_type", "steps");
                    m.put("start_at", now);
                    m.put("source", source);
                    m.put("value", (long) Math.round(correction));
                    m.put("unit", "count");
                    corrected.put(m);
                }
                store.saveUploadedCounter("steps", desiredSteps);
            }
            if (desiredKcal >= 0) {
                double correction = desiredKcal - Math.max(0, sums[1]);
                Log.i(TAG, "reconcile kcal desired=" + desiredKcal + " backendSum=" + sums[1]
                        + " correction=" + correction);
                if (Math.abs(correction) >= 0.05) {
                    JSONObject m = new JSONObject();
                    m.put("metric_type", "active_energy");
                    m.put("start_at", now);
                    m.put("source", source);
                    m.put("value", Math.round(correction * 10) / 10.0);
                    m.put("unit", "kcal");
                    corrected.put(m);
                }
                store.saveUploadedCounter("kcal", desiredKcal);
            }
            if (desiredDistance >= 0) {
                double correction = desiredDistance - Math.max(0, sums[2]);
                Log.i(TAG, "reconcile distance desired=" + desiredDistance + " backendSum=" + sums[2]
                        + " correction=" + correction);
                if (Math.abs(correction) >= 0.005) {
                    JSONObject m = new JSONObject();
                    m.put("metric_type", "distance");
                    m.put("start_at", now);
                    m.put("source", source);
                    m.put("value", Math.round(correction * 100) / 100.0);
                    m.put("unit", "km");
                    corrected.put(m);
                }
                store.saveUploadedCounter("distance", desiredDistance);
            }
            if (corrected.length() == 0) {
                Log.i(TAG, "reconcile: nothing to upload after correction");
                syncing = false;
                post(callback, cb -> cb.onSynced("已同步 0 项（当日累计已校准）"));
                return;
            }
            routeSync(app, store, mac, corrected, callback);
        } catch (Throwable e) {
            Log.w(TAG, "reconcile failed: " + e);
            routeSync(app, store, mac, metrics, callback);
        }
    }

    /** 后端 data_type：玉成戒指单独标记，便于区分 Veepoo 数据。 */
    private static String syncDataType(Context app) {
        try {
            WearableProfile profile = WearableProfiles.current(app);
            if (profile != null && "yucheng".equalsIgnoreCase(profile.protocol)) return "yucheng";
        } catch (Throwable ignored) {
        }
        return WearableProfiles.isBandDevice(app) ? "c16" : "iz18";
    }

    /** 1) 登录态创建设备 2) 无登录态配对换 token 3) 上报。 */
    private static void bind(Context app, String mac, JSONArray metrics, Callback callback) {
        String memberId = new SessionStore(app).memberId();
        if (memberId == null || memberId.trim().isEmpty()) {
            Log.w(TAG, "bind skipped: no member_id");
            finishError(app, "未登录或缺少成员信息，无法绑定智能穿戴设备", callback);
            return;
        }
        post(callback, cb -> cb.onStatus("绑定智能穿戴设备到成员…"));
        // 2026-11-30：支持 IZ18 / C16 等多型号共用一个 Veepoo 协议；型号必须按实连设备写，
        // 否则后端会把 C16 误登记成 IZ18（profile/能力/展示全错）。
        RingDeviceStore preStore = new RingDeviceStore(app);
        String displayName = preStore.displayName();
        if (displayName == null || displayName.isEmpty()) displayName = RingConnectionState.deviceName();
        WearableProfile profile = WearableProfiles.current(app);
        boolean yucheng = profile != null && "yucheng".equalsIgnoreCase(profile.protocol);
        boolean k6 = profile != null && ("coolwear_k6".equalsIgnoreCase(profile.id)
                || "coolwear".equalsIgnoreCase(profile.protocol));
        if (!k6) {
            try {
                String k6Mac = app.getSharedPreferences("k6_connection", Context.MODE_PRIVATE)
                        .getString("mac", "");
                boolean k6Connected = app.getSharedPreferences("k6_connection", Context.MODE_PRIVATE)
                        .getBoolean("connected", false);
                k6 = k6Connected && mac != null && !mac.isEmpty() && mac.equalsIgnoreCase(k6Mac);
            } catch (Throwable ignored) {
            }
        }
        if (!yucheng && !k6) {
            try { yucheng = YCBTClient.connectState() == Constants.BLEState.ReadWriteOK; } catch (Throwable ignored) { }
        }
        final boolean yuchengDevice = yucheng;
        final boolean k6Device = k6;
        String deviceModel = k6Device ? "coolwear_k6"
                : (yucheng ? profile.id : deriveDeviceModel(displayName));
        String platform = k6Device ? "coolwear" : (yucheng ? "yucheng" : "veepoo");
        JSONObject body = new JSONObject();
        try {
            body.put("member_id", memberId);
            body.put("name", displayName);
            body.put("platform", platform);
            body.put("device_model", deviceModel);
            body.put("external_id", mac == null ? "" : mac);
            if (profile != null && !profile.generic && !profile.id.isEmpty()) {
                body.put("profile_id", profile.id);
            }
        } catch (Exception ignored) {
        }
        final String localDisplayName = displayName;
        Log.i(TAG, "bind device name=" + displayName + " platform=" + platform
                + " model=" + deviceModel + " mac=" + mac);
        new ApiClient(app).post("/api/v1/devices", body, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                String pairingCode = data.optString("pairing_code", "");
                if (pairingCode.isEmpty()) {
                    finishError(app, "创建设备未返回配对码", callback);
                    return;
                }
                post(callback, cb -> cb.onStatus("配对智能穿戴设备（自动）…"));
                JSONObject pairBody = new JSONObject();
                try {
                    pairBody.put("pairing_code", pairingCode);
                    pairBody.put("external_id", mac == null ? "" : mac);
                } catch (Exception ignored) {
                }
                ApiClient.requestWithHeaders(app, "POST", "/api/v1/devices/pair", pairBody,
                        Collections.emptyMap(), new ApiClient.JsonCallback() {
                            @Override public void onSuccess(JSONObject pair) {
                                String deviceId = pair.optString("device_id", "");
                                String token = pair.optString("ingest_token", "");
                                if (deviceId.isEmpty() || token.isEmpty()) {
                                    finishError(app, "配对未返回 ingest_token", callback);
                                    return;
                                }
                                RingDeviceStore store = new RingDeviceStore(app);
                                store.saveBinding(deviceId, token, memberId, mac);
                                store.saveBoundAt(System.currentTimeMillis());
                                // 换绑后清掉旧设备的首页/问候快照，避免旧 C16 睡眠/步数继续展示。
                                try {
                                    LocalDataDb.get(app).clearHealthSnapshot(memberId);
                                    LastKnownStore.invalidateWearable(app);
                                    WearableLatest.invalidate();
                                } catch (Throwable ignored) {
                                }
                                // 后端会按 name/model/external_id 解析 profile；保存下来供 UI/读数使用。
                                JSONObject pairDevice = pair.optJSONObject("device");
                                String profileId = pairDevice == null ? "" : pairDevice.optString("profile_id", "");
                                if (profileId.isEmpty()) profileId = pair.optString("profile_id", "");
                                if (k6Device) {
                                    // K6 是客户端内置驱动画像，不能被后端 generic_wearable 降级。
                                    store.saveProfileId("coolwear_k6");
                                    store.saveDisplayName(localDisplayName);
                                    RingConnectionState.setRemembered(app, mac, localDisplayName);
                                } else if (yuchengDevice) {
                                    // 后端当前可能把 YC 识别为 generic_wearable；客户端已内置
                                    // yucheng_ring 画像，必须锁定本地 profile，避免能力/展示/读数链路被降级。
                                    store.saveProfileId("yucheng_ring");
                                } else if (!profileId.isEmpty()) {
                                    store.saveProfileId(profileId);
                                }
                                // 保存后端解析出的展示名（如「C16 智能手环」/「IZ18 智能戒指」），UI 与自动同步都用它。
                                String serverDisplayName = pairDevice == null ? "" : pairDevice.optString("display_name", "");
                                if (serverDisplayName.isEmpty()) serverDisplayName = pairDevice == null ? "" : pairDevice.optString("name", "");
                                if (yuchengDevice) {
                                    // 保留扫描到的真实设备名（YC121 71F2），不要被后端 generic 名覆盖。
                                    store.saveDisplayName(localDisplayName);
                                    RingConnectionState.setRemembered(app, mac, localDisplayName);
                                } else if (!serverDisplayName.isEmpty()) {
                                    store.saveDisplayName(serverDisplayName);
                                    RingConnectionState.setRemembered(app, mac, serverDisplayName);
                                }
                                Log.i(TAG, "ring bound device_id=" + deviceId + " profile=" + profileId
                                        + " model=" + deviceModel + " name=" + serverDisplayName);
                                post(callback, cb -> cb.onStatus("已绑定，正在上报数据…"));
                                ingest(app, store, metrics, callback, false);
                            }

                            @Override public void onError(String message) {
                                finishError(app, "配对失败：" + message, callback);
                            }
                        });
            }

            @Override public void onError(String message) {
                finishError(app, "创建设备失败：" + message, callback);
            }
        });
    }

    private static void ingest(Context app, RingDeviceStore store, JSONArray metrics,
                               Callback callback, boolean retried) {
        JSONObject body = buildIngestBody(app, metrics);
        Map<String, String> headers = new HashMap<>();
        headers.put("X-Device-Token", store.ingestToken());
        new ApiClient(app).postWithHeaders("/api/v1/devices/ingest", body, headers,
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        String status = data.optString("status", "");
                        int inserted = data.optInt("inserted", 0);
                        int duplicates = data.optInt("duplicates", 0);
                        int invalid = data.optInt("invalid", 0);
                        String summary = "已同步 " + inserted + " 项"
                                + (duplicates > 0 ? "（重复 " + duplicates + "）" : "")
                                + (invalid > 0 ? "（无效 " + invalid + "）" : "");
                        RingDeviceStore latest = new RingDeviceStore(app);
                        latest.saveSyncResult(summary, metrics.toString());
                        Log.i(TAG, "ingest ok status=" + status + " inserted=" + inserted
                                + " duplicates=" + duplicates + " invalid=" + invalid);
                        syncing = false;
                        final String finalSummary = summary;
                        MAIN.post(() -> {
                            if (callback != null) callback.onSynced(finalSummary);
                        });
                    }

                    @Override public void onError(String message) {
                        Log.e(TAG, "ingest failed: " + message);
                        if (!retried) {
                            // token 丢失/设备被撤销时不要重建：先用登录态 /devices/{id}/sync 兜底
                            String deviceId = store.deviceId();
                            if (!deviceId.isEmpty()) {
                                syncViaBearer(app, store, deviceId, metrics, callback);
                                return;
                            }
                            new RingDeviceStore(app).clear();
                            bind(app, store.mac(), metrics, callback);
                            return;
                        }
                        finishError(app, "上报失败：" + message, callback);
                    }
                });
    }

    /** 登录态直接往已有设备 /devices/{id}/sync 上报（token 丢失时无需重新配对）。 */
    private static void syncViaBearer(Context app, RingDeviceStore store, String deviceId,
                                      JSONArray metrics, Callback callback) {
        Log.i(TAG, "fallback sync via bearer device_id=" + deviceId);
        JSONObject body = buildIngestBody(app, metrics);
        new ApiClient(app).post("/api/v1/devices/" + deviceId + "/sync", body,
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        int inserted = data.optInt("inserted", 0);
                        int duplicates = data.optInt("duplicates", 0);
                        int invalid = data.optInt("invalid", 0);
                        String summary = "已同步 " + inserted + " 项"
                                + (duplicates > 0 ? "（重复 " + duplicates + "）" : "")
                                + (invalid > 0 ? "（无效 " + invalid + "）" : "");
                        store.saveSyncResult(summary, metrics.toString());
                        Log.i(TAG, "bearer sync ok inserted=" + inserted);
                        syncing = false;
                        String finalSummary = summary;
                        MAIN.post(() -> {
                            if (callback != null) callback.onSynced(finalSummary);
                        });
                    }

                    @Override public void onError(String message) {
                        Log.e(TAG, "bearer sync failed: " + message);
                        finishError(app, "上报失败（token 与登录态均失败）：" + message, callback);
                    }
                });
    }

    /** 从设备显示名推断型号（Veepoo 同协议多型号：IZ18 戒指 / C16 手环）。 */
    private static String deriveDeviceModel(String name) {
        String value = name == null ? "" : name.trim();
        String upper = value.toUpperCase(java.util.Locale.ROOT);
        if (upper.contains("C16")) return "C16";
        if (upper.contains("IZ18")) return "IZ18";
        if (upper.contains("SMART BAND") || upper.contains("SMARTBAND")) return "C16";
        return value.isEmpty() ? "IZ18" : value;
    }

    /**
     * 统一构造上报 body（含电量快照）。
     *
     * <p>2026-12-12：电量必须随上报一起送到后端。否则后端只有"多久没同步"，
     * 没有"电量读数是几点读到的"，就无法判断"设备已失联 6 小时却仍显示 81%"这类
     * 用户现场问题。电量字段缺失时**不带**该键，后端不会覆盖已有值。</p>
     */
    private static JSONObject buildIngestBody(Context app, JSONArray metrics) {
        JSONObject body = new JSONObject();
        try {
            body.put("metrics", metrics);
            body.put("source", "app");
            body.put("data_type", syncDataType(app));
        } catch (Exception ignored) {
        }
        try {
            RingDeviceStore store = new RingDeviceStore(app);
            int percent = store.battery();
            // 2026-12-12（WEAR-006 补漏）：上报前必须过一遍可信度判定。
            // 旧实现只看 `percent > 0`，于是「厂商只给 0–4 格被换算成的假百分比」
            // 和「一周前的旧高值」都会原样写进后端 device_meta，
            // 后端 battery_status() 再正确也没有正确输入可用。
            WearableBattery.Snapshot snap = WearableBattery.snapshot(app);
            WearableBattery.Verdict verdict = WearableBattery.evaluate(
                    snap, store.lastSyncAt(), store.batteryDropAt());
            // 只上报「确实是百分比、且不是长期不动的高值」；STALE 仍上报（带真实时间，
            // 后端会据此判 stale），SUSPECT/UNKNOWN 不上报，避免污染档案。
            boolean reportable = verdict.level == WearableBattery.Level.FRESH
                    || verdict.level == WearableBattery.Level.AGING
                    || verdict.level == WearableBattery.Level.STALE;
            if (reportable && snap.percentMode && percent > 0 && percent <= 100) {
                JSONObject battery = new JSONObject();
                battery.put("percent", percent);
                battery.put("percent_mode", store.batteryPercentMode());
                battery.put("level", store.batteryLevel());
                battery.put("charging", store.batteryCharging());
                long at = store.batteryAt();
                if (at > 0) {
                    battery.put("at", java.time.OffsetDateTime.ofInstant(
                            java.time.Instant.ofEpochMilli(at),
                            java.time.ZoneId.systemDefault())
                            .format(java.time.format.DateTimeFormatter.ISO_OFFSET_DATE_TIME));
                }
                body.put("battery", battery);
            }
        } catch (Throwable e) {
            Log.w(TAG, "battery snapshot attach failed: " + e.getMessage());
        }
        return body;
    }

    private static void finishError(Context app, String message, Callback callback) {        syncing = false;
        MAIN.post(() -> {
            if (callback != null) callback.onError(message);
        });
    }

    private interface PostAction {
        void run(Callback callback);
    }

    private static void post(Callback callback, PostAction action) {
        MAIN.post(() -> {
            if (callback != null) action.run(callback);
        });
    }
}

package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.Intent;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;

import org.json.JSONArray;
import org.json.JSONObject;

/**
 * 换新手机后自动恢复已绑定的智能穿戴设备（P0，2026-11-30 用户需求）。
 *
 * <p>约定：穿戴设备按 MAC 绑定到账号/成员（后端 ``member_devices.external_id`` ↔ ``member_id`` →
 * 家庭 owner account）。本机 ``RingDeviceStore`` 只是缓存：换新手机、重装、退出重登后本地缓存为空，
 * 但后端仍保有绑定。本类在登录后/回前台时调用 ``GET /api/v1/devices?status=active``（登录态）
 * 拉取账号可见设备，把 MAC/名称/设备 ID 恢复到本地，并让 ``RingAutoSync`` 能静默重连、继续上报。</p>
 *
 * <p>2026-12-02 用户反馈：黄磊一直戴 IZ18，但系统按 C16（旧设备，没动）判断久坐。根因是设备恢复只取
 * 列表第一台，不按最近活跃排序；本地已绑定时也从不检查是否有更活跃的设备。现在改为：
 * 按 ``last_metric_at``（其次 last_sync_at/updated_at/created_at）选最近活跃设备；本地设备超过 30 分钟
 * 没有新指标、而另一台 10 分钟内有新指标时自动切换，保证 5 分钟同步链路读取的是用户当前佩戴的设备。</p>
 */
public final class RingDeviceRestore {
    private static final String TAG = "RingRestore";
    private static final Handler MAIN = new Handler(Looper.getMainLooper());
    private static final long RETRY_AFTER_ERROR_MS = 30_000L;
    private static final long RETRY_AFTER_EMPTY_MS = 5 * 60_000L;
    /** 本地已绑定时，多设备活跃度检查的最大频率。 */
    private static final long DEVICE_CHECK_MS = 10 * 60_000L;
    /** 本地设备超过该时长没有新指标，视为可能不是当前佩戴设备。 */
    private static final long LOCAL_STALE_MS = 30 * 60_000L;
    /** 另一台设备在该时间内有新指标，视为当前活跃设备。 */
    private static final long REMOTE_ACTIVE_MS = 10 * 60_000L;
    /** 切换要求远端指标至少比本地新 5 分钟，避免两台都活跃时来回切换。 */
    private static final long ACTIVE_GAP_MS = 5 * 60_000L;

    private static volatile boolean restoring;
    private static volatile long nextAttemptAfterMs;
    private static volatile long nextDeviceCheckMs;

    /** 不可作为"物理穿戴设备"恢复的平台（健康数据导入类，没有真实 MAC）。 */
    private static final String[] NON_PHYSICAL_PLATFORMS = {
            "apple_health", "huawei_health", "health_connect", "import", "webhook", "manual"
    };

    public interface Callback {
        /** 主线程回调；restored=true 时 name 为恢复的设备显示名。 */
        void onDone(boolean restored, String name);
    }

    private RingDeviceRestore() {
    }

    /** 强制尝试（登录成功时调用，可绕过节流）。 */
    public static void restoreAfterLogin(Context context) {
        maybeRestore(context, true, null);
    }

    /**
     * 若本地无绑定则尝试从后端恢复；已绑定时按最近指标时间检查是否需要切换到当前活跃设备。
     *
     * @param force 忽略节流（登录时用 true）
     */
    public static void maybeRestore(Context context, boolean force, Callback callback) {
        final Context app = context == null ? null : context.getApplicationContext();
        if (app == null) {
            post(false, null, callback);
            return;
        }
        WearableDeviceList.ensureActive(app);
        final RingDeviceStore store = new RingDeviceStore(app);
        final SessionStore session = new SessionStore(app);
        final String memberId = session.memberId();
        final boolean hasToken = session.token() != null && !session.token().trim().isEmpty();
        if (!store.deviceId().isEmpty()) {
            long now = System.currentTimeMillis();
            // 已绑定：每 10 分钟核对一次账号下是否出现更活跃的设备（黄磊 IZ18/C16 场景）。
            if (hasToken && memberId != null && !memberId.trim().isEmpty()
                    && (force || now >= nextDeviceCheckMs)) {
                nextDeviceCheckMs = now + DEVICE_CHECK_MS;
                checkAndSwitchActiveDevice(app, store, memberId, callback);
                return;
            }
            // 已绑定但还不知道绑定时间（升级前绑定/旧缓存），补拉一次 created_at。
            if (store.boundAt() <= 0 && (force || now >= nextAttemptAfterMs)) {
                fetchBoundAt(app, store, callback);
            } else {
                post(false, store.displayName(), callback);
            }
            return;
        }
        if (!hasToken) {
            post(false, null, callback);
            return;
        }
        if (memberId == null || memberId.trim().isEmpty()) {
            post(false, null, callback);
            return;
        }
        if (restoring) {
            post(false, null, callback);
            return;
        }
        final long now = System.currentTimeMillis();
        if (!force && now < nextAttemptAfterMs) {
            post(false, null, callback);
            return;
        }
        restoring = true;
        final String lang = new SessionStore(app).language();
        Log.i(TAG, "restore start member=" + memberId + " lang=" + lang);
        new ApiClient(app).get(deviceListPath(lang), new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                seedDevices(app, data == null ? null : data.optJSONArray("items"));
                JSONObject picked = pickDevice(data == null ? null : data.optJSONArray("items"), memberId);
                if (picked == null) {
                    restoring = false;
                    nextAttemptAfterMs = System.currentTimeMillis() + RETRY_AFTER_EMPTY_MS;
                    Log.i(TAG, "no restorable device for member=" + memberId);
                    post(false, null, callback);
                    return;
                }
                String deviceId = picked.optString("id", "");
                String mac = picked.optString("external_id", "").trim();
                String displayName = picked.optString("display_name", "").trim();
                if (displayName.isEmpty()) displayName = picked.optString("name", "").trim();
                String profileId = picked.optString("profile_id", "").trim();
                String boundMember = picked.optString("member_id", "").trim();
                if (deviceId.isEmpty() || mac.isEmpty()) {
                    restoring = false;
                    nextAttemptAfterMs = System.currentTimeMillis() + RETRY_AFTER_EMPTY_MS;
                    Log.w(TAG, "device payload incomplete id=" + deviceId + " mac=" + mac);
                    post(false, null, callback);
                    return;
                }
                // ingest_token 只在配对时明文返回一次；恢复时留空，上传走登录态兜底。
                store.saveBinding(deviceId, "", boundMember.isEmpty() ? memberId : boundMember, mac);
                long boundAt = parseServerTimeMs(picked);
                if (boundAt > 0) store.saveBoundAt(boundAt);
                if (!displayName.isEmpty()) store.saveDisplayName(displayName);
                if (!profileId.isEmpty()) store.saveProfileId(profileId);
                RingConnectionState.setRemembered(app, mac,
                        displayName.isEmpty() ? RingConnectionState.deviceName() : displayName);
                restoring = false;
                Log.i(TAG, "restored device_id=" + deviceId + " mac=" + mac
                        + " name=" + displayName + " member=" + memberId);
                MAIN.post(() -> {
                    try {
                        app.sendBroadcast(new Intent(RingAutoSync.ACTION_RING_SYNCED)
                                .setPackage(app.getPackageName()));
                    } catch (Throwable ignored) {
                    }
                });
                post(true, displayName, callback);
            }

            @Override public void onError(String message) {
                restoring = false;
                nextAttemptAfterMs = System.currentTimeMillis() + RETRY_AFTER_ERROR_MS;
                Log.w(TAG, "restore failed: " + message);
                post(false, null, callback);
            }
        });
    }

    /** 已绑定设备不再是账号里最近活跃的设备时，切换到最近有指标上报的设备。 */
    private static void checkAndSwitchActiveDevice(final Context app, final RingDeviceStore store,
                                                   final String memberId, final Callback callback) {
        if (restoring) {
            post(false, store.displayName(), callback);
            return;
        }
        restoring = true;
        final String localMac = store.mac();
        String lang = new SessionStore(app).language();
        new ApiClient(app).get(deviceListPath(lang), new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                restoring = false;
                JSONArray items = data == null ? null : data.optJSONArray("items");
                seedDevices(app, items);
                JSONObject best = pickDevice(items, memberId);
                if (best == null) {
                    post(false, store.displayName(), callback);
                    return;
                }
                JSONObject localItem = findDevice(items, localMac);
                long bestAt = metricTimeMs(best);
                long localAt = metricTimeMs(localItem);
                long now = System.currentTimeMillis();
                String bestMac = best.optString("external_id", "").trim();
                boolean remoteFresh = bestAt > 0 && now - bestAt <= REMOTE_ACTIVE_MS;
                boolean localMissing = localItem == null;
                boolean localStale = localAt <= 0 || now - localAt > LOCAL_STALE_MS;
                if (!bestMac.isEmpty() && !bestMac.equalsIgnoreCase(localMac)
                        && remoteFresh && (localMissing || (localStale && bestAt - localAt >= ACTIVE_GAP_MS))) {
                    switchDevice(app, store, memberId, best);
                    post(true, store.displayName(), callback);
                } else {
                    Log.i(TAG, "keep device local=" + localMac + " localMetricAt=" + localAt
                            + " best=" + bestMac + " bestMetricAt=" + bestAt);
                    post(false, store.displayName(), callback);
                }
            }

            @Override public void onError(String message) {
                restoring = false;
                Log.w(TAG, "active device check failed: " + message);
                post(false, store.displayName(), callback);
            }
        });
    }

    private static void switchDevice(Context app, RingDeviceStore store, String memberId,
                                     JSONObject device) {
        String deviceId = device.optString("id", "").trim();
        String mac = device.optString("external_id", "").trim();
        String displayName = device.optString("display_name", "").trim();
        if (displayName.isEmpty()) displayName = device.optString("name", "").trim();
        String profileId = device.optString("profile_id", "").trim();
        if (deviceId.isEmpty() || mac.isEmpty()) return;
        String oldMac = store.mac();
        // 先断旧设备，避免新绑定刚写入又被旧连接回调覆盖。
        RingAutoSync.disconnectQuietly(app);
        store.saveBinding(deviceId, "", memberId, mac);
        long boundAt = parseServerTimeMs(device);
        if (boundAt > 0) store.saveBoundAt(boundAt);
        if (!displayName.isEmpty()) store.saveDisplayName(displayName);
        if (!profileId.isEmpty()) store.saveProfileId(profileId);
        RingConnectionState.setRemembered(app, mac,
                displayName.isEmpty() ? RingConnectionState.deviceName() : displayName);
        Log.i(TAG, "switch active device oldMac=" + oldMac + " newMac=" + mac
                + " name=" + displayName + " profile=" + profileId);
        MAIN.post(() -> {
            try {
                app.sendBroadcast(new Intent(RingAutoSync.ACTION_RING_SYNCED)
                        .setPackage(app.getPackageName()));
            } catch (Throwable ignored) {
            }
        });
        // 立刻用新 MAC 尝试一次同步，不让旧设备的 5 分钟同步间隔拖住首帧数据。
        try {
            RingAutoSync.syncNow(app);
        } catch (Throwable e) {
            Log.w(TAG, "syncNow after switch failed: " + e.getMessage());
        }
    }

    private static String deviceListPath(String lang) {
        return "/api/v1/devices?status=active&limit=50&lang="
                + android.net.Uri.encode(lang == null ? "zh-CN" : lang);
    }

    /** 把账号下所有设备回填进多设备列表（token 不在这里，仅本地 active 设备有）。 */
    private static void seedDevices(Context app, JSONArray items) {
        if (items == null) return;
        for (int i = 0; i < items.length(); i++) {
            JSONObject item = items.optJSONObject(i);
            if (item == null) continue;
            String mac = item.optString("external_id", "").trim();
            if (mac.isEmpty()) continue;
            String name = item.optString("display_name", "").trim();
            if (name.isEmpty()) name = item.optString("name", "").trim();
            WearableDeviceList.seed(app, mac,
                    item.optString("profile_id", "").trim(),
                    item.optString("id", "").trim(),
                    name,
                    item.optString("member_id", "").trim(),
                    metricTimeMs(item));
        }
    }

    private static JSONObject findDevice(JSONArray items, String mac) {
        if (items == null || mac == null || mac.isEmpty()) return null;
        for (int i = 0; i < items.length(); i++) {
            JSONObject item = items.optJSONObject(i);
            if (item == null) continue;
            if (mac.equalsIgnoreCase(item.optString("external_id", "").trim())) return item;
        }
        return null;
    }

    /** 最近指标时间：last_metric_at → last_sync_at → updated_at → created_at。 */
    private static long metricTimeMs(JSONObject item) {
        if (item == null) return 0L;
        long at = parseTime(item.optString("last_metric_at", ""));
        if (at <= 0) at = parseTime(item.optString("last_sync_at", ""));
        if (at <= 0) at = parseTime(item.optString("updated_at", ""));
        if (at <= 0) at = parseTime(item.optString("created_at", ""));
        return at;
    }

    private static long parseTime(String raw) {
        if (raw == null || raw.trim().isEmpty()) return 0L;
        String value = raw.trim();
        try {
            return java.time.OffsetDateTime.parse(value).toInstant().toEpochMilli();
        } catch (Throwable ignored) {
        }
        try {
            return java.time.LocalDateTime.parse(value)
                    .toInstant(java.time.ZoneOffset.UTC).toEpochMilli();
        } catch (Throwable ignored) {
        }
        return 0L;
    }

    /** 已绑定但缺 bound_at 时，从后端设备信息补（created_at/paired_at，UTC naive）。 */
    private static void fetchBoundAt(Context app, RingDeviceStore store, Callback callback) {
        final String deviceId = store.deviceId();
        String lang = new SessionStore(app).language();
        Log.i(TAG, "fetch bound_at device=" + deviceId);
        new ApiClient(app).get(deviceListPath(lang), new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                try {
                    JSONArray items = data == null ? null : data.optJSONArray("items");
                    if (items != null) {
                        for (int i = 0; i < items.length(); i++) {
                            JSONObject item = items.optJSONObject(i);
                            if (item == null) continue;
                            if (!deviceId.equals(item.optString("id", ""))) continue;
                            long at = parseServerTimeMs(item);
                            if (at > 0) {
                                store.saveBoundAt(at);
                                Log.i(TAG, "bound_at restored=" + at);
                            }
                            break;
                        }
                    }
                } catch (Throwable e) {
                    Log.w(TAG, "parse bound_at failed: " + e);
                }
                post(false, store.displayName(), callback);
            }

            @Override public void onError(String message) {
                nextAttemptAfterMs = System.currentTimeMillis() + RETRY_AFTER_ERROR_MS;
                Log.w(TAG, "fetch bound_at failed: " + message);
                post(false, store.displayName(), callback);
            }
        });
    }

    /** 服务端时间（UTC naive 或带时区）→ epoch ms；解析失败返回 0。 */
    private static long parseServerTimeMs(JSONObject item) {
        if (item == null) return 0;
        java.util.List<String> candidates = new java.util.ArrayList<>();
        candidates.add(item.optString("created_at", ""));
        JSONObject meta = item.optJSONObject("device_meta");
        if (meta != null) candidates.add(meta.optString("paired_at", ""));
        candidates.add(item.optString("updated_at", ""));
        for (String raw : candidates) {
            long parsed = parseTime(raw);
            if (parsed > 0) return parsed;
        }
        return 0;
    }

    /** 从设备列表里挑最近活跃的一台物理穿戴设备：只恢复当前登录成员名下的设备。 */
    private static JSONObject pickDevice(JSONArray items, String memberId) {
        if (items == null) return null;
        JSONObject best = null;
        long bestAt = -1L;
        for (int i = 0; i < items.length(); i++) {
            JSONObject item = items.optJSONObject(i);
            if (item == null) continue;
            if (!"active".equalsIgnoreCase(item.optString("status", "active"))) continue;
            String mac = item.optString("external_id", "").trim();
            if (mac.isEmpty()) continue;
            String platform = item.optString("platform", "").trim().toLowerCase();
            if (isNonPhysicalPlatform(platform)) continue;
            if (!memberId.equals(item.optString("member_id", "").trim())) continue;
            long at = metricTimeMs(item);
            if (best == null || at > bestAt) {
                best = item;
                bestAt = at;
            }
        }
        // 不跨成员恢复：否则本地绑定成员与当前登录成员不一致，会被 RingSessionGuard 立即清除。
        return best;
    }

    private static boolean isNonPhysicalPlatform(String platform) {
        for (String blocked : NON_PHYSICAL_PLATFORMS) {
            if (blocked.equals(platform)) return true;
        }
        return false;
    }

    private static void post(boolean restored, String name, Callback callback) {
        if (callback == null) return;
        MAIN.post(() -> callback.onDone(restored, name));
    }
}

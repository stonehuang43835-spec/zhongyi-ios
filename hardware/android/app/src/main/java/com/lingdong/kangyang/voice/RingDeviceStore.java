package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;

import org.json.JSONObject;

import java.util.Iterator;
import java.util.Map;

/**
 * IZ18 在后端的绑定信息与最近一次读数/同步结果。
 *
 * <p>绑定流程（后端契约见 docs/android-iz18-real-device-verify.md / _scratch/backend_devices_api.md）：
 * 登录态 POST /api/v1/devices 创建待配对设备拿 pairing_code → 无登录态 POST /api/v1/devices/pair
 * 换 ingest_token → 之后带 X-Device-Token 调 /api/v1/devices/ingest 上报指标。</p>
 */
public final class RingDeviceStore {
    private static final String PREF = "ring_device";
    private static final String KEY_DEVICE_ID = "device_id";
    private static final String KEY_INGEST_TOKEN = "ingest_token";
    private static final String KEY_MEMBER_ID = "member_id";
    private static final String KEY_MAC = "mac";
    private static final String KEY_PROFILE_ID = "profile_id";
    private static final String KEY_DISPLAY_NAME = "display_name";
    private static final String KEY_LAST_SYNC_AT = "last_sync_at";
    private static final String KEY_LAST_SYNC_TEXT = "last_sync_text";
    private static final String KEY_BATTERY = "battery";
    private static final String KEY_LAST_METRICS = "last_metrics";
    private static final String KEY_SLEEP_STRUCTURE = "sleep_structure";
    private static final String KEY_LAST_READ = "last_read";
    private static final String KEY_LAST_SLEEP_DATE = "last_sleep_date";
    private static final String KEY_LAST_SLEEP_MINUTES = "last_sleep_minutes";
    /** 本机/账号真正开始拥有该设备的时间（用于忽略绑定前设备里遗留的历史睡眠/步数）。 */
    private static final String KEY_BOUND_AT = "bound_at";
    /** 设备当日累计（含绑定日"绑定后增量"口径），供首页展示与后端校准。 */
    private static final String KEY_DAY_DATE = "day_total_date";
    private static final String KEY_DAY_STEPS = "day_steps_total";
    private static final String KEY_DAY_KCAL = "day_kcal_total";
    private static final String KEY_DAY_DISTANCE = "day_distance_total";

    private final SharedPreferences prefs;
    private final Context appContext;

    public RingDeviceStore(Context context) {
        this.appContext = context.getApplicationContext();
        this.prefs = appContext.getSharedPreferences(PREF, Context.MODE_PRIVATE);
    }

    /** 解绑/退出登录时清空本机智能穿戴设备绑定与数据，避免新账号复用旧 ingest token。 */
    public synchronized void clearBinding() {
        prefs.edit().clear().apply();
    }

    public String deviceId() { return prefs.getString(KEY_DEVICE_ID, ""); }

    public String ingestToken() { return prefs.getString(KEY_INGEST_TOKEN, ""); }

    public String memberId() { return prefs.getString(KEY_MEMBER_ID, ""); }

    public String mac() { return prefs.getString(KEY_MAC, ""); }

    /** task-74：设备 wardrobe 画像 id（如 veepoo_iz18 / veepoo_c16）。 */
    public String profileId() { return prefs.getString(KEY_PROFILE_ID, ""); }

    public synchronized void saveProfileId(String id) {
        if (id == null) return;
        prefs.edit().putString(KEY_PROFILE_ID, id.trim()).apply();
        WearableDeviceList.capture(appContext, this);
    }

    /** task-68：BLE 广播名/型号（例如 IZ18、C16），供 UI 显示。 */
    public String displayName() {
        String name = prefs.getString(KEY_DISPLAY_NAME, "");
        if (name == null) return "";
        return name.replace(" · Veepoo", "").trim();
    }

    public synchronized void saveDisplayName(String name) {
        if (name == null) return;
        String cleaned = name.replace(" · Veepoo", "").trim();
        if (cleaned.isEmpty()) return;
        prefs.edit().putString(KEY_DISPLAY_NAME, cleaned).apply();
        WearableDeviceList.capture(appContext, this);
    }

    /**
     * 是否已绑定穿戴设备（以账号级设备 ID 为准）。
     *
     * <p>2026-11-30 起：换新手机/重装后由 {@link RingDeviceRestore} 从后端恢复 device_id/mac，
     * 但 ingest_token 明文只在配对时返回一次、恢复时拿不到；因此"已绑定"不能要求 token 非空，
     * 否则新手机永远显示未绑定、也不会自动重连。token 为空时上报走登录态 /devices/{id}/sync 兜底。</p>
     */
    public boolean isBound() {
        return !deviceId().isEmpty();
    }

    /** 本地是否有设备级 ingest_token（仅原配对手机有；恢复/换机后为空）。 */
    public boolean hasIngestToken() {
        return !ingestToken().isEmpty();
    }

    public synchronized void saveBinding(String deviceId, String ingestToken, String memberId, String mac) {
        String previous = prefs.getString(KEY_DEVICE_ID, "");
        boolean changed = deviceId != null && !deviceId.isEmpty()
                && !deviceId.equals(previous);
        SharedPreferences.Editor editor = prefs.edit()
                .putString(KEY_DEVICE_ID, deviceId == null ? "" : deviceId)
                .putString(KEY_INGEST_TOKEN, ingestToken == null ? "" : ingestToken)
                .putString(KEY_MEMBER_ID, memberId == null ? "" : memberId)
                .putString(KEY_MAC, mac == null ? "" : mac);
        if (changed) {
            // 换新设备：必须清掉旧设备的口径，否则 YC 会继承 C16 的睡眠/步数/电量/快照，
            // 首页表现为“YC 步数不对、睡眠不对”。后端历史由账号/设备维度隔离。
            editor.remove(KEY_LAST_READ)
                    .remove(KEY_LAST_METRICS)
                    .remove(KEY_LAST_SLEEP_DATE)
                    .remove(KEY_LAST_SLEEP_MINUTES)
                    .remove(KEY_SLEEP_STRUCTURE)
                    .remove(KEY_DAY_DATE)
                    .remove(KEY_DAY_STEPS)
                    .remove(KEY_DAY_KCAL)
                    .remove(KEY_DAY_DISTANCE)
                    .remove(KEY_LAST_SYNC_AT)
                    .remove(KEY_LAST_SYNC_TEXT)
                    .remove(KEY_BATTERY)
                    .remove("counter_mac")
                    .remove("counter_date")
                    .remove("steps_uploaded")
                    .remove("kcal_uploaded")
                    .remove("distance_uploaded")
                    .remove("capabilities_json");
            editor.putString(KEY_BOUND_AT, String.valueOf(System.currentTimeMillis()));
        } else if (deviceId != null && !deviceId.isEmpty()
                && prefs.getString(KEY_BOUND_AT, "").isEmpty()) {
            editor.putString(KEY_BOUND_AT, String.valueOf(System.currentTimeMillis()));
        }
        editor.apply();
        WearableDeviceList.capture(appContext, this);
    }

    /** 绑定/拥有该设备的起始时间（毫秒）；未知返回 0。 */
    public long boundAt() {
        try {
            return Long.parseLong(prefs.getString(KEY_BOUND_AT, "0"));
        } catch (Throwable ignored) {
            return 0;
        }
    }

    public synchronized void saveBoundAt(long atMs) {
        if (atMs <= 0) return;
        prefs.edit().putString(KEY_BOUND_AT, String.valueOf(atMs)).apply();
    }

    /** 设备当日累计（绑定日 = 绑定后增量；此后 = 设备当日总数）。 */
    public synchronized void saveDayTotals(String date, int steps, double kcal, double distance) {
        prefs.edit()
                .putString(KEY_DAY_DATE, date == null ? "" : date)
                .putString(KEY_DAY_STEPS, String.valueOf(steps))
                .putString(KEY_DAY_KCAL, String.valueOf(kcal))
                .putString(KEY_DAY_DISTANCE, String.valueOf(distance))
                .apply();
        WearableDeviceList.capture(appContext, this);
        // 2026-11-30：手环步数增量作为久坐监测的活动信号（手机传感器无权限时的主通道）。
        try {
            SedentaryReminder.onWearableDaySteps(appContext, steps);
        } catch (Throwable ignored) {
        }
    }

    public String dayTotalDate() { return prefs.getString(KEY_DAY_DATE, ""); }

    public int dayStepsTotal() {
        try {
            return Integer.parseInt(prefs.getString(KEY_DAY_STEPS, "-1"));
        } catch (Throwable ignored) {
            return -1;
        }
    }

    public double dayKcalTotal() {
        try {
            return Double.parseDouble(prefs.getString(KEY_DAY_KCAL, "-1"));
        } catch (Throwable ignored) {
            return -1;
        }
    }

    public double dayDistanceTotal() {
        try {
            return Double.parseDouble(prefs.getString(KEY_DAY_DISTANCE, "-1"));
        } catch (Throwable ignored) {
            return -1;
        }
    }

    public synchronized void saveSyncResult(String summary, String metricsJson) {
        prefs.edit()
                .putString(KEY_LAST_SYNC_AT, String.valueOf(System.currentTimeMillis()))
                .putString(KEY_LAST_SYNC_TEXT, summary == null ? "" : summary)
                .putString(KEY_LAST_METRICS, metricsJson == null ? "" : metricsJson)
                .apply();
        WearableDeviceList.capture(appContext, this);
    }

    public synchronized void saveBattery(int battery) {
        prefs.edit().putInt(KEY_BATTERY, battery).apply();
        WearableDeviceList.capture(appContext, this);
    }

    public int battery() { return prefs.getInt(KEY_BATTERY, -1); }
    /** 保存厂商 SDK 能力快照（JSON），供「设备能力/更多查看」页跨进程展示。 */
    public void saveCapabilities(String json) {
        if (json == null || json.isEmpty()) return;
        prefs.edit().putString("capabilities_json", json).apply();
        WearableDeviceList.capture(appContext, this);
    }

    public String capabilities() {
        return prefs.getString("capabilities_json", "");
    }


    public String lastSyncText() { return prefs.getString(KEY_LAST_SYNC_TEXT, ""); }

    public long lastSyncAt() {
        try {
            return Long.parseLong(prefs.getString(KEY_LAST_SYNC_AT, "0"));
        } catch (Throwable ignored) {
            return 0L;
        }
    }

    public String lastMetricsJson() { return prefs.getString(KEY_LAST_METRICS, ""); }

    /** 保存最近一次睡眠结构（总/深/浅/清醒次数，分钟）供智能穿戴设备页展示。 */
    public synchronized void saveSleepStructure(int totalMinutes, int deepMinutes, int lightMinutes, int wakeCount) {
        saveSleepStructure(totalMinutes, deepMinutes, lightMinutes, wakeCount, "", "", -1);
    }

    /** 保存最近一次睡眠结构（总/深/浅/清醒次数、入睡/醒来时间）供详情页展示。 */
    public synchronized void saveSleepStructure(int totalMinutes, int deepMinutes, int lightMinutes, int wakeCount,
                                                String sleepDown, String sleepUp) {
        saveSleepStructure(totalMinutes, deepMinutes, lightMinutes, wakeCount, sleepDown, sleepUp, -1);
    }

    /**
     * 保存最近一次睡眠结构；{@code remMinutes >= 0} 时额外写入 {@code rem}（快速眼动分钟）。
     * 旧调用方不传 rem 时保持原有 JSON 字段，不会把旧数据读坏。
     */
    public synchronized void saveSleepStructure(int totalMinutes, int deepMinutes, int lightMinutes, int wakeCount,
                                                String sleepDown, String sleepUp, int remMinutes) {
        JSONObject data = new JSONObject();
        try {
            data.put("total", totalMinutes);
            data.put("deep", deepMinutes);
            data.put("light", lightMinutes);
            data.put("wake", wakeCount);
            if (remMinutes >= 0) data.put("rem", remMinutes);
            if (sleepDown != null && !sleepDown.isEmpty()) data.put("down", sleepDown);
            if (sleepUp != null && !sleepUp.isEmpty()) data.put("up", sleepUp);
            data.put("at", System.currentTimeMillis());
        } catch (Exception ignored) {
        }
        prefs.edit().putString(KEY_SLEEP_STRUCTURE, data.toString()).apply();
    }

    /** 最近一次睡眠结构；无数据返回 null。 */
    public JSONObject sleepStructure() {
        String raw = prefs.getString(KEY_SLEEP_STRUCTURE, "");
        if (raw == null || raw.isEmpty()) return null;
        try {
            return new JSONObject(raw);
        } catch (Exception e) {
            return null;
        }
    }

    /** 最近一次上报的睡眠日期与分钟数，用于跨同步去重（同一天同一份睡眠不重复上报）。 */
    public String lastSleepDate() { return prefs.getString(KEY_LAST_SLEEP_DATE, ""); }

    public int lastSleepMinutes() { return prefs.getInt(KEY_LAST_SLEEP_MINUTES, -1); }

    public synchronized void saveSleepSnapshot(String date, int minutes) {
        prefs.edit().putString(KEY_LAST_SLEEP_DATE, date == null ? "" : date)
                .putInt(KEY_LAST_SLEEP_MINUTES, minutes).apply();
    }

    /** 最近一次读数快照：心率/血压/血氧/HRV/体温/压力/MET（本地，用于智能穿戴设备页与主页一致性核对）。 */
    public synchronized void saveLastRead(JSONObject snapshot) {
        prefs.edit().putString(KEY_LAST_READ, snapshot == null ? "" : snapshot.toString()).apply();
        WearableDeviceList.capture(appContext, this);
    }

    public JSONObject lastRead() {
        String raw = prefs.getString(KEY_LAST_READ, "");
        if (raw == null || raw.isEmpty()) return null;
        try {
            return new JSONObject(raw);
        } catch (Exception e) {
            return null;
        }
    }

    // ---- 累计型指标（步数/活动能量/距离）当日去重计数 ----
    // 智能穿戴设备读的是「当日累计值」，后端对 steps/active_energy/distance 按 sum 聚合；
    // 若每次同步都上传当日累计值会重复累加，所以这里记录已上传的当日累计值，
    // 每次只上传增量（delta），后端 sum 后正好等于当日真实累计。

    public String counterDate() { return prefs.getString("counter_date", ""); }

    /** 最近一次实时点测完成时间（毫秒），用于自动同步时判断是否需要再点测。 */
    public long measurementAt() {
        try {
            return Long.parseLong(prefs.getString("measurement_at", "0"));
        } catch (Throwable ignored) {
            return 0;
        }
    }

    public synchronized void saveMeasurementAt(long atMs) {
        prefs.edit().putString("measurement_at", String.valueOf(atMs)).apply();
    }

    /** 累计指标基线所属设备 MAC：换设备（IZ18↔C16）时必须重置基线，避免旧设备计数压住新设备步数。 */
    public String counterMac() { return prefs.getString("counter_mac", ""); }

    public synchronized void saveCounterMac(String mac) {
        prefs.edit().putString("counter_mac", mac == null ? "" : mac).apply();
    }

    /** 换日时清零当日计数（步数/能量/距离重新从 0 开始累计）。 */
    public synchronized void resetCounters(String date) {
        resetCounters(date, null);
    }

    public synchronized void resetCounters(String date, String mac) {
        prefs.edit()
                .putString("counter_date", date == null ? "" : date)
                .putString("counter_mac", mac == null ? "" : mac)
                .putString("steps_uploaded", "0")
                .putString("kcal_uploaded", "0")
                .putString("distance_uploaded", "0")
                .apply();
    }

    public double uploadedCounter(String metric) {
        try {
            return Double.parseDouble(prefs.getString(metric + "_uploaded", "0"));
        } catch (Throwable ignored) {
            return 0;
        }
    }

    public synchronized void saveUploadedCounter(String metric, double value) {
        prefs.edit().putString(metric + "_uploaded", String.valueOf(value)).apply();
    }

    public synchronized void clear() {
        prefs.edit().clear().apply();
    }

    /** 多设备列表用：当前设备全部键值的完整快照（类型保持）。 */
    public synchronized JSONObject snapshotAll() {
        JSONObject out = new JSONObject();
        try {
            for (Map.Entry<String, ?> entry : prefs.getAll().entrySet()) {
                Object value = entry.getValue();
                if (value == null) continue;
                if (value instanceof String) out.put(entry.getKey(), value);
                else if (value instanceof Integer) out.put(entry.getKey(), value);
                else if (value instanceof Long) out.put(entry.getKey(), value);
                else if (value instanceof Float) out.put(entry.getKey(), value);
                else if (value instanceof Boolean) out.put(entry.getKey(), value);
                else out.put(entry.getKey(), String.valueOf(value));
            }
        } catch (Throwable ignored) {
        }
        return out;
    }

    /** 多设备切换用：把目标设备快照写回当前扁平 store。 */
    public synchronized void applySnapshot(JSONObject snapshot) {
        if (snapshot == null) return;
        SharedPreferences.Editor editor = prefs.edit().clear();
        Iterator<String> keys = snapshot.keys();
        while (keys.hasNext()) {
            String key = keys.next();
            Object value = snapshot.opt(key);
            if (value == null) continue;
            if (value instanceof String) editor.putString(key, (String) value);
            else if (value instanceof Integer) editor.putInt(key, (Integer) value);
            else if (value instanceof Long) editor.putLong(key, (Long) value);
            else if (value instanceof Float) editor.putFloat(key, (Float) value);
            else if (value instanceof Boolean) editor.putBoolean(key, (Boolean) value);
            else if (value instanceof Number) editor.putString(key, String.valueOf(value));
        }
        editor.apply();
    }
}

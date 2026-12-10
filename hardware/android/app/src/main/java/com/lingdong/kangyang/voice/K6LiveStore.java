package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;
import android.util.Log;

import org.json.JSONArray;
import org.json.JSONObject;

import java.time.OffsetDateTime;
import java.time.format.DateTimeFormatter;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * K6 实时数据快照：K6Session 的 SDK 回调写入这里，统一驱动再从快照读。
 *
 * <p>只保存“最近一次实时值”，不做绑定/凭据；绑定与上报由 WearableSyncPipeline 负责。</p>
 */
public final class K6LiveStore {
    private static final String TAG = "K6LiveStore";
    private static final String PREF = "k6_live";
    private static final String KEY_METRICS = "metrics";
    private static final String KEY_BATTERY = "battery";
    private static final String KEY_AT = "updated_at";
    private static final DateTimeFormatter ISO = DateTimeFormatter.ISO_OFFSET_DATE_TIME;
    private static final Pattern NUM = Pattern.compile("-?\\d+(?:\\.\\d+)?");

    private K6LiveStore() {
    }

    private static SharedPreferences prefs(Context context) {
        return context.getApplicationContext().getSharedPreferences(PREF, Context.MODE_PRIVATE);
    }

    /** K6Session 回调调用：把中文标签实时值转成统一指标。 */
    public static synchronized void update(Context context, String key, String value) {
        if (context == null || key == null || value == null) return;
        try {
            if ("电量".equals(key)) {
                int battery = (int) number(value);
                if (battery > 0 && battery <= 100) {
                    prefs(context).edit().putInt(KEY_BATTERY, battery)
                            .putLong(KEY_AT, System.currentTimeMillis()).apply();
                }
                return;
            }
            JSONArray metrics = load(context);
            String now = OffsetDateTime.now().format(ISO);
            if ("心率".equals(key)) {
                upsert(metrics, metric("heart_rate", number(value), "bpm", now));
            } else if ("血氧".equals(key)) {
                upsert(metrics, metric("spo2", number(value), "%", now));
            } else if ("HRV".equals(key)) {
                upsert(metrics, metric("hrv", number(value), "ms", now));
            } else if ("压力".equals(key)) {
                upsert(metrics, metric("stress", number(value), "", now));
            } else if ("体温".equals(key)) {
                upsert(metrics, metric("temperature", number(value), "°C", now));
            } else if ("步数".equals(key)) {
                upsert(metrics, metric("steps", number(value), "count", now));
            } else if ("血压".equals(key)) {
                String[] parts = value.split("/");
                if (parts.length == 2) {
                    double sys = number(parts[0]);
                    double dia = number(parts[1]);
                    JSONObject bp = new JSONObject();
                    bp.put("metric_type", "blood_pressure");
                    bp.put("systolic", sys);
                    bp.put("diastolic", dia);
                    bp.put("value_text", ((int) sys) + "/" + ((int) dia));
                    bp.put("unit", "mmHg");
                    bp.put("start_at", now);
                    bp.put("source", "coolwear");
                    upsert(metrics, bp);
                }
            } else if ("活动".equals(key)) {
                Matcher m = Pattern.compile("([\\d.]+)\\s*kcal\\s*·\\s*([\\d.]+)\\s*m").matcher(value);
                if (m.find()) {
                    upsert(metrics, metric("active_energy", parse(m.group(1)), "kcal", now));
                    upsert(metrics, metric("distance", parse(m.group(2)) / 1000.0, "km", now));
                }
            } else if ("睡眠".equals(key)) {
                Matcher m = Pattern.compile("(\\d+)\\s*分钟").matcher(value);
                if (m.find()) {
                    int minutes = (int) parse(m.group(1));
                    JSONObject sleep = metric("sleep", Math.round(minutes / 6.0) / 10.0, "h", now);
                    sleep.put("value_text", value);
                    upsert(metrics, sleep);
                }
            } else {
                return;
            }
            prefs(context).edit().putString(KEY_METRICS, metrics.toString())
                    .putLong(KEY_AT, System.currentTimeMillis()).apply();
        } catch (Throwable e) {
            Log.w(TAG, "update failed key=" + key + ": " + e.getMessage());
        }
    }

    public static synchronized JSONArray snapshot(Context context) {
        if (context == null) return new JSONArray();
        try {
            String raw = prefs(context).getString(KEY_METRICS, "");
            if (raw == null || raw.isEmpty()) return new JSONArray();
            return new JSONArray(raw);
        } catch (Throwable e) {
            return new JSONArray();
        }
    }

    public static synchronized int battery(Context context) {
        if (context == null) return -1;
        return prefs(context).getInt(KEY_BATTERY, -1);
    }

    public static synchronized long updatedAt(Context context) {
        if (context == null) return 0L;
        return prefs(context).getLong(KEY_AT, 0L);
    }

    public static synchronized void clear(Context context) {
        if (context == null) return;
        prefs(context).edit().clear().apply();
    }

    private static JSONArray load(Context context) {
        try {
            String raw = prefs(context).getString(KEY_METRICS, "");
            if (raw == null || raw.isEmpty()) return new JSONArray();
            return new JSONArray(raw);
        } catch (Throwable e) {
            return new JSONArray();
        }
    }

    private static JSONObject metric(String type, double value, String unit, String at) throws Exception {
        JSONObject m = new JSONObject();
        m.put("metric_type", type);
        m.put("value", value);
        if (unit != null && !unit.isEmpty()) m.put("unit", unit);
        m.put("start_at", at);
        m.put("source", "coolwear");
        return m;
    }

    private static void upsert(JSONArray metrics, JSONObject metric) throws Exception {
        String type = metric.optString("metric_type", "");
        for (int i = metrics.length() - 1; i >= 0; i--) {
            JSONObject old = metrics.optJSONObject(i);
            if (old != null && type.equals(old.optString("metric_type", ""))) {
                metrics.remove(i);
            }
        }
        metrics.put(metric);
    }

    private static double number(String text) {
        Matcher m = NUM.matcher(text == null ? "" : text);
        return m.find() ? parse(m.group()) : 0;
    }

    private static double parse(String text) {
        try {
            return Double.parseDouble(text);
        } catch (Throwable ignored) {
            return 0;
        }
    }
}

package com.lingdong.kangyang.voice;

import android.util.Log;

import org.json.JSONArray;
import org.json.JSONObject;

import java.time.OffsetDateTime;
import java.time.format.DateTimeFormatter;

/**
 * 统一指标契约：所有驱动读到的指标都先过这里，再进入上报/落库/页面。
 *
 * <p>规则集中在一处，新 SDK 不再自己写单位/范围/时间校验。</p>
 */
public final class MetricContract {
    private static final String TAG = "MetricContract";
    private static final DateTimeFormatter ISO = DateTimeFormatter.ISO_OFFSET_DATE_TIME;

    private MetricContract() {
    }

    /** 过滤非法指标；返回可直接 ingest 的新数组。 */
    public static JSONArray sanitize(JSONArray input, String defaultSource) {
        JSONArray out = new JSONArray();
        if (input == null) return out;
        for (int i = 0; i < input.length(); i++) {
            JSONObject raw = input.optJSONObject(i);
            JSONObject clean = clean(raw, defaultSource);
            if (clean != null) out.put(clean);
        }
        if (out.length() != input.length()) {
            Log.w(TAG, "sanitize dropped=" + (input.length() - out.length())
                    + " kept=" + out.length() + " source=" + defaultSource);
        }
        return out;
    }

    public static JSONObject clean(JSONObject raw, String defaultSource) {
        if (raw == null) return null;
        try {
            String type = raw.optString("metric_type", raw.optString("type", "")).trim();
            if (!isKnownType(type)) return null;

            JSONObject m = new JSONObject();
            m.put("metric_type", type);
            String source = raw.optString("source", defaultSource == null ? "" : defaultSource).trim();
            if (!source.isEmpty()) m.put("source", source);

            String startAt = raw.optString("start_at", "").trim();
            if (startAt.isEmpty() || !isIso(startAt)) {
                startAt = OffsetDateTime.now().format(ISO);
            }
            m.put("start_at", startAt);

            String unit = raw.optString("unit", "").trim();
            if (!unit.isEmpty()) m.put("unit", unit);

            if ("blood_pressure".equals(type)) {
                double sys = raw.optDouble("systolic", 0);
                double dia = raw.optDouble("diastolic", 0);
                String text = raw.optString("value_text", "").trim();
                if (sys <= 0 || dia <= 0) {
                    String[] parts = text.split("/");
                    if (parts.length == 2) {
                        sys = parseDouble(parts[0]);
                        dia = parseDouble(parts[1]);
                    }
                }
                if (sys < 60 || sys > 260 || dia < 30 || dia > 160 || dia >= sys) return null;
                m.put("systolic", sys);
                m.put("diastolic", dia);
                m.put("value_text", text.isEmpty() ? ((int) sys + "/" + (int) dia) : text);
                return m;
            }

            double value = raw.optDouble("value", Double.NaN);
            if (Double.isNaN(value)) return null;
            if (!inRange(type, value)) return null;
            m.put("value", value);
            String valueText = raw.optString("value_text", "").trim();
            if (!valueText.isEmpty()) m.put("value_text", valueText);
            return m;
        } catch (Throwable e) {
            Log.w(TAG, "clean metric failed: " + e.getMessage());
            return null;
        }
    }

    public static boolean isKnownType(String type) {
        switch (type) {
            case "heart_rate":
            case "blood_pressure":
            case "spo2":
            case "hrv":
            case "stress":
            case "temperature":
            case "sleep":
            case "steps":
            case "active_energy":
            case "distance":
            case "met":
                return true;
            default:
                return false;
        }
    }

    private static boolean inRange(String type, double value) {
        switch (type) {
            case "heart_rate": return value >= 30 && value <= 210;
            case "spo2": return value >= 1 && value <= 100;
            case "hrv": return value >= 1 && value <= 300;
            case "stress": return value > 0 && value <= 100;
            case "temperature": return value >= 30 && value <= 45;
            case "sleep": return value >= 0 && value <= 24;
            case "steps": return value >= 0;
            case "active_energy": return value >= 0;
            case "distance": return value >= 0;
            case "met": return value > 0 && value <= 25;
            default: return false;
        }
    }

    private static boolean isIso(String text) {
        try {
            OffsetDateTime.parse(text);
            return true;
        } catch (Throwable ignored) {
            return false;
        }
    }

    private static double parseDouble(String text) {
        try {
            return Double.parseDouble(text.trim());
        } catch (Throwable ignored) {
            return 0;
        }
    }

    /** 框架自测：合法指标保留、越界指标丢弃、血压文本解析、start_at/source 补齐。 */
    public static String selfTest() {
        int pass = 0;
        int total = 0;
        try {
            total++;
            if (clean(metric("heart_rate", 72, "bpm"), "iz18") != null) pass++;

            total++;
            if (clean(metric("heart_rate", 300, "bpm"), "iz18") == null) pass++;

            total++;
            JSONObject bp = new JSONObject();
            bp.put("metric_type", "blood_pressure");
            bp.put("value_text", "117/84");
            bp.put("unit", "mmHg");
            if (clean(bp, "yucheng") != null) pass++;

            total++;
            JSONObject badBp = new JSONObject();
            badBp.put("metric_type", "blood_pressure");
            badBp.put("systolic", 300);
            badBp.put("diastolic", 200);
            if (clean(badBp, "yucheng") == null) pass++;

            total++;
            if (clean(metric("temperature", 20, "°C"), "coolwear") == null) pass++;

            total++;
            JSONObject fixed = clean(metric("steps", 10, "count"), "c16");
            if (fixed != null && !fixed.optString("start_at", "").isEmpty()
                    && "c16".equals(fixed.optString("source", ""))) pass++;
        } catch (Throwable e) {
            return "FAIL " + e.getMessage();
        }
        return pass == total ? "PASS " + pass + "/" + total : "FAIL " + pass + "/" + total;
    }

    private static JSONObject metric(String type, double value, String unit) throws Exception {
        JSONObject m = new JSONObject();
        m.put("metric_type", type);
        m.put("value", value);
        m.put("unit", unit);
        return m;
    }
}

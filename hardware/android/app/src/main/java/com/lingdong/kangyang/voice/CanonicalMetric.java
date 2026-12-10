package com.lingdong.kangyang.voice;

import org.json.JSONObject;

/** 统一指标模型：驱动读取结果的类型化表示，最终仍序列化为 ingest JSON。 */
public final class CanonicalMetric {
    public String type;
    public double value;
    public double systolic;
    public double diastolic;
    public String valueText;
    public String unit;
    public String source;
    public String startAt;

    public static CanonicalMetric from(JSONObject raw) {
        if (raw == null) return null;
        CanonicalMetric m = new CanonicalMetric();
        m.type = raw.optString("metric_type", raw.optString("type", ""));
        m.value = raw.optDouble("value", Double.NaN);
        m.systolic = raw.optDouble("systolic", 0);
        m.diastolic = raw.optDouble("diastolic", 0);
        m.valueText = raw.optString("value_text", "");
        m.unit = raw.optString("unit", "");
        m.source = raw.optString("source", "");
        m.startAt = raw.optString("start_at", "");
        return m;
    }

    public JSONObject toJson() {
        JSONObject m = new JSONObject();
        try {
            m.put("metric_type", type);
            if ("blood_pressure".equals(type)) {
                m.put("systolic", systolic);
                m.put("diastolic", diastolic);
                if (valueText != null && !valueText.isEmpty()) m.put("value_text", valueText);
            } else if (!Double.isNaN(value)) {
                m.put("value", value);
                if (valueText != null && !valueText.isEmpty()) m.put("value_text", valueText);
            }
            if (unit != null && !unit.isEmpty()) m.put("unit", unit);
            if (source != null && !source.isEmpty()) m.put("source", source);
            if (startAt != null && !startAt.isEmpty()) m.put("start_at", startAt);
        } catch (Throwable ignored) {
        }
        return m;
    }
}

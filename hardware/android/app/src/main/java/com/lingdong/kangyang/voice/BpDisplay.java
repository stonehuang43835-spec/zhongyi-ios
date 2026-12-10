package com.lingdong.kangyang.voice;

import android.content.Context;

import org.json.JSONObject;

/** 血压展示统一口径：档案最新值 + 个人校准后的最终结果。 */
public final class BpDisplay {
    private BpDisplay() {
    }

    /** 对 "117/84" 这类档案文本应用个人校准；未校准时原样返回。 */
    public static String calibrated(Context context, String valueText) {
        if (valueText == null) return "";
        String text = valueText.trim();
        if (text.isEmpty()) return "";
        try {
            return new BpCalibrationStore(context).applyToText(text);
        } catch (Throwable ignored) {
            return text;
        }
    }

    /** 从 summary 的 blood_pressure_latest（必要时回退 types.blood_pressure）取档案最新并校准。 */
    public static String fromSummary(Context context, JSONObject latest, JSONObject types) {
        String text = "";
        if (latest != null) {
            text = latest.optString("value_text", "").trim();
            if (text.isEmpty()) {
                int sys = latest.optInt("systolic", 0);
                int dia = latest.optInt("diastolic", 0);
                if (sys > 0) text = sys + "/" + dia;
            }
        }
        if (text.isEmpty() && types != null) {
            JSONObject item = types.optJSONObject("blood_pressure");
            if (item != null) text = item.optString("value_text", "").trim();
        }
        return calibrated(context, text);
    }
}

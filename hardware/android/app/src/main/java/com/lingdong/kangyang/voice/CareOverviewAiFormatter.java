package com.lingdong.kangyang.voice;

import android.content.Context;

import org.json.JSONArray;
import org.json.JSONObject;

/**
 * 把 /health-overview/ai 的原始响应格式化成「档案页 AI 综合解读」文本。
 * 边界预取和页面实时请求共用同一格式，避免两套文案。
 */
public final class CareOverviewAiFormatter {
    private CareOverviewAiFormatter() {
    }

    public static String build(Context context, JSONObject data) {
        if (context == null || data == null) return "";
        StringBuilder text = new StringBuilder(context.getString(R.string.care_overview_ai_title)).append("\n");
        appendLine(text, DisplayText.clean(data.optString("overall", "")));
        appendLabeled(text, context.getString(R.string.care_overview_ai_body),
                data.optString("body_quality", ""));
        appendLabeled(text, context.getString(R.string.care_overview_ai_situation),
                data.optString("situation", ""));
        String findings = joinArray(data.optJSONArray("key_findings"), "\n");
        if (!findings.isEmpty()) {
            text.append("\n").append(context.getString(R.string.care_overview_ai_findings))
                    .append("\n").append(findings);
        }
        String watch = joinArray(data.optJSONArray("watch_items"), "\n");
        if (!watch.isEmpty()) {
            text.append("\n").append(context.getString(R.string.care_overview_ai_watch))
                    .append("\n").append(watch);
        }
        String suggestions = joinArray(data.optJSONArray("suggestions"), "\n");
        if (!suggestions.isEmpty()) {
            text.append("\n").append(context.getString(R.string.care_overview_ai_advice))
                    .append("\n").append(suggestions);
        }
        String disclaimer = DisplayText.clean(data.optString("disclaimer", ""));
        if (!disclaimer.isEmpty()) text.append("\n").append(disclaimer);
        return text.toString();
    }

    private static void appendLine(StringBuilder text, String value) {
        String clean = DisplayText.clean(value);
        if (!clean.isEmpty()) text.append(clean).append("\n");
    }

    private static void appendLabeled(StringBuilder text, String label, String value) {
        String clean = DisplayText.clean(value);
        if (clean.isEmpty()) return;
        text.append("\n").append(label).append("\n").append(clean);
    }

    private static String joinArray(JSONArray array, String separator) {
        if (array == null) return "";
        StringBuilder out = new StringBuilder();
        for (int i = 0; i < array.length(); i++) {
            String value = DisplayText.clean(array.optString(i, ""));
            if (value.isEmpty()) continue;
            if (out.length() > 0) out.append(separator);
            out.append(value);
        }
        return out.toString();
    }
}

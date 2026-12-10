package com.lingdong.kangyang.voice;

import android.content.Context;

import org.json.JSONObject;

/** 自动把指标数据/解读写入健康档案事件（无需用户点击）。 */
public final class HealthArchiveAuto {
    private static final String PREF = "health_archive_auto";

    private HealthArchiveAuto() {
    }

    public static void save(Context context, String eventType, String title, String summary,
                            JSONObject details, String dedupeKey) {
        if (context == null) return;
        String memberId = new SessionStore(context).memberId();
        if (memberId == null || memberId.isEmpty()) return;
        String safeSummary = summary == null ? "" : summary.trim();
        if (safeSummary.isEmpty()) return;
        if (dedupeKey != null && !dedupeKey.isEmpty()) {
            String last = context.getSharedPreferences(PREF, Context.MODE_PRIVATE)
                    .getString(dedupeKey, "");
            if (safeSummary.equals(last)) return;
            context.getSharedPreferences(PREF, Context.MODE_PRIVATE).edit()
                    .putString(dedupeKey, safeSummary).apply();
        }
        try {
            JSONObject payload = new JSONObject();
            payload.put("event_type", eventType == null ? "auto_analysis" : eventType);
            payload.put("title", title == null ? "健康解读" : title);
            payload.put("summary", safeSummary.length() > 1900 ? safeSummary.substring(0, 1900) : safeSummary);
            payload.put("event_time", java.time.OffsetDateTime.now().format(
                    java.time.format.DateTimeFormatter.ISO_OFFSET_DATE_TIME));
            if (details != null) payload.put("details", details);
            payload.put("source_type", "app_auto");
            new ApiClient(context).post("/api/v1/records/members/" + memberId + "/events", payload,
                    new ApiClient.JsonCallback() {
                        @Override public void onSuccess(JSONObject data) {
                        }

                        @Override public void onError(String message) {
                        }
                    });
        } catch (Exception ignored) {
        }
    }
}

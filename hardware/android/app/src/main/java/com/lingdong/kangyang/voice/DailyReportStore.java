package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;

import org.json.JSONArray;
import org.json.JSONObject;

import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

/**
 * 每日情况上报本地状态（task-35）。
 *
 * <p>保存离线草稿、今日是否已上报、最近一次上报内容（用于首页摘要 chips），
 * 以及久坐提醒的最近活动时间/通知去重时间。仅本地缓存，服务端为准。</p>
 */
public final class DailyReportStore {
    private static final String PREFS = "daily_report_local";
    private static final String KEY_DRAFT = "draft";
    private static final String KEY_LAST_REPORT = "last_report";
    private static final String KEY_LAST_DATE = "last_date";

    private DailyReportStore() {
    }

    public static String today() {
        return new SimpleDateFormat("yyyy-MM-dd", Locale.CHINA).format(new Date());
    }

    public static String memberKey(Context context) {
        String memberId = new SessionStore(context).memberId();
        return memberId == null ? "" : memberId;
    }

    /** 保存离线草稿（JSON）。 */
    public static void saveDraft(Context context, JSONObject draft) {
        if (context == null || draft == null) return;
        prefs(context).edit().putString(KEY_DRAFT + "|" + memberKey(context), draft.toString())
                .putString(KEY_DRAFT + "_date|" + memberKey(context), draft.optString("report_date", today()))
                .apply();
    }

    public static JSONObject loadDraft(Context context) {
        try {
            String raw = prefs(context).getString(KEY_DRAFT + "|" + memberKey(context), null);
            if (raw == null) return null;
            String date = prefs(context).getString(KEY_DRAFT + "_date|" + memberKey(context), "");
            if (!today().equals(date)) return null;
            return new JSONObject(raw);
        } catch (Exception ignored) {
            return null;
        }
    }

    public static void clearDraft(Context context) {
        prefs(context).edit()
                .remove(KEY_DRAFT + "|" + memberKey(context))
                .remove(KEY_DRAFT + "_date|" + memberKey(context))
                .apply();
    }

    /** 保存成功后记录最近一次上报（含日期），首页据此显示已上报摘要。 */
    public static void markSaved(Context context, JSONObject report) {
        if (context == null || report == null) return;
        prefs(context).edit()
                .putString(KEY_LAST_REPORT + "|" + memberKey(context), report.toString())
                .putString(KEY_LAST_DATE + "|" + memberKey(context), today())
                .apply();
    }

    public static boolean reportedToday(Context context) {
        return today().equals(prefs(context).getString(KEY_LAST_DATE + "|" + memberKey(context), ""));
    }

    public static JSONObject lastReport(Context context) {
        try {
            String raw = prefs(context).getString(KEY_LAST_REPORT + "|" + memberKey(context), null);
            return raw == null ? null : new JSONObject(raw);
        } catch (Exception ignored) {
            return null;
        }
    }

    /** 首页摘要：如「3 餐 · 散步 30 分钟 · 无不适」。 */
    public static String summaryText(Context context) {
        if (!reportedToday(context)) return "";
        JSONObject report = lastReport(context);
        if (report == null) return "";
        StringBuilder builder = new StringBuilder();
        JSONObject meals = report.optJSONObject("meals");
        if (meals != null) {
            int count = 0;
            for (String key : new String[]{"breakfast", "lunch", "dinner", "snacks"}) {
                if (!meals.optString(key, "").trim().isEmpty()) count++;
            }
            if (count > 0) {
                builder.append(context.getString(R.string.dr_summary_meals, count));
            }
        }
        JSONArray activities = report.optJSONArray("activities");
        if (activities != null && activities.length() > 0) {
            JSONObject first = activities.optJSONObject(0);
            if (first != null) {
                if (builder.length() > 0) builder.append(" · ");
                int duration = first.optInt("duration_min", 0);
                builder.append(first.optString("name", ""));
                if (duration > 0) builder.append(' ').append(context.getString(R.string.dr_minutes, duration));
            }
        }
        JSONArray symptoms = report.optJSONArray("symptoms");
        if (symptoms != null && symptoms.length() > 0) {
            JSONObject first = symptoms.optJSONObject(0);
            if (first != null) {
                if (builder.length() > 0) builder.append(" · ");
                builder.append(first.optString("name", ""));
            }
        } else if (report.optBoolean("no_discomfort", false)) {
            if (builder.length() > 0) builder.append(" · ");
            builder.append(context.getString(R.string.dr_symptom_none));
        }
        return builder.toString();
    }

    private static SharedPreferences prefs(Context context) {
        return context.getApplicationContext().getSharedPreferences(PREFS, Context.MODE_PRIVATE);
    }
}

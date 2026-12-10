package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;

import org.json.JSONObject;

import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

/**
 * AI 栏目的 2 小时时段缓存标记（2026-12-02 用户强制规则）。
 *
 * <p>每个 AI 分析栏目（康养准则、AI 今日行动、首页问候、健康概览、AI 解读）都必须在
 * 每个 2 小时时段边界前 1 分钟由后台预取一次；预取结果落在本地快照里，并在这里标记
 * “这份快照属于哪个 slot / 哪一天”。页面读取时只有 slot/date 与当前时段一致才直接展示，
 * 否则才补一次请求。这样到点后自动展示最新预取结果，不会每 10 分钟重复触发 AI 分析。</p>
 */
public final class AiSlotCache {
    private static final String PREF = "ai_slot_cache";
    /** 标记超过 6 小时视为无效，避免跨天/服务重启后误用。 */
    private static final long MAX_MARK_AGE_MS = 6 * 60 * 60 * 1000L;

    public static final String KIND_GUIDANCE = "daily_guidance";
    public static final String KIND_INTERVENTION = "intervention_today";
    public static final String KIND_MORNING = "home_morning";
    public static final String KIND_HEALTH_OVERVIEW = "health_overview";
    public static final String KIND_CARE_OVERVIEW = "care_overview";

    private AiSlotCache() {
    }

    public static String healthOverviewAiKind(String lang) {
        return "health_overview_ai_" + (lang == null || lang.isEmpty() ? "zh-CN" : lang);
    }

    public static String careOverviewAiKind(String lang) {
        return "care_overview_ai_" + (lang == null || lang.isEmpty() ? "zh-CN" : lang);
    }

    /** 后台预取成功后调用：标记这份快照属于哪个目标时段。 */
    public static void mark(Context context, String memberId, String kind,
                            int slot, String slotDate, long savedAt) {
        if (context == null || memberId == null || memberId.isEmpty()
                || kind == null || kind.isEmpty()) return;
        try {
            JSONObject json = new JSONObject();
            json.put("slot", GuidanceSlot.clamp(slot));
            json.put("date", slotDate == null ? "" : slotDate);
            json.put("at", savedAt > 0 ? savedAt : System.currentTimeMillis());
            prefs(context).edit().putString(key(memberId, kind), json.toString()).apply();
        } catch (Throwable ignored) {
        }
    }

    /** 页面自己请求成功后调用：标记为当前时段。 */
    public static void markCurrent(Context context, String memberId, String kind) {
        mark(context, memberId, kind, GuidanceSlot.indexNow(), today(), System.currentTimeMillis());
    }

    /** 当前 slot/date 是否已有预取（或页面生成）的快照。 */
    public static boolean isCurrentSlot(Context context, String memberId, String kind) {
        if (context == null || memberId == null || memberId.isEmpty()
                || kind == null || kind.isEmpty()) return false;
        try {
            String raw = prefs(context).getString(key(memberId, kind), "");
            if (raw == null || raw.isEmpty()) return false;
            JSONObject json = new JSONObject(raw);
            int slot = json.optInt("slot", -1);
            String date = json.optString("date", "");
            long at = json.optLong("at", 0L);
            if (slot < 0 || !today().equals(date)) return false;
            if (at <= 0 || System.currentTimeMillis() - at > MAX_MARK_AGE_MS) return false;
            return slot == GuidanceSlot.indexNow();
        } catch (Throwable ignored) {
            return false;
        }
    }

    public static long markedAt(Context context, String memberId, String kind) {
        try {
            String raw = prefs(context).getString(key(memberId, kind), "");
            if (raw == null || raw.isEmpty()) return 0L;
            return new JSONObject(raw).optLong("at", 0L);
        } catch (Throwable ignored) {
            return 0L;
        }
    }

    private static String today() {
        return new SimpleDateFormat("yyyy-MM-dd", Locale.CHINA).format(new Date());
    }

    private static String key(String memberId, String kind) {
        return memberId + "|" + kind;
    }

    private static SharedPreferences prefs(Context context) {
        return context.getApplicationContext().getSharedPreferences(PREF, Context.MODE_PRIVATE);
    }
}

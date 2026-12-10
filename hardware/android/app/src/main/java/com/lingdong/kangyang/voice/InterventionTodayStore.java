package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;

import org.json.JSONObject;

import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

/**
 * AI 今日行动本地缓存 + 连续完成天数（task-93）。
 *
 * <p>接口失败时用最近一次成功数据渲染（标注更新时间）；连续天数按本机完成记录保守累计，
 * 不伪造后端未提供的 streak 数据。</p>
 */
public final class InterventionTodayStore {
    private static final String PREF = "intervention_today_cache";
    private static final SimpleDateFormat DATE =
            new SimpleDateFormat("yyyy-MM-dd", Locale.CHINA);

    private InterventionTodayStore() {
    }

    private static SharedPreferences prefs(Context context) {
        return context.getApplicationContext().getSharedPreferences(PREF, Context.MODE_PRIVATE);
    }

    public static String today() {
        return DATE.format(new Date());
    }

    public static JSONObject get(Context context, String memberId) {
        if (memberId == null || memberId.isEmpty()) return null;
        try {
            String raw = prefs(context).getString("data_" + memberId, "");
            if (!raw.isEmpty()) {
                JSONObject cached = new JSONObject(raw);
                // 旧安装只有 prefs 缓存：首次读取时补写 SQLite ai_data 表，保证全局快照规则。
                if (LocalDataDb.get(context).getAiData(memberId, "intervention_today") == null) {
                    if (!cached.has("saved_at")) {
                        cached.put("saved_at", prefs(context).getLong("saved_at_" + memberId, 0L));
                    }
                    LocalDataDb.get(context).putAiData(memberId, "intervention_today", cached,
                            System.currentTimeMillis());
                }
                return cached;
            }
        } catch (Exception ignored) {
        }
        // 兼容清 prefs/换进程：回读 SQLite ai_data 表，保证登录后先有内容。
        return LocalDataDb.get(context).getAiData(memberId, "intervention_today");
    }

    public static long savedAt(Context context, String memberId) {
        long prefsAt = prefs(context).getLong("saved_at_" + memberId, 0L);
        if (prefsAt > 0) return prefsAt;
        JSONObject db = LocalDataDb.get(context).getAiData(memberId, "intervention_today");
        return db == null ? 0L : db.optLong("saved_at", 0L);
    }

    public static void save(Context context, String memberId, JSONObject data) {
        if (context == null || memberId == null || memberId.isEmpty() || data == null) return;
        try {
            JSONObject copy = new JSONObject(data.toString());
            copy.put("date", today());
            long now = System.currentTimeMillis();
            copy.put("saved_at", now);
            prefs(context).edit()
                    .putString("data_" + memberId, copy.toString())
                    .putString("cache_date_" + memberId, today())
                    .putLong("saved_at_" + memberId, now)
                    .apply();
            LocalDataDb.get(context).putAiData(memberId, "intervention_today", copy, now);
        } catch (Exception ignored) {
        }
    }

    /** 连续完成天数（本机 done 落点）：今天已完成不重复累计。 */
    public static int streak(Context context, String memberId) {
        return prefs(context).getInt("streak_" + memberId, 0);
    }

    public static int recordAction(Context context, String memberId, String action) {
        if (context == null || memberId == null || memberId.isEmpty()) return 0;
        if (!"done".equals(action)) return streak(context, memberId);
        String today = today();
        String lastDate = prefs(context).getString("streak_date_" + memberId, "");
        int count = prefs(context).getInt("streak_" + memberId, 0);
        if (today.equals(lastDate)) return count;
        String yesterday = DATE.format(new Date(System.currentTimeMillis() - 86400000L));
        int next = yesterday.equals(lastDate) ? count + 1 : 1;
        prefs(context).edit()
                .putInt("streak_" + memberId, next)
                .putString("streak_date_" + memberId, today)
                .apply();
        return next;
    }
}

package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;

import org.json.JSONObject;

import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

/**
 * 近 7 天饮食预警趋势（本地，不上传）。
 *
 * <p>只记录"哪天需要留意/优先处理"，不保存完整餐食内容；用于首页与上报页提示
 * “最近是不是经常踩到同样的雷”，避免单次提醒过后就忘。</p>
 */
public final class MealReviewStore {
    private static final String PREFS = "meal_review_history";
    private static final String PREFIX = "day_";

    private MealReviewStore() {
    }

    public static void record(Context context, MealGuard.Result result) {
        if (context == null || result == null || !result.hasMeals) return;
        try {
            SharedPreferences p = prefs(context);
            JSONObject item = new JSONObject();
            item.put("level", result.level);
            item.put("count", result.findings.size());
            item.put("summary", DisplayText.brief(result.summary, 40));
            p.edit().putString(PREFIX + today(), item.toString()).apply();
            prune(p);
        } catch (Throwable ignored) {
        }
    }

    /** 最近 days 天中，有多少天达到“需要留意/优先处理”。 */
    public static int warningDays(Context context, int days) {
        if (context == null) return 0;
        try {
            SharedPreferences p = prefs(context);
            int count = 0;
            SimpleDateFormat fmt = new SimpleDateFormat("yyyy-MM-dd", Locale.CHINA);
            long now = System.currentTimeMillis();
            for (int i = 0; i < Math.max(1, days); i++) {
                String date = fmt.format(new Date(now - i * 86400000L));
                String raw = p.getString(PREFIX + date, null);
                if (raw == null) continue;
                int level = new JSONObject(raw).optInt("level", 0);
                if (level >= MealGuard.LEVEL_WARN) count++;
            }
            return count;
        } catch (Throwable ignored) {
            return 0;
        }
    }

    public static String trendLine(Context context) {
        int days = warningDays(context, 7);
        if (days <= 0) return "";
        return "近 7 天有 " + days + " 天饮食需要留意；连续多天出现同类问题，建议下一周重点调整。";
    }

    private static void prune(SharedPreferences p) {
        try {
            long cutoff = System.currentTimeMillis() - 14 * 86400000L;
            SimpleDateFormat fmt = new SimpleDateFormat("yyyy-MM-dd", Locale.CHINA);
            for (String key : p.getAll().keySet()) {
                if (!key.startsWith(PREFIX)) continue;
                try {
                    long at = fmt.parse(key.substring(PREFIX.length())).getTime();
                    if (at < cutoff) p.edit().remove(key).apply();
                } catch (Throwable ignored) {
                }
            }
        } catch (Throwable ignored) {
        }
    }

    private static String today() {
        return new SimpleDateFormat("yyyy-MM-dd", Locale.CHINA).format(new Date());
    }

    private static SharedPreferences prefs(Context context) {
        return context.getApplicationContext()
                .getSharedPreferences(PREFS, Context.MODE_PRIVATE);
    }
}

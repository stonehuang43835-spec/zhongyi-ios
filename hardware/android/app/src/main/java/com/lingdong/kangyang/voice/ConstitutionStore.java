package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;

import org.json.JSONArray;
import org.json.JSONObject;

/**
 * 27 题快速体质倾向测评的本地结果（每种体质 3 题，5 级评分）。
 *
 * <p>只存本地：当前后端没有结构化体质量表接口；页面读取时与穿戴/档案规则分按 70/30 融合。
 * 结果不是国家标准量表，仅作康养参考。</p>
 */
public final class ConstitutionStore {
    private static final String PREF = "constitution_test";

    public static final String[] TYPES = {
            "平和质", "气虚质", "阳虚质", "阴虚质", "痰湿质", "湿热质", "血瘀质", "气郁质", "特禀质"
    };

    private ConstitutionStore() {
    }

    public static void save(Context context, String memberId, int[] scores, long at) {
        if (context == null || scores == null || scores.length != TYPES.length) return;
        JSONObject data = new JSONObject();
        try {
            JSONArray array = new JSONArray();
            for (int score : scores) array.put(score);
            data.put("scores", array);
            data.put("at", at > 0 ? at : System.currentTimeMillis());
            data.put("member_id", memberId == null ? "" : memberId);
        } catch (Exception ignored) {
        }
        prefs(context).edit().putString(key(memberId), data.toString()).apply();
    }

    public static JSONObject load(Context context, String memberId) {
        if (context == null) return null;
        String raw = prefs(context).getString(key(memberId), "");
        if (raw == null || raw.isEmpty()) return null;
        try {
            return new JSONObject(raw);
        } catch (Exception e) {
            return null;
        }
    }

    /** 9 项分数；没有测评返回 null。 */
    public static int[] scores(Context context, String memberId) {
        JSONObject data = load(context, memberId);
        if (data == null) return null;
        JSONArray array = data.optJSONArray("scores");
        if (array == null || array.length() != TYPES.length) return null;
        int[] scores = new int[TYPES.length];
        for (int i = 0; i < scores.length; i++) {
            scores[i] = Math.max(0, Math.min(100, array.optInt(i, 0)));
        }
        return scores;
    }

    public static long takenAt(Context context, String memberId) {
        JSONObject data = load(context, memberId);
        return data == null ? 0L : data.optLong("at", 0L);
    }

    public static void clear(Context context, String memberId) {
        if (context == null) return;
        prefs(context).edit().remove(key(memberId)).apply();
    }

    private static String key(String memberId) {
        return (memberId == null || memberId.isEmpty() ? "default" : memberId) + "|scores";
    }

    private static SharedPreferences prefs(Context context) {
        return context.getApplicationContext().getSharedPreferences(PREF, Context.MODE_PRIVATE);
    }
}

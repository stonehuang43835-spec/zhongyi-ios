package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;

import org.json.JSONArray;
import org.json.JSONObject;

/** 跟练视频历史：记录用户点开过的免费视频链接，供「我的康养」回看。 */
public final class ExerciseVideoStore {
    private static final String PREF = "exercise_video_history";
    private static final String KEY = "items";
    private static final int MAX = 30;

    private ExerciseVideoStore() {
    }

    public static void record(Context context, String title, String url) {
        if (context == null || url == null || url.trim().isEmpty()) return;
        SharedPreferences prefs = context.getApplicationContext()
                .getSharedPreferences(PREF, Context.MODE_PRIVATE);
        JSONArray old = history(context);
        JSONArray next = new JSONArray();
        try {
            JSONObject item = new JSONObject();
            item.put("title", title == null ? "跟练视频" : title);
            item.put("url", url);
            item.put("at", System.currentTimeMillis());
            next.put(item);
            for (int i = 0; i < old.length() && next.length() < MAX; i++) {
                JSONObject row = old.optJSONObject(i);
                if (row == null || url.equals(row.optString("url"))) continue;
                next.put(row);
            }
        } catch (Exception ignored) {
        }
        prefs.edit().putString(KEY, next.toString()).apply();
    }

    public static JSONArray history(Context context) {
        if (context == null) return new JSONArray();
        String raw = context.getApplicationContext()
                .getSharedPreferences(PREF, Context.MODE_PRIVATE).getString(KEY, "[]");
        try {
            return new JSONArray(raw == null || raw.isEmpty() ? "[]" : raw);
        } catch (Exception ignored) {
            return new JSONArray();
        }
    }
}

package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;

/** 每个账号/成员自定义唤醒词与结束语；默认“你好小安”/“本轮结束”。 */
public final class WakePhraseStore {
    public static final String DEFAULT_WAKE = "你好小安";
    public static final String DEFAULT_END = "本轮结束";
    private static final String PREF = "wake_phrases";

    private WakePhraseStore() {
    }

    private static SharedPreferences prefs(Context context) {
        String member = new SessionStore(context.getApplicationContext()).memberId();
        return context.getApplicationContext()
                .getSharedPreferences(PREF + "_" + (member == null ? "" : member), Context.MODE_PRIVATE);
    }

    public static String wake(Context context) {
        if (context == null) return DEFAULT_WAKE;
        String value = prefs(context).getString("wake", "").trim();
        return value.isEmpty() ? DEFAULT_WAKE : value;
    }

    public static String end(Context context) {
        if (context == null) return DEFAULT_END;
        String value = prefs(context).getString("end", "").trim();
        return value.isEmpty() ? DEFAULT_END : value;
    }

    /** 登录态下从账号偏好拉取并覆盖本机；失败保留本机设置。 */
    public static void syncFromServer(final android.content.Context context, final Runnable after) {
        if (context == null) return;
        new ApiClient(context).get("/api/v1/users/preferences", new ApiClient.JsonCallback() {
            @Override public void onSuccess(org.json.JSONObject data) {
                try {
                    String w = data == null ? "" : data.optString("wake_word", "").trim();
                    String e = data == null ? "" : data.optString("end_phrase", "").trim();
                    if (w.length() >= 2 && e.length() >= 2) save(context, w, e);
                } catch (Throwable ignored) {
                }
                if (after != null) after.run();
            }
            @Override public void onError(String message) {
                if (after != null) after.run();
            }
        });
    }

    public static void saveToServer(Context context, String wake, String end) {
        if (context == null) return;
        try {
            org.json.JSONObject body = new org.json.JSONObject();
            body.put("wake_word", wake);
            body.put("end_phrase", end);
            new ApiClient(context).patch("/api/v1/users/preferences", body,
                    new ApiClient.JsonCallback() {
                        @Override public void onSuccess(org.json.JSONObject data) { }
                        @Override public void onError(String message) { }
                    });
        } catch (Throwable ignored) {
        }
    }

    public static void save(Context context, String wake, String end) {
        if (context == null) return;
        String w = wake == null ? "" : wake.trim();
        String e = end == null ? "" : end.trim();
        if (w.isEmpty()) w = DEFAULT_WAKE;
        if (e.isEmpty()) e = DEFAULT_END;
        prefs(context).edit().putString("wake", w).putString("end", e).apply();
    }
}

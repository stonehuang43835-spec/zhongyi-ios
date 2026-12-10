package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;
import android.widget.Toast;

import org.json.JSONObject;

import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

/** 午睡检测：13:00–17:00 用智能穿戴设备/手环睡眠记录检测，检测到后提示已记录。 */
public final class DailyCareMonitor {
    private static final String PREF = "daily_care_monitor";
    private static final String KEY_NAP_DATE = "nap_date";

    private DailyCareMonitor() {
    }

    public static void checkNap(Context context) {
        if (context == null) return;
        int hour = java.util.Calendar.getInstance().get(java.util.Calendar.HOUR_OF_DAY);
        if (hour < 13 || hour > 17) return;
        String today = new SimpleDateFormat("yyyy-MM-dd", Locale.CHINA).format(new Date());
        SharedPreferences sp = context.getApplicationContext().getSharedPreferences(PREF, Context.MODE_PRIVATE);
        if (today.equals(sp.getString(KEY_NAP_DATE, ""))) return;
        if (new SessionStore(context).token().trim().isEmpty()) return;
        new ApiClient(context).get("/api/v1/daily-care/nap-status", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                if (data == null || !data.optBoolean("detected", false)) return;
                sp.edit().putString(KEY_NAP_DATE, today).apply();
                try {
                    android.os.Handler main = new android.os.Handler(android.os.Looper.getMainLooper());
                    main.post(() -> Toast.makeText(context.getApplicationContext(),
                            "智能穿戴设备/手环检测到午睡，已自动记录", Toast.LENGTH_LONG).show());
                } catch (Throwable ignored) {
                }
            }

            @Override public void onError(String message) {
            }
        });
    }
}

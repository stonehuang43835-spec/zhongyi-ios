package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;

import org.json.JSONArray;

import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

/** 康养提醒本地状态：今日日程、睡眠状态。 */
public final class ReminderStore {
    private static final String PREF = "reminder_store";
    private static final String KEY_SCHEDULE = "schedule_json";
    private static final String KEY_SCHEDULE_DATE = "schedule_date";
    private static final String KEY_SLEEP_MODE = "sleep_mode";
    private static final String KEY_SLEEP_DATE = "sleep_date";

    private final SharedPreferences prefs;

    public ReminderStore(Context context) {
        prefs = context.getApplicationContext().getSharedPreferences(PREF, Context.MODE_PRIVATE);
    }

    private String today() {
        return new SimpleDateFormat("yyyy-MM-dd", Locale.CHINA).format(new Date());
    }

    public synchronized void saveSchedule(JSONArray items) {
        prefs.edit()
                .putString(KEY_SCHEDULE, items == null ? "[]" : items.toString())
                .putString(KEY_SCHEDULE_DATE, today())
                .apply();
    }

    public JSONArray schedule() {
        try {
            return new JSONArray(prefs.getString(KEY_SCHEDULE, "[]"));
        } catch (Exception e) {
            return new JSONArray();
        }
    }

    public boolean scheduleIsToday() {
        return today().equals(prefs.getString(KEY_SCHEDULE_DATE, ""));
    }

    public synchronized void setSleepMode(boolean enabled) {
        prefs.edit()
                .putBoolean(KEY_SLEEP_MODE, enabled)
                .putString(KEY_SLEEP_DATE, enabled ? today() : "")
                .apply();
    }

    public boolean isSleepMode() {
        if (!prefs.getBoolean(KEY_SLEEP_MODE, false)) return false;
        return today().equals(prefs.getString(KEY_SLEEP_DATE, ""));
    }
}

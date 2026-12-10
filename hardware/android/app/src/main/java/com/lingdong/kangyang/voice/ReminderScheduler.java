package com.lingdong.kangyang.voice;

import android.app.AlarmManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.os.Build;
import android.util.Log;

import org.json.JSONArray;
import org.json.JSONObject;

import java.text.SimpleDateFormat;
import java.util.Calendar;
import java.util.Date;
import java.util.Locale;

/** 拉取今日个性化康养提醒并用 AlarmManager 定时通知。 */
public final class ReminderScheduler {
    private static final String TAG = "ReminderScheduler";

    private ReminderScheduler() {
    }

    public static void refresh(Context context) {
        if (context == null) return;
        if (new SessionStore(context).token().trim().isEmpty()) return;
        ReminderStore store = new ReminderStore(context);
        if (store.isSleepMode()) {
            Log.i(TAG, "sleep mode on, skip reminders today");
            return;
        }
        new ApiClient(context).get("/api/v1/reminders/today", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                JSONArray items = data == null ? null : data.optJSONArray("items");
                if (items == null) return;
                store.saveSchedule(items);
                scheduleAll(context, items);
                Log.i(TAG, "scheduled reminders=" + items.length());
            }

            @Override public void onError(String message) {
                Log.w(TAG, "load reminders failed: " + message);
            }
        });
    }

    public static void scheduleAll(Context context, JSONArray items) {
        AlarmManager am = (AlarmManager) context.getSystemService(Context.ALARM_SERVICE);
        if (am == null || items == null) return;
        long now = System.currentTimeMillis();
        for (int i = 0; i < items.length(); i++) {
            JSONObject item = items.optJSONObject(i);
            if (item == null) continue;
            String id = item.optString("id", "");
            String time = item.optString("time", "");
            if (id.isEmpty() || time.length() < 5) continue;
            long at = todayAt(time);
            if (at <= now) continue;
            PendingIntent pi = buildPending(context, item, at);
            try {
                if (Build.VERSION.SDK_INT >= 31 && am.canScheduleExactAlarms()) {
                    am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi);
                } else {
                    am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi);
                }
            } catch (Throwable e) {
                Log.w(TAG, "schedule failed id=" + id + " " + e.getMessage());
            }
        }
        SleepGuard.ensureStarted(context);
    }

    /** 每天 06:00 自动拉取当天提醒（App 不需要一直开着）。 */
    public static void scheduleDailyRefresh(Context context) {
        AlarmManager am = (AlarmManager) context.getSystemService(Context.ALARM_SERVICE);
        if (am == null) return;
        Calendar calendar = Calendar.getInstance();
        calendar.set(Calendar.HOUR_OF_DAY, 6);
        calendar.set(Calendar.MINUTE, 0);
        calendar.set(Calendar.SECOND, 0);
        calendar.set(Calendar.MILLISECOND, 0);
        if (calendar.getTimeInMillis() <= System.currentTimeMillis()) {
            calendar.add(Calendar.DAY_OF_YEAR, 1);
        }
        Intent intent = new Intent(context, ReminderAlarmReceiver.class)
                .setAction(ReminderAlarmReceiver.ACTION_REFRESH);
        PendingIntent pi = PendingIntent.getBroadcast(context, 7400, intent,
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        try {
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, calendar.getTimeInMillis(), pi);
        } catch (Throwable ignored) {
        }
    }

    public static void cancelAll(Context context) {
        AlarmManager am = (AlarmManager) context.getSystemService(Context.ALARM_SERVICE);
        if (am == null) return;
        JSONArray items = new ReminderStore(context).schedule();
        for (int i = 0; i < items.length(); i++) {
            JSONObject item = items.optJSONObject(i);
            if (item == null) continue;
            PendingIntent pi = buildPending(context, item, 0);
            try {
                am.cancel(pi);
                pi.cancel();
            } catch (Throwable ignored) {
            }
        }
    }

    private static PendingIntent buildPending(Context context, JSONObject item, long at) {
        String id = item.optString("id", "");
        Intent intent = new Intent(context, ReminderAlarmReceiver.class)
                .setAction(ReminderAlarmReceiver.ACTION_FIRE)
                .putExtra("id", id)
                .putExtra("time", item.optString("time", ""))
                .putExtra("kind", item.optString("kind", ""))
                .putExtra("title", item.optString("title", "康养提醒"))
                .putExtra("body", item.optString("body", ""))
                .putExtra("priority", item.optString("priority", "normal"))
                .putExtra("checkin", item.optString("checkin", ""));
        int requestCode = Math.abs(id.hashCode());
        return PendingIntent.getBroadcast(context, requestCode, intent,
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
    }

    private static long todayAt(String hhmm) {
        try {
            String[] parts = hhmm.split(":");
            Calendar calendar = Calendar.getInstance();
            calendar.set(Calendar.HOUR_OF_DAY, Integer.parseInt(parts[0]));
            calendar.set(Calendar.MINUTE, Integer.parseInt(parts[1]));
            calendar.set(Calendar.SECOND, 0);
            calendar.set(Calendar.MILLISECOND, 0);
            return calendar.getTimeInMillis();
        } catch (Throwable e) {
            return 0;
        }
    }
}

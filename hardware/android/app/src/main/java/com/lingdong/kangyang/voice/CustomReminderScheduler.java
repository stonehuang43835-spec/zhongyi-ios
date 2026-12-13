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

/**
 * 自定义提醒排程（2026-12-11）：把 {@link CustomReminderStore} 里的提醒排到 AlarmManager。
 *
 * <p>支持一次 / 每天 / 工作日 / 周末；到点走 {@link ReminderAlarmReceiver#ACTION_FIRE}，
 * 与系统康养提醒共用同一套通知 + 语音播报链路。</p>
 */
public final class CustomReminderScheduler {
    private static final String TAG = "CustomReminder";

    private CustomReminderScheduler() {
    }

    /** 重新排全部自定义提醒（增删改后调用）。 */
    public static void rescheduleAll(Context context) {
        if (context == null) return;
        cancelAll(context);
        JSONArray items = CustomReminderStore.all(context);
        for (int i = 0; i < items.length(); i++) {
            JSONObject item = items.optJSONObject(i);
            if (item == null) continue;
            if (!item.optBoolean("enabled", true)) continue;
            schedule(context, item);
        }
    }

    public static void schedule(Context context, JSONObject item) {
        if (context == null || item == null) return;
        AlarmManager am = (AlarmManager) context.getSystemService(Context.ALARM_SERVICE);
        if (am == null) return;
        String id = item.optString("id", "");
        if (id.isEmpty()) return;
        String repeat = item.optString("repeat", "daily");
        long at = nextTrigger(item, repeat);
        if (at <= 0) return;
        PendingIntent pi = pending(context, item);
        try {
            if (Build.VERSION.SDK_INT >= 31 && am.canScheduleExactAlarms()) {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi);
            } else {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi);
            }
            Log.i(TAG, "scheduled id=" + id + " repeat=" + repeat
                    + " at=" + new SimpleDateFormat("MM-dd HH:mm", Locale.CHINA).format(new Date(at)));
        } catch (Throwable e) {
            Log.w(TAG, "schedule failed id=" + id + " " + e.getMessage());
        }
    }

    public static void cancelAll(Context context) {
        AlarmManager am = (AlarmManager) context.getSystemService(Context.ALARM_SERVICE);
        if (am == null) return;
        JSONArray items = CustomReminderStore.all(context);
        for (int i = 0; i < items.length(); i++) {
            JSONObject item = items.optJSONObject(i);
            if (item == null) continue;
            PendingIntent pi = pending(context, item);
            try {
                am.cancel(pi);
                pi.cancel();
            } catch (Throwable ignored) {
            }
        }
    }

    /**
     * 到点后重新排下一次（每天/工作日/周末）；一次提醒自动停用。
     * 由 {@link ReminderAlarmReceiver} 在 FIRE 后回调。
     */
    public static void onFired(Context context, String id) {
        if (context == null || id == null || id.isEmpty()) return;
        JSONArray items = CustomReminderStore.all(context);
        for (int i = 0; i < items.length(); i++) {
            JSONObject item = items.optJSONObject(i);
            if (item == null) continue;
            if (!id.equals(item.optString("id", ""))) continue;
            String repeat = item.optString("repeat", "daily");
            if ("once".equals(repeat)) {
                CustomReminderStore.setEnabled(context, id, false);
                CustomReminderScheduler.rescheduleAll(context);
                return;
            }
            // 把日期推到明天起再算下一次。
            try {
                item.put("date", "");
            } catch (Exception ignored) {
            }
            schedule(context, item);
            return;
        }
    }

    private static PendingIntent pending(Context context, JSONObject item) {
        String id = item.optString("id", "custom");
        Intent intent = new Intent(context, ReminderAlarmReceiver.class)
                .setAction(ReminderAlarmReceiver.ACTION_FIRE)
                .putExtra("id", id)
                .putExtra("time", item.optString("time", ""))
                .putExtra("kind", "custom")
                .putExtra("title", item.optString("title", "康养提醒"))
                .putExtra("body", item.optString("title", "康养提醒"))
                .putExtra("priority", "high")
                .putExtra("custom", true);
        return PendingIntent.getBroadcast(context, Math.abs(id.hashCode()), intent,
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
    }

    /** 计算下一次触发时间（毫秒）；once 且日期已过返回 0。 */
    private static long nextTrigger(JSONObject item, String repeat) {
        String time = CustomReminderStore.normalizeTime(item.optString("time", ""));
        String[] parts = time.split(":");
        int hour = Integer.parseInt(parts[0]);
        int minute = Integer.parseInt(parts[1]);
        long now = System.currentTimeMillis();

        if ("once".equals(repeat)) {
            String date = item.optString("date", "");
            Calendar calendar = Calendar.getInstance();
            if (date != null && date.length() >= 10) {
                try {
                    String[] ymd = date.split("-");
                    calendar.set(Integer.parseInt(ymd[0]), Integer.parseInt(ymd[1]) - 1,
                            Integer.parseInt(ymd[2]));
                } catch (Exception ignored) {
                    return 0;
                }
            }
            calendar.set(Calendar.HOUR_OF_DAY, hour);
            calendar.set(Calendar.MINUTE, minute);
            calendar.set(Calendar.SECOND, 0);
            calendar.set(Calendar.MILLISECOND, 0);
            long at = calendar.getTimeInMillis();
            return at > now ? at : 0;
        }

        for (int dayOffset = 0; dayOffset <= 8; dayOffset++) {
            Calendar calendar = Calendar.getInstance();
            calendar.add(Calendar.DAY_OF_YEAR, dayOffset);
            calendar.set(Calendar.HOUR_OF_DAY, hour);
            calendar.set(Calendar.MINUTE, minute);
            calendar.set(Calendar.SECOND, 0);
            calendar.set(Calendar.MILLISECOND, 0);
            long at = calendar.getTimeInMillis();
            if (at <= now) continue;
            int dayOfWeek = calendar.get(Calendar.DAY_OF_WEEK);
            boolean weekday = dayOfWeek >= Calendar.MONDAY && dayOfWeek <= Calendar.FRIDAY;
            if ("weekdays".equals(repeat) && !weekday) continue;
            if ("weekend".equals(repeat) && weekday) continue;
            return at;
        }
        return 0;
    }
}

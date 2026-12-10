package com.lingdong.kangyang.voice;

import android.app.AlarmManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.os.PowerManager;
import android.util.Log;

import org.json.JSONObject;

import java.text.SimpleDateFormat;
import java.util.Calendar;
import java.util.Date;
import java.util.Locale;

/**
 * 夜晚睡眠守护：睡眠提醒后，根据手机是否活跃、智能穿戴设备步数是否增加判断用户是否还醒着，
 * 每 20 分钟（最多到凌晨 2 点）再次提醒；用户标记睡眠/已入睡后停止。
 */
public final class SleepGuard {
    private static final String TAG = "SleepGuard";
    private static final String PREF = "sleep_guard";
    private static final long CHECK_DELAY_MS = 20 * 60 * 1000L;
    private static final long NOTIFY_GAP_MS = 18 * 60 * 1000L;

    private SleepGuard() {
    }

    private static android.content.SharedPreferences prefs(Context context) {
        return context.getApplicationContext().getSharedPreferences(PREF, Context.MODE_PRIVATE);
    }

    private static String today() {
        return new SimpleDateFormat("yyyy-MM-dd", Locale.CHINA).format(new Date());
    }

    /** 22:00–次日 02:00 为睡眠守护窗口。 */
    public static boolean inNightWindow() {
        int hour = Calendar.getInstance().get(Calendar.HOUR_OF_DAY);
        return hour >= 22 || hour < 2;
    }

    /** 睡眠提醒触发后安排下一次检查（20 分钟后）。 */
    public static void onSleepReminderFired(Context context) {
        scheduleNext(context, CHECK_DELAY_MS);
    }

    /** App 回到前台/加载提醒计划时调用；若已在夜间窗口，安排一次快速检查。 */
    public static void ensureStarted(Context context) {
        if (context == null || !inNightWindow()) return;
        if (new ReminderStore(context).isSleepMode()) return;
        scheduleNext(context, 60_000L);
    }

    public static void scheduleNext(Context context, long delayMs) {
        if (context == null || !inNightWindow()) return;
        if (new ReminderStore(context).isSleepMode()) return;
        long at = System.currentTimeMillis() + Math.max(30_000L, delayMs);
        Calendar target = Calendar.getInstance();
        target.setTimeInMillis(at);
        int hour = target.get(Calendar.HOUR_OF_DAY);
        if (hour >= 2 && hour < 22) return;
        AlarmManager am = (AlarmManager) context.getSystemService(Context.ALARM_SERVICE);
        if (am == null) return;
        Intent intent = new Intent(context, ReminderAlarmReceiver.class)
                .setAction(ReminderAlarmReceiver.ACTION_SLEEP_FOLLOWUP);
        PendingIntent pi = PendingIntent.getBroadcast(context, 7601, intent,
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        try {
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi);
            Log.i(TAG, "next sleep check in " + (delayMs / 1000) + "s");
        } catch (Throwable e) {
            Log.w(TAG, "schedule sleep check failed", e);
        }
    }

    public static void cancel(Context context) {
        AlarmManager am = (AlarmManager) context.getSystemService(Context.ALARM_SERVICE);
        if (am == null) return;
        Intent intent = new Intent(context, ReminderAlarmReceiver.class)
                .setAction(ReminderAlarmReceiver.ACTION_SLEEP_FOLLOWUP);
        PendingIntent pi = PendingIntent.getBroadcast(context, 7601, intent,
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        try {
            am.cancel(pi);
            pi.cancel();
        } catch (Throwable ignored) {
        }
    }

    /** 检查一次是否需要再次提醒；完成后调用 done。 */
    public static void checkAndMaybeNotify(Context context, Runnable done) {
        if (context == null || !inNightWindow() || new ReminderStore(context).isSleepMode()) {
            if (done != null) done.run();
            return;
        }
        long now = System.currentTimeMillis();
        long lastNotify = prefs(context).getLong("last_notify", 0L);
        if (now - lastNotify < NOTIFY_GAP_MS) {
            if (done != null) done.run();
            return;
        }
        PowerManager pm = (PowerManager) context.getSystemService(Context.POWER_SERVICE);
        boolean screenOn = pm != null && pm.isInteractive();
        if (screenOn) {
            notifyNow(context, "手机仍在活跃使用", done);
            return;
        }
        final String memberId = new SessionStore(context).memberId();
        if (memberId == null || memberId.isEmpty()) {
            if (done != null) done.run();
            return;
        }
        new ApiClient(context).get("/api/v1/members/" + memberId + "/wearables/summary?days=1",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        try {
                            JSONObject types = data == null ? null : data.optJSONObject("types");
                            JSONObject steps = types == null ? null : types.optJSONObject("steps");
                            double value = steps == null ? Double.NaN : steps.optDouble("value", Double.NaN);
                            long old = prefs(context).getLong("last_steps", -1L);
                            prefs(context).edit().putLong("last_steps", (long) value).apply();
                            if (!Double.isNaN(value) && old >= 0 && value - old >= 20) {
                                notifyNow(context, "智能穿戴设备步数增加，可能还在走动", done);
                                return;
                            }
                        } catch (Throwable ignored) {
                        }
                        if (done != null) done.run();
                    }

                    @Override public void onError(String message) {
                        if (done != null) done.run();
                    }
                });
    }

    private static void notifyNow(Context context, String reason, Runnable done) {
        prefs(context).edit().putLong("last_notify", System.currentTimeMillis()).apply();
        ReminderAlarmReceiver.postSleepFollowUp(context, reason);
        if (done != null) done.run();
    }
}

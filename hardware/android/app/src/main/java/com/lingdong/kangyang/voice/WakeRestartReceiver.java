package com.lingdong.kangyang.voice;

import android.app.AlarmManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.os.Build;
import android.util.Log;

/** 唤醒服务保活：系统/厂商清理后，定时尝试重新拉起（用户主动停止时不再拉起）。 */
public class WakeRestartReceiver extends BroadcastReceiver {
    private static final String TAG = "WakeRestart";
    private static final long RETRY_MS = 15 * 60 * 1000L;

    @Override
    public void onReceive(Context context, Intent intent) {
        if (context == null) return;
        WakeWordService.applyWakeLockPolicy(context);
        if (WakeWordService.isUserStopped(context)) return;
        try {
            WakeWordService.ensureStarted(context);
            Log.i(TAG, "wake service restart requested");
        } catch (Throwable e) {
            Log.w(TAG, "wake service restart failed: " + e.getMessage());
        }
        schedule(context);
    }

    public static void schedule(Context context) {
        if (context == null || WakeWordService.isUserStopped(context)) return;
        try {
            AlarmManager manager = (AlarmManager) context.getSystemService(Context.ALARM_SERVICE);
            if (manager == null) return;
            Intent intent = new Intent(context, WakeRestartReceiver.class);
            int flags = PendingIntent.FLAG_UPDATE_CURRENT;
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                flags |= PendingIntent.FLAG_IMMUTABLE;
            }
            PendingIntent pending = PendingIntent.getBroadcast(context, 7102, intent, flags);
            long at = System.currentTimeMillis() + RETRY_MS;
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pending);
            } else {
                manager.set(AlarmManager.RTC_WAKEUP, at, pending);
            }
            Log.i(TAG, "wake restart alarm scheduled in 15min");
        } catch (Throwable e) {
            Log.w(TAG, "schedule wake restart failed: " + e.getMessage());
        }
    }

    public static void cancel(Context context) {
        if (context == null) return;
        try {
            AlarmManager manager = (AlarmManager) context.getSystemService(Context.ALARM_SERVICE);
            if (manager == null) return;
            Intent intent = new Intent(context, WakeRestartReceiver.class);
            int flags = PendingIntent.FLAG_UPDATE_CURRENT;
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                flags |= PendingIntent.FLAG_IMMUTABLE;
            }
            PendingIntent pending = PendingIntent.getBroadcast(context, 7102, intent, flags);
            manager.cancel(pending);
        } catch (Throwable ignored) {
        }
    }
}

package com.lingdong.kangyang.voice;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.util.Log;

/** 开机/解锁自启：健康监测 + 用户此前开启的“小安”唤醒。 */
public class BootReceiver extends BroadcastReceiver {
    @Override
    public void onReceive(Context context, Intent intent) {
        if (intent == null) return;
        String action = intent.getAction();
        if (Intent.ACTION_BOOT_COMPLETED.equals(action)
                || "android.intent.action.QUICKBOOT_POWERON".equals(action)
                || "com.htc.intent.action.QUICKBOOT_POWERON".equals(action)
                || Intent.ACTION_USER_UNLOCKED.equals(action)
                || "android.intent.action.MY_PACKAGE_REPLACED".equals(action)) {
            HealthMonitorService.start(context);
            ElderLocationService.ensureScheduled(context);
            WakeWordService.applyWakeLockPolicy(context);
            if (!WakeWordService.isUserStopped(context)) {
                try {
                    WakeWordService.ensureStarted(context);
                } catch (Throwable e) {
                    Log.w("BootReceiver", "wake start after boot failed: " + e.getMessage());
                }
                WakeRestartReceiver.schedule(context);
                if (WakeWordService.running == false) {
                    WakeRecoveryNotifier.show(context);
                }
            }
        }
    }
}

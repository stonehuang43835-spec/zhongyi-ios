package com.lingdong.kangyang.voice;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

/** 30 分钟定位闹钟：仅在功能开启时启动一次前台采样。 */
public class ElderLocationAlarmReceiver extends BroadcastReceiver {
    @Override
    public void onReceive(Context context, Intent intent) {
        if (context == null || !ElderLocationStore.isEnabled(context)) return;
        Intent service = new Intent(context, ElderLocationService.class)
                .setAction(ElderLocationService.ACTION_TICK);
        try {
            if (android.os.Build.VERSION.SDK_INT >= 26) {
                context.startForegroundService(service);
            } else {
                context.startService(service);
            }
        } catch (Throwable ignored) {
        }
    }
}

package com.lingdong.kangyang.voice;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

/**
 * 设备密码 4 小时巡检触发（2026-12-11，P0 安全）。
 *
 * <p>由 {@link DevicePwdReminder} 排程；收到后查询是否仍有未设密码的设备，
 * 有则发提醒并安排下一轮。</p>
 */
public class DevicePwdAlarmReceiver extends BroadcastReceiver {
    @Override
    public void onReceive(Context context, Intent intent) {
        if (context == null) return;
        String action = intent == null ? "" : intent.getAction();
        if (action != null && !action.isEmpty() && !DevicePwdReminder.ACTION_CHECK.equals(action)) {
            return;
        }
        android.util.Log.i("DevicePwdReminder", "alarm fired, checking pending device password");
        DevicePwdReminder.checkAndNotify(context);
    }
}

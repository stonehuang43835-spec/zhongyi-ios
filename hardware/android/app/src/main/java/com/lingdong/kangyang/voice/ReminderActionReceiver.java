package com.lingdong.kangyang.voice;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.util.Log;

/** 久坐通知动作：已起身 / 稍后（task-35）。 */
public class ReminderActionReceiver extends BroadcastReceiver {
    @Override
    public void onReceive(Context context, Intent intent) {
        if (context == null || intent == null) return;
        String action = intent.getAction();
        Log.i("SedentaryReminder", "action " + action);
        if (SedentaryReminder.ACTION_MOVED.equals(action)) {
            SedentaryReminder.onMovement(context);
        } else if (SedentaryReminder.ACTION_SNOOZE.equals(action)) {
            SedentaryReminder.snooze(context);
        }
    }
}

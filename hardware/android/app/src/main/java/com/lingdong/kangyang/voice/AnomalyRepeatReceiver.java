package com.lingdong.kangyang.voice;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

/** 强提醒未确认时每 2 分钟重复（最多重复 4 次，用户点「知道了」后停止）。 */
public class AnomalyRepeatReceiver extends BroadcastReceiver {
    @Override
    public void onReceive(Context context, Intent intent) {
        if (intent == null) return;
        String metric = intent.getStringExtra("metric");
        String label = intent.getStringExtra("label");
        String value = intent.getStringExtra("value");
        String message = intent.getStringExtra("message");
        int repeat = intent.getIntExtra("repeat", 0);
        AnomalyNotifier.repeatStrong(context, metric, label, value, message, repeat);
    }
}

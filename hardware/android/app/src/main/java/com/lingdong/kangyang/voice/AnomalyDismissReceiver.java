package com.lingdong.kangyang.voice;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

/** 用户点「知道了」/进入详情后，关闭强提醒与后续重复。 */
public class AnomalyDismissReceiver extends BroadcastReceiver {
    @Override
    public void onReceive(Context context, Intent intent) {
        if (intent == null) return;
        String metric = intent.getStringExtra("metric");
        AnomalyNotifier.dismissActive(context, metric);
    }
}

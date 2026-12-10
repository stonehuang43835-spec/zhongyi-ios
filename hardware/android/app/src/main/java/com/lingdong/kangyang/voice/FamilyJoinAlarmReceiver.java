package com.lingdong.kangyang.voice;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

/** 家庭加入申请后台巡检（AlarmManager 15 分钟，App 被杀死时也能检查）。 */
public class FamilyJoinAlarmReceiver extends BroadcastReceiver {
    public static final String ACTION = "com.lingdong.kangyang.voice.FAMILY_JOIN_CHECK";

    @Override
    public void onReceive(Context context, Intent intent) {
        FamilyJoinNotifier.checkAll(context);
    }
}

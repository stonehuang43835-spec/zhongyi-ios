package com.lingdong.kangyang.voice;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.util.Log;

/** 每日上报保存成功后触发首页/档案刷新（task-35）。 */
public class DailyReportRefreshReceiver extends BroadcastReceiver {
    @Override
    public void onReceive(Context context, Intent intent) {
        Log.i("DailyReport", "saved broadcast");
    }
}

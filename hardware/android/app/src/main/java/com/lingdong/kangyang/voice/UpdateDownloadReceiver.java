package com.lingdong.kangyang.voice;

import android.app.DownloadManager;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.util.Log;

/** DownloadManager 下载完成回调（task-51）：校验 SHA256 后弹安装提示。 */
public class UpdateDownloadReceiver extends BroadcastReceiver {
    @Override
    public void onReceive(Context context, Intent intent) {
        if (context == null || intent == null) return;
        if (DownloadManager.ACTION_DOWNLOAD_COMPLETE.equals(intent.getAction())) {
            long id = intent.getLongExtra(DownloadManager.EXTRA_DOWNLOAD_ID, -1L);
            Log.i("AppUpdate", "ACTION_DOWNLOAD_COMPLETE id=" + id);
            UpdateDownloads.onDownloadComplete(context.getApplicationContext(), id);
        }
    }
}

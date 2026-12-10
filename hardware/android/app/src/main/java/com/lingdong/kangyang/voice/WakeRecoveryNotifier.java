package com.lingdong.kangyang.voice;

import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.os.Build;

import androidx.core.app.NotificationCompat;

/** 安装/更新/被系统清理后，用小安恢复通知提示用户点一下恢复（Android 禁止后台直接启动麦克风服务）。 */
public final class WakeRecoveryNotifier {
    private static final String CHANNEL = "wake_recovery";
    private static final int ID = 7103;

    private WakeRecoveryNotifier() {
    }

    public static void show(Context context) {
        if (context == null || WakeWordService.isUserStopped(context)) return;
        try {
            NotificationManager manager = (NotificationManager)
                    context.getSystemService(Context.NOTIFICATION_SERVICE);
            if (manager == null) return;
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                NotificationChannel channel = new NotificationChannel(
                        CHANNEL, "小安唤醒恢复", NotificationManager.IMPORTANCE_HIGH);
                channel.setDescription("安装更新或系统清理后，点击恢复小安语音唤醒");
                manager.createNotificationChannel(channel);
            }
            Intent open = NotificationRouter.forTarget(context, NotificationRouter.TARGET_BACKGROUND);
            PendingIntent pending = NotificationRouter.pending(context, open, 7103);
            NotificationCompat.Builder builder = new NotificationCompat.Builder(context, CHANNEL)
                    .setSmallIcon(android.R.drawable.ic_btn_speak_now)
                    .setContentTitle("小安唤醒已暂停")
                    .setContentText("系统更新/清理后需要点一下恢复，点此打开自动恢复")
                    .setPriority(NotificationCompat.PRIORITY_HIGH)
                    .setAutoCancel(true)
                    .setContentIntent(pending);
            manager.notify(ID, builder.build());
        } catch (Throwable ignored) {
        }
    }

    public static void cancel(Context context) {
        if (context == null) return;
        try {
            NotificationManager manager = (NotificationManager)
                    context.getSystemService(Context.NOTIFICATION_SERVICE);
            if (manager != null) manager.cancel(ID);
        } catch (Throwable ignored) {
        }
    }

    /** 兼容 Android 15：包更新/开机后系统不允许后台直启麦克风服务，提示一次恢复入口。 */
    public static void showAfterBackgroundStartFailure(Context context) {
        show(context);
    }
}

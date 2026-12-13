package com.lingdong.kangyang.voice;

import android.app.AlarmManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.os.Build;

import org.json.JSONObject;

/**
 * 设备密码未设置巡检（2026-12-11，P0 安全）。
 *
 * <p>取代一次性的 {@link DevicePwdGuard}：只要有「已绑定但未设置新密码」的设备，
 * 每 4 小时提醒一次，直到用户完成设置。出厂密码 0000 是公开值，
 * 不设新密码等于设备对任何 App 敞开。</p>
 *
 * <p>提醒走 {@link NotificationRouter}，点开直达设备密码设置页。</p>
 */
public final class DevicePwdReminder {
    private static final String TAG = "DevicePwdReminder";
    /** 4 小时巡检。 */
    static final long INTERVAL_MS = 4 * 60 * 60 * 1000L;
    static final int REQUEST_CODE = 9421;
    static final String ACTION_CHECK = "com.lingdong.kangyang.voice.DEVICE_PWD_CHECK";
    private static final String CHANNEL = "device_pwd";
    private static final int NOTIFY_ID = 94210;

    private DevicePwdReminder() {
    }

    /** 安排下一次巡检（幂等：重复调用只保留一个闹钟）。 */
    public static void schedule(Context context) {
        if (context == null) return;
        try {
            AlarmManager am = (AlarmManager) context.getSystemService(Context.ALARM_SERVICE);
            if (am == null) return;
            long triggerAt = System.currentTimeMillis() + INTERVAL_MS;
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pending(context));
            android.util.Log.i(TAG, "next device-pwd check at +4h");
        } catch (Throwable e) {
            android.util.Log.w(TAG, "schedule failed: " + e);
        }
    }

    private static PendingIntent pending(Context context) {
        Intent intent = new Intent(context, DevicePwdAlarmReceiver.class);
        intent.setAction(ACTION_CHECK);
        int flags = PendingIntent.FLAG_UPDATE_CURRENT;
        if (Build.VERSION.SDK_INT >= 23) flags |= PendingIntent.FLAG_IMMUTABLE;
        return PendingIntent.getBroadcast(context, REQUEST_CODE, intent, flags);
    }

    /** 巡检：有未设密码的设备就发提醒，并安排下一轮。 */
    public static void checkAndNotify(Context context) {
        if (context == null) return;
        String memberId = new SessionStore(context).memberId();
        if (memberId == null || memberId.isEmpty()) {
            schedule(context);
            return;
        }
        final Context app = context.getApplicationContext();
        String url = "/api/v1/devices/password-pending?member_id="
                + android.net.Uri.encode(memberId);
        new ApiClient(app).get(url, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                boolean pending = data != null && data.optBoolean("pending", false);
                if (pending) {
                    String deviceId = data.optString("device_id", "");
                    String mac = data.optString("external_id", "");
                    String name = data.optString("name", "");
                    notifyPending(app, deviceId, mac, name);
                } else {
                    cancel(app);
                }
                schedule(app);
            }

            @Override public void onError(String message) {
                android.util.Log.w(TAG, "password-pending failed: " + message);
                schedule(app);
            }
        });
    }

    private static void notifyPending(Context context, String deviceId, String mac, String name) {
        try {
            android.app.NotificationManager nm = (android.app.NotificationManager)
                    context.getSystemService(Context.NOTIFICATION_SERVICE);
            if (nm == null) return;
            if (Build.VERSION.SDK_INT >= 26) {
                android.app.NotificationChannel channel = new android.app.NotificationChannel(
                        CHANNEL, "穿戴设备密码", android.app.NotificationManager.IMPORTANCE_DEFAULT);
                channel.setDescription("提醒为穿戴设备设置专属连接密码");
                nm.createNotificationChannel(channel);
            }
            Intent intent = DevicePwdSetupActivity.intent(context, mac, deviceId,
                    name == null || name.isEmpty() ? "穿戴设备" : name, false);
            intent.setFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TOP);
            int flags = PendingIntent.FLAG_UPDATE_CURRENT;
            if (Build.VERSION.SDK_INT >= 23) flags |= PendingIntent.FLAG_IMMUTABLE;
            PendingIntent pi = PendingIntent.getActivity(
                    context, NOTIFY_ID, intent, flags);

            androidx.core.app.NotificationCompat.Builder builder =
                    new androidx.core.app.NotificationCompat.Builder(context, CHANNEL)
                            .setSmallIcon(R.drawable.ic_bell)
                            .setContentTitle("为穿戴设备设置专属密码")
                            .setContentText("出厂密码 0000 是公开的，其他 App 也能连上你的设备。"
                                    + "现在设置 4 位新密码，点此完成。")
                            .setStyle(new androidx.core.app.NotificationCompat.BigTextStyle()
                                    .bigText("出厂密码 0000 是公开的，其他 App 也能连上你的设备。"
                                            + "现在设置 4 位新密码，点此完成。"))
                            .setAutoCancel(true)
                            .setPriority(androidx.core.app.NotificationCompat.PRIORITY_DEFAULT)
                            .setContentIntent(pi);
            nm.notify(NOTIFY_ID, builder.build());
            android.util.Log.i(TAG, "notified pending password mac=" + mac);
        } catch (Throwable e) {
            android.util.Log.w(TAG, "notify failed: " + e);
        }
    }

    /** 已全部设置完成：撤掉提醒。 */
    public static void cancel(Context context) {
        try {
            android.app.NotificationManager nm = (android.app.NotificationManager)
                    context.getSystemService(Context.NOTIFICATION_SERVICE);
            if (nm != null) nm.cancel(NOTIFY_ID);
        } catch (Throwable ignored) {
        }
    }
}

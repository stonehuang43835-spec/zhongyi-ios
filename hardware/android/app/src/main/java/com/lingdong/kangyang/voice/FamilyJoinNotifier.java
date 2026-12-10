package com.lingdong.kangyang.voice;

import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;

import androidx.core.app.NotificationCompat;
import androidx.core.app.NotificationManagerCompat;

import org.json.JSONArray;
import org.json.JSONObject;

/** 家庭加入申请 / 审核结果通知（App 后台轮询触发）。 */
@android.annotation.SuppressLint("MissingPermission")
public final class FamilyJoinNotifier {
    private static final String PREFS = "family_join_notify";
    private static final String CHANNEL = "family_join";
    private static final long INTERVAL_MS = 15 * 60 * 1000L;
    private static final int ALARM_REQUEST = 7201;

    /** 注册周期巡检，App 被杀后仍可每 15 分钟检查一次新申请。 */
    public static void schedule(Context context) {
        try {
            android.app.AlarmManager am = (android.app.AlarmManager)
                    context.getSystemService(Context.ALARM_SERVICE);
            if (am == null) return;
            Intent intent = new Intent(context, FamilyJoinAlarmReceiver.class)
                    .setAction(FamilyJoinAlarmReceiver.ACTION);
            android.app.PendingIntent pi = android.app.PendingIntent.getBroadcast(
                    context, ALARM_REQUEST, intent,
                    android.app.PendingIntent.FLAG_UPDATE_CURRENT | android.app.PendingIntent.FLAG_IMMUTABLE);
            am.setInexactRepeating(android.app.AlarmManager.RTC_WAKEUP,
                    System.currentTimeMillis() + 60_000L, INTERVAL_MS, pi);
        } catch (Throwable ignored) {
        }
    }

    /** 通知被关闭且检测到待审核申请时，标记以便前台提示用户开启。 */
    public static void markNotificationBlocked(Context context, boolean blocked) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putBoolean("notification_blocked", blocked).apply();
    }

    public static boolean consumeNotificationBlocked(Context context) {
        android.content.SharedPreferences sp =
                context.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
        boolean blocked = sp.getBoolean("notification_blocked", false);
        if (blocked) sp.edit().putBoolean("notification_blocked", false).apply();
        return blocked;
    }

    public static boolean notificationsEnabled(Context context) {
        try {
            return NotificationManagerCompat.from(context).areNotificationsEnabled();
        } catch (Throwable e) {
            return false;
        }
    }

    private FamilyJoinNotifier() {
    }

    public static void checkAll(Context context) {
        try {
            ensureChannel(context);
            schedule(context);
            checkOwner(context);
            checkInvitee(context);
        } catch (Throwable ignored) {
        }
    }

    private static void checkOwner(Context context) {
        new ApiClient(context).get("/api/v1/invites/requests", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                JSONArray items = data == null ? null : data.optJSONArray("items");
                if (items == null || items.length() == 0) return;
                JSONObject first = items.optJSONObject(0);
                if (first == null) return;
                String id = first.optString("request_id", "");
                if (id.isEmpty() || wasNotified(context, "owner_" + id)) return;
                markNotified(context, "owner_" + id);
                if (!notificationsEnabled(context)) {
                    markNotificationBlocked(context, true);
                    return;
                }
                String name = first.optString("display_name", "家人");
                String family = first.optString("family_name", "家庭");
                postNotification(context, 7101, "新的家庭成员申请",
                        name + " 申请加入「" + family + "」，点击审核",
                        new Intent(context, FamilyJoinRequestsActivity.class));
            }

            @Override public void onError(String message) {
            }
        });
    }

    private static void checkInvitee(Context context) {
        new ApiClient(context).get("/api/v1/invites/my-requests", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                JSONArray items = data == null ? null : data.optJSONArray("items");
                if (items == null) return;
                for (int i = 0; i < items.length(); i++) {
                    JSONObject item = items.optJSONObject(i);
                    if (item == null || !"approved".equals(item.optString("status", ""))) continue;
                    String id = item.optString("request_id", "");
                    if (id.isEmpty() || wasNotified(context, "mine_" + id)) continue;
                    markNotified(context, "mine_" + id);
                    String family = item.optString("family_name", "家庭");
                    postNotification(context, 7102, "家庭加入申请已通过",
                            "你已加入「" + family + "」，点击查看",
                            new Intent(context, MainActivity.class).putExtra("tab", 2));
                    break;
                }
            }

            @Override public void onError(String message) {
            }
        });
    }

    private static boolean wasNotified(Context context, String key) {
        return context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getBoolean(key, false);
    }

    private static void markNotified(Context context, String key) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putBoolean(key, true).apply();
    }

    private static void ensureChannel(Context context) {
        try {
            android.app.NotificationManager manager = context.getSystemService(android.app.NotificationManager.class);
            if (manager == null) return;
            android.app.NotificationChannel channel = new android.app.NotificationChannel(
                    CHANNEL, "家庭审核提醒", android.app.NotificationManager.IMPORTANCE_HIGH);
            channel.setDescription("家庭成员加入申请与审核结果提醒");
            channel.enableVibration(true);
            manager.createNotificationChannel(channel);
        } catch (Throwable ignored) {
        }
    }

    private static void postNotification(Context context, int id, String title, String text, Intent target) {
        try {
            title = NotificationText.clean(title, "家庭审核提醒");
            text = NotificationText.clean(text, "点开查看家庭审核详情");
            target.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TOP);
            PendingIntent pi = PendingIntent.getActivity(context, id, target,
                    PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
            NotificationCompat.Builder builder = new NotificationCompat.Builder(context, CHANNEL)
                    .setSmallIcon(R.drawable.ic_bell)
                    .setContentTitle(title)
                    .setContentText(text)
                    .setStyle(new NotificationCompat.BigTextStyle().bigText(text))
                    .setPriority(NotificationCompat.PRIORITY_HIGH)
                    .setAutoCancel(true)
                    .setContentIntent(pi);
            NotificationManagerCompat.from(context).notify(id, builder.build());
        } catch (Throwable ignored) {
        }
    }
}

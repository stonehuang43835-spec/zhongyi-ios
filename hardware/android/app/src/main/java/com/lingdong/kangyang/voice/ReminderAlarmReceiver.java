package com.lingdong.kangyang.voice;

import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.os.Build;

import androidx.core.app.NotificationCompat;
import androidx.core.app.NotificationManagerCompat;

/** 康养提醒通知与操作：忽略 / 切换睡眠状态 / 稍后提醒。 */
public class ReminderAlarmReceiver extends BroadcastReceiver {
    public static final String ACTION_FIRE = "com.lingdong.kangyang.voice.REMINDER_FIRE";
    public static final String ACTION_IGNORE = "com.lingdong.kangyang.voice.REMINDER_IGNORE";
    public static final String ACTION_SLEEP_MODE = "com.lingdong.kangyang.voice.REMINDER_SLEEP_MODE";
    public static final String ACTION_SNOOZE = "com.lingdong.kangyang.voice.REMINDER_SNOOZE";
    public static final String ACTION_REFRESH = "com.lingdong.kangyang.voice.REMINDER_REFRESH";
    public static final String ACTION_CHECKIN = "com.lingdong.kangyang.voice.REMINDER_CHECKIN";
    public static final String ACTION_SLEEP_FOLLOWUP = "com.lingdong.kangyang.voice.REMINDER_SLEEP_FOLLOWUP";
    public static final String ACTION_SLEEP_SNOOZE = "com.lingdong.kangyang.voice.REMINDER_SLEEP_SNOOZE";
    private static final String CHANNEL = "wellness_reminder";

    @Override
    public void onReceive(Context context, Intent intent) {
        if (intent == null) return;
        String action = intent.getAction();
        if (ACTION_REFRESH.equals(action)) {
            ReminderScheduler.refresh(context);
            ReminderScheduler.scheduleDailyRefresh(context);
            return;
        }
        if (ACTION_SLEEP_FOLLOWUP.equals(action)) {
            SleepGuard.scheduleNext(context, 20 * 60 * 1000L);
            final android.content.BroadcastReceiver.PendingResult pending = goAsync();
            SleepGuard.checkAndMaybeNotify(context, pending::finish);
            return;
        }
        if (ACTION_SLEEP_SNOOZE.equals(action)) {
            NotificationManagerCompat.from(context).cancel(7602);
            SleepGuard.scheduleNext(context, 30 * 60 * 1000L);
            return;
        }
        String id = intent.getStringExtra("id");
        if (id == null || id.isEmpty()) id = "reminder";
        int notificationId = Math.abs(id.hashCode());
        if (ACTION_IGNORE.equals(action)) {
            NotificationManagerCompat.from(context).cancel(notificationId);
            return;
        }
        if (ACTION_SLEEP_MODE.equals(action)) {
            new ReminderStore(context).setSleepMode(true);
            SleepGuard.cancel(context);
            ReminderScheduler.cancelAll(context);
            NotificationManagerCompat.from(context).cancel(notificationId);
            postSleepConfirmation(context);
            return;
        }
        if (ACTION_CHECKIN.equals(action)) {
            NotificationManagerCompat.from(context).cancel(notificationId);
            String type = intent.getStringExtra("checkin_type");
            if (type != null && !type.isEmpty()) {
                if ("sleep".equals(type)) {
                    new ReminderStore(context).setSleepMode(true);
                    SleepGuard.cancel(context);
                    ReminderScheduler.cancelAll(context);
                }
                org.json.JSONObject body = new org.json.JSONObject();
                try {
                    body.put("checkin_type", type);
                    body.put("status", "done");
                    body.put("note", "通知按钮打卡");
                } catch (Exception ignored) {
                }
                new ApiClient(context).post("/api/v1/daily-care/checkins", body,
                        new ApiClient.JsonCallback() {
                            @Override public void onSuccess(org.json.JSONObject data) { }
                            @Override public void onError(String message) { }
                        });
            }
            return;
        }
        if (ACTION_SNOOZE.equals(action)) {
            NotificationManagerCompat.from(context).cancel(notificationId);
            scheduleSnooze(context, intent);
            return;
        }
        if (!ACTION_FIRE.equals(action)) return;
        if (new ReminderStore(context).isSleepMode()) return;
        postReminder(context, intent, id, notificationId);
        startVoiceReminder(context, intent, notificationId);
        if ("sleep".equals(intent.getStringExtra("kind"))) {
            SleepGuard.onSleepReminderFired(context);
        }
        // 用户自定义提醒：到点后按 repeat 规则排下一次（一次提醒自动停用）。
        if (intent.getBooleanExtra("custom", false)
                || "custom".equals(intent.getStringExtra("kind"))) {
            CustomReminderScheduler.onFired(context, id);
        }
    }

    private void postReminder(Context context, Intent intent, String id, int notificationId) {
        ensureChannel(context);
        String title = intent.getStringExtra("title");
        String body = intent.getStringExtra("body");
        String kind = intent.getStringExtra("kind");
        if (title == null || title.isEmpty()) title = "康养提醒";
        if (body == null) body = "";
        title = NotificationText.clean(title, "康养提醒");
        body = NotificationText.clean(body, "");
        if (body.isEmpty()) body = "点开查看今天的康养提醒";
        boolean sleepLike = "sleep".equals(kind) || "wind_down".equals(kind);
        Intent open = NotificationRouter.forTarget(context, NotificationRouter.TARGET_REMINDERS)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TOP);
        PendingIntent openPi = NotificationRouter.pending(context, open, notificationId);
        NotificationCompat.Builder builder = new NotificationCompat.Builder(context, CHANNEL)
                .setSmallIcon(R.drawable.ic_bell)
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(new NotificationCompat.BigTextStyle().bigText(body))
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setAutoCancel(true)
                .setContentIntent(openPi);

        Intent ignore = new Intent(context, ReminderAlarmReceiver.class)
                .setAction(ACTION_IGNORE)
                .putExtra("id", id);
        builder.addAction(0, "忽略",
                PendingIntent.getBroadcast(context, notificationId + 1, ignore,
                        PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE));

        String checkin = intent.getStringExtra("checkin");
        if (checkin != null && !checkin.isEmpty()) {
            Intent done = new Intent(context, ReminderAlarmReceiver.class)
                    .setAction(ACTION_CHECKIN)
                    .putExtra("id", id)
                    .putExtra("checkin_type", checkin);
            builder.addAction(0, "已完成",
                    PendingIntent.getBroadcast(context, notificationId + 4, done,
                            PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE));
        }
        if (sleepLike) {
            Intent sleep = new Intent(context, ReminderAlarmReceiver.class)
                    .setAction(ACTION_SLEEP_MODE)
                    .putExtra("id", id);
            builder.addAction(0, "切换睡眠状态",
                    PendingIntent.getBroadcast(context, notificationId + 2, sleep,
                            PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE));
        } else {
            Intent snooze = new Intent(context, ReminderAlarmReceiver.class)
                    .setAction(ACTION_SNOOZE)
                    .putExtra("id", id)
                    .putExtra("kind", kind)
                    .putExtra("title", title)
                    .putExtra("body", body);
            builder.addAction(0, "稍后15分钟",
                    PendingIntent.getBroadcast(context, notificationId + 3, snooze,
                            PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE));
        }
        try {
            NotificationManagerCompat.from(context).notify(notificationId, builder.build());
        } catch (SecurityException ignored) {
        }
    }

    /** 所有到点提醒统一生成“XXX主人，到点了，该…了。”，由前台服务连续播 2 次。 */
    private void startVoiceReminder(Context context, Intent intent, int notificationId) {
        String title = intent.getStringExtra("title");
        if (title == null || title.trim().isEmpty()) title = "处理提醒";
        String action = title.trim();
        while (action.startsWith("该")) action = action.substring(1);
        while (action.endsWith("了")) action = action.substring(0, action.length() - 1);
        if (action.endsWith("提醒")) action = action.substring(0, action.length() - 2);
        if (action.trim().isEmpty()) action = "处理提醒";
        String name = new SessionStore(context).displayName();
        if (name == null) name = "";
        name = name.trim();
        if (name.endsWith("主人")) name = name.substring(0, name.length() - 2);
        String speech = (name.isEmpty() ? "" : name + "主人，")
                + "到点了，该" + action.trim() + "了。";
        if (VoiceRobotStore.reminderVoiceEnabled(context)) {
            ReminderVoiceService.start(context, notificationId, title, speech);
        }
        android.util.Log.i("ReminderVoice", "speech=" + speech);
    }

    private void scheduleSnooze(Context context, Intent source) {
        android.app.AlarmManager am = (android.app.AlarmManager)
                context.getSystemService(Context.ALARM_SERVICE);
        if (am == null) return;
        String id = source.getStringExtra("id");
        if (id == null) id = "reminder";
        Intent fire = new Intent(context, ReminderAlarmReceiver.class)
                .setAction(ACTION_FIRE)
                .putExtra("id", id)
                .putExtra("time", "")
                .putExtra("kind", source.getStringExtra("kind"))
                .putExtra("title", source.getStringExtra("title"))
                .putExtra("body", source.getStringExtra("body"))
                .putExtra("checkin", source.getStringExtra("checkin"));
        PendingIntent pi = PendingIntent.getBroadcast(context, Math.abs(id.hashCode()) + 50, fire,
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        try {
            am.setAndAllowWhileIdle(android.app.AlarmManager.RTC_WAKEUP,
                    System.currentTimeMillis() + 15 * 60 * 1000L, pi);
        } catch (Throwable ignored) {
        }
    }

    private void postSleepConfirmation(Context context) {
        ensureChannel(context);
        NotificationCompat.Builder builder = new NotificationCompat.Builder(context, CHANNEL)
                .setSmallIcon(R.drawable.ic_bell)
                .setContentTitle("已切换到睡眠状态")
                .setContentText("今晚后续康养提醒已关闭，明早恢复。祝您好眠。")
                .setPriority(NotificationCompat.PRIORITY_LOW)
                .setAutoCancel(true)
                .setContentIntent(NotificationRouter.pending(context,
                        NotificationRouter.forTarget(context, NotificationRouter.TARGET_REMINDERS), 7302));
        try {
            NotificationManagerCompat.from(context).notify(7302, builder.build());
        } catch (SecurityException ignored) {
        }
    }

    /** 睡眠提醒后的动态复提醒：手机活跃或智能穿戴设备步数增加时提示尽快入睡。 */
    public static void postSleepFollowUp(Context context, String reason) {
        NotificationManagerCompat manager = NotificationManagerCompat.from(context);
        ensureChannelStatic(context);
        Intent open = NotificationRouter.forTarget(context, NotificationRouter.TARGET_REMINDERS)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TOP);
        PendingIntent openPi = NotificationRouter.pending(context, open, 7602);
        String body = "已经过了建议睡眠时间，" + reason + "。建议现在放下手机、调暗灯光，准备入睡。";
        NotificationCompat.Builder builder = new NotificationCompat.Builder(context, CHANNEL)
                .setSmallIcon(R.drawable.ic_bell)
                .setContentTitle("还没休息？该睡觉了")
                .setContentText(body)
                .setStyle(new NotificationCompat.BigTextStyle().bigText(body))
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setAutoCancel(true)
                .setContentIntent(openPi);
        Intent sleep = new Intent(context, ReminderAlarmReceiver.class)
                .setAction(ACTION_SLEEP_MODE)
                .putExtra("id", "sleep_followup");
        builder.addAction(0, "已准备睡了",
                PendingIntent.getBroadcast(context, 7603, sleep,
                        PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE));
        Intent snooze = new Intent(context, ReminderAlarmReceiver.class)
                .setAction(ACTION_SLEEP_SNOOZE)
                .putExtra("id", "sleep_followup");
        builder.addAction(0, "30分钟后再提醒",
                PendingIntent.getBroadcast(context, 7604, snooze,
                        PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE));
        Intent ignore = new Intent(context, ReminderAlarmReceiver.class)
                .setAction(ACTION_SLEEP_MODE)
                .putExtra("id", "sleep_followup");
        builder.addAction(0, "忽略今晚",
                PendingIntent.getBroadcast(context, 7605, ignore,
                        PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE));
        try {
            manager.notify(7602, builder.build());
        } catch (SecurityException ignored) {
        }
    }

    private static void ensureChannelStatic(Context context) {
        if (Build.VERSION.SDK_INT >= 26) {
            NotificationManager manager = context.getSystemService(NotificationManager.class);
            if (manager == null) return;
            NotificationChannel channel = new NotificationChannel(CHANNEL,
                    "康养时段提醒", NotificationManager.IMPORTANCE_HIGH);
            channel.setDescription("睡眠复提醒、日程提醒");
            channel.enableVibration(true);
            manager.createNotificationChannel(channel);
        }
    }

    private void ensureChannel(Context context) {
        if (Build.VERSION.SDK_INT >= 26) {
            NotificationManager manager = context.getSystemService(NotificationManager.class);
            if (manager == null) return;
            NotificationChannel channel = new NotificationChannel(CHANNEL,
                    "康养时段提醒", NotificationManager.IMPORTANCE_HIGH);
            channel.setDescription("按身体情况在不同时段提醒测量、饮食、活动与睡眠");
            channel.enableVibration(true);
            manager.createNotificationChannel(channel);
        }
    }
}

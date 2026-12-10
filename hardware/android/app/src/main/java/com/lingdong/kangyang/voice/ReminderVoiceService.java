package com.lingdong.kangyang.voice;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.os.Build;
import android.os.Handler;
import android.os.IBinder;
import android.os.Looper;
import android.speech.tts.TextToSpeech;
import android.util.Log;

import androidx.core.app.NotificationCompat;
import androidx.core.app.NotificationManagerCompat;
import androidx.core.content.ContextCompat;

import java.util.Locale;

/**
 * 提醒到点语音播报：所有 HealthTask/自定义提醒统一走这里。
 * 播报文案由 ReminderAlarmReceiver 生成，连续播 2 次。
 */
public class ReminderVoiceService extends Service {
    private static final String TAG = "ReminderVoice";
    private static final String CHANNEL = "wellness_reminder";
    private static final String EXTRA_TEXT = "voice_text";
    private static final String EXTRA_NOTIFICATION_ID = "voice_notification_id";
    private static final String EXTRA_TITLE = "voice_title";

    private TextToSpeech tts;
    private final Handler handler = new Handler(Looper.getMainLooper());
    private boolean stopped;

    public static void start(Context context, int notificationId, String title, String text) {
        Intent intent = new Intent(context, ReminderVoiceService.class)
                .putExtra(EXTRA_NOTIFICATION_ID, notificationId)
                .putExtra(EXTRA_TITLE, title)
                .putExtra(EXTRA_TEXT, text);
        try {
            ContextCompat.startForegroundService(context, intent);
        } catch (Throwable e) {
            Log.w(TAG, "start failed: " + e.getMessage());
        }
    }

    @Override
    public int onStartCommand(Intent intent, int flags, int startId) {
        String text = intent == null ? "" : intent.getStringExtra(EXTRA_TEXT);
        String title = intent == null ? "康养提醒" : intent.getStringExtra(EXTRA_TITLE);
        int notificationId = intent == null ? 7600 : intent.getIntExtra(EXTRA_NOTIFICATION_ID, 7600);
        if (text == null) text = "";
        if (title == null || title.trim().isEmpty()) title = "康养提醒";

        startForeground(notificationId, buildNotification(notificationId, title, text));
        if (!VoiceRobotStore.reminderVoiceEnabled(this)) {
            Log.i(TAG, "reminder voice disabled by user; notification only");
            handler.postDelayed(this::stopSelf, 1500);
            return START_NOT_STICKY;
        }
        speakTwice(text);
        return START_NOT_STICKY;
    }

    private void speakTwice(String text) {
        if (text == null || text.trim().isEmpty()) {
            stopSelf();
            return;
        }
        tts = new TextToSpeech(getApplicationContext(), status -> {
            if (status != TextToSpeech.SUCCESS) {
                Log.w(TAG, "tts init failed status=" + status);
                stopSelf();
                return;
            }
            int lang = tts.setLanguage(Locale.SIMPLIFIED_CHINESE);
            if (lang == TextToSpeech.LANG_MISSING_DATA || lang == TextToSpeech.LANG_NOT_SUPPORTED) {
                lang = tts.setLanguage(Locale.CHINA);
            }
            if (lang == TextToSpeech.LANG_MISSING_DATA || lang == TextToSpeech.LANG_NOT_SUPPORTED) {
                Log.w(TAG, "tts Chinese unavailable");
                stopSelf();
                return;
            }
            tts.setSpeechRate(0.9f);
            tts.setPitch(1.0f);
            // 连续两次：QUEUE_ADD 保证第二遍排在第一遍之后。
            tts.speak(text, TextToSpeech.QUEUE_FLUSH, null, "reminder-1");
            tts.speak(text, TextToSpeech.QUEUE_ADD, null, "reminder-2");
            handler.postDelayed(() -> stopSelf(), 20000);
        });
    }

    private Notification buildNotification(int notificationId, String title, String text) {
        ensureChannel();
        title = NotificationText.clean(title, "康养提醒");
        text = NotificationText.clean(text, "点开查看康养提醒");
        Intent open = NotificationRouter.forTarget(this, NotificationRouter.TARGET_REMINDERS)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TOP);
        PendingIntent pi = NotificationRouter.pending(this, open, notificationId);
        return new NotificationCompat.Builder(this, CHANNEL)
                .setSmallIcon(R.drawable.ic_bell)
                .setContentTitle(title)
                .setContentText(text)
                .setStyle(new NotificationCompat.BigTextStyle().bigText(text))
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setCategory(NotificationCompat.CATEGORY_REMINDER)
                .setAutoCancel(true)
                .setContentIntent(pi)
                .build();
    }

    private void ensureChannel() {
        if (Build.VERSION.SDK_INT < 26) return;
        NotificationManager manager = getSystemService(NotificationManager.class);
        if (manager == null) return;
        NotificationChannel channel = new NotificationChannel(
                CHANNEL, "康养时段提醒", NotificationManager.IMPORTANCE_HIGH);
        channel.setDescription("所有康养提醒到点通知与语音播报");
        channel.enableVibration(true);
        manager.createNotificationChannel(channel);
    }

    @Override
    public void onDestroy() {
        stopped = true;
        handler.removeCallbacksAndMessages(null);
        if (tts != null) {
            try {
                tts.stop();
                tts.shutdown();
            } catch (Throwable ignored) {
            }
            tts = null;
        }
        super.onDestroy();
    }

    @Override
    public IBinder onBind(Intent intent) {
        return null;
    }
}

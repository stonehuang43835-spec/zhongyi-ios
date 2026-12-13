package com.lingdong.kangyang.voice;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Intent;
import android.os.Build;
import android.os.IBinder;
import android.util.Base64;
import android.util.Log;

import androidx.core.app.NotificationCompat;

import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.InputStream;

/**
 * 今日首检后台分析：用户离开页面后继续上传两张照片并等待后端分析，
 * 完成后发通知，点击回到 FirstCheckActivity 查看结果。
 */
public class FirstCheckAnalysisService extends Service {
    public static final String TAG = "FirstCheckBg";
    public static final String ACTION_START = "com.lingdong.kangyang.voice.FIRST_CHECK_START";
    public static final String ACTION_RESULT = "com.lingdong.kangyang.voice.FIRST_CHECK_RESULT";
    public static final String EXTRA_FACE = "face_path";
    public static final String EXTRA_TONGUE = "tongue_path";
    public static final String EXTRA_MEMBER = "member_id";
    public static final String EXTRA_OK = "ok";
    public static final String EXTRA_MESSAGE = "message";
    public static final String EXTRA_DATA = "data";
    public static final String PREFS = "first_check_background";
    public static final String KEY_RESULT = "last_result";
    public static final String KEY_AT = "last_result_at";
    private static final String CHANNEL = "first_check_analysis";
    private static final int NOTIFICATION_ID = 7320;

    private static volatile boolean running;

    public static boolean isRunning() {
        return running;
    }

    @Override
    public int onStartCommand(Intent intent, int flags, int startId) {
        if (intent == null) {
            stopSelf();
            return START_NOT_STICKY;
        }
        running = true;
        startForeground(NOTIFICATION_ID, notification("首检分析中", "正在分析正面照和舌照，可在后台完成", 15));
        String face = intent.getStringExtra(EXTRA_FACE);
        String tongue = intent.getStringExtra(EXTRA_TONGUE);
        String member = intent.getStringExtra(EXTRA_MEMBER);
        new Thread(() -> analyze(face, tongue, member), "first-check-bg").start();
        return START_NOT_STICKY;
    }

    private void analyze(String facePath, String tonguePath, String member) {
        try {
            String face = readBase64(facePath);
            String tongue = readBase64(tonguePath);
            if (face.isEmpty() || tongue.isEmpty()) {
                finish(false, "照片读取失败，请重新拍照", null);
                return;
            }
            JSONObject body = new JSONObject();
            body.put("face_image", "data:image/jpeg;base64," + face);
            body.put("tongue_image", "data:image/jpeg;base64," + tongue);
            if (member != null && !member.isEmpty()) body.put("member_id", member);
            new ApiClient(this).longTimeout(300_000)
                    .post("/api/v1/first-check/analyze", body, new ApiClient.JsonCallback() {
                        @Override public void onSuccess(JSONObject data) {
                            JSONObject payload = data == null ? null : data.optJSONObject("Data");
                            if (payload == null) payload = data;
                            if (payload == null) {
                                finish(false, "首检没有返回结果，请稍后再试", null);
                            } else {
                                finish(true, "首检已完成，可在今日首检页查看", payload);
                            }
                        }

                        @Override public void onError(String message) {
                            finish(false, "首检分析失败：" + message, null);
                        }
                    });
        } catch (Throwable exc) {
            Log.w(TAG, "background analyze failed: " + exc.getMessage());
            finish(false, "首检分析失败，请稍后再试", null);
        }
    }

    private void finish(boolean ok, String message, JSONObject data) {
        running = false;
        try {
            getSharedPreferences(PREFS, MODE_PRIVATE).edit()
                    .putBoolean(EXTRA_OK, ok)
                    .putString(EXTRA_MESSAGE, message)
                    .putString(KEY_RESULT, data == null ? "" : data.toString())
                    .putLong(KEY_AT, System.currentTimeMillis())
                    .apply();
        } catch (Throwable ignored) {
        }
        Intent result = new Intent(ACTION_RESULT);
        result.setPackage(getPackageName());
        result.putExtra(EXTRA_OK, ok);
        result.putExtra(EXTRA_MESSAGE, message);
        result.putExtra(KEY_RESULT, data == null ? "" : data.toString());
        sendBroadcast(result);

        // 2026-12-11 用户要求：首检允许在后台跑完，但不要给用户弹"已完成"通知。
        // 但完成/失败仍要**语音播报**（弱提醒，不打扰）。
        speakResult(ok, message);
        // 前台服务本身必须有通知（Android 8+ 限制），这里只把它撤掉，不再发新通知。
        NotificationManager manager = (NotificationManager) getSystemService(NOTIFICATION_SERVICE);
        if (manager != null) {
            manager.cancel(NOTIFICATION_ID);
        }
        stopForeground(STOP_FOREGROUND_REMOVE);
        stopSelf();
    }

    /** 首检结束后语音播报一句；走 ReminderVoiceService，与提醒共用语音开关。 */
    private void speakResult(boolean ok, String message) {
        try {
            if (!VoiceRobotStore.reminderVoiceEnabled(this)) return;
            String name = new SessionStore(this).displayName();
            if (name == null) name = "";
            name = name.trim();
            if (name.endsWith("主人")) name = name.substring(0, name.length() - 2);
            String prefix = name.isEmpty() ? "" : name + "，";
            String speech = ok
                    ? prefix + "今日首检已完成，打开今日首检就能看到结果。"
                    : prefix + "今日首检没有完成，稍后再试一次。";
            ReminderVoiceService.start(this, NOTIFICATION_ID + 90, "今日首检", speech);
        } catch (Throwable exc) {
            Log.w(TAG, "speak result failed: " + exc.getMessage());
        }
    }

    private String readBase64(String path) {
        if (path == null || path.isEmpty()) return "";
        File file = new File(path);
        if (!file.isFile()) return "";
        try (InputStream in = new FileInputStream(file);
             ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            byte[] buffer = new byte[8192];
            int read;
            while ((read = in.read(buffer)) > 0) out.write(buffer, 0, read);
            return Base64.encodeToString(out.toByteArray(), Base64.NO_WRAP);
        } catch (Throwable exc) {
            return "";
        }
    }

    private Notification notification(String title, String text, int progress) {
        title = NotificationText.clean(title, "今日首检");
        text = NotificationText.clean(text, "点开查看今日首检");
        NotificationManager manager = (NotificationManager) getSystemService(NOTIFICATION_SERVICE);
        if (Build.VERSION.SDK_INT >= 26 && manager != null) {
            NotificationChannel channel = new NotificationChannel(CHANNEL, "今日首检",
                    NotificationManager.IMPORTANCE_LOW);
            channel.setSound(null, null);
            channel.enableVibration(false);
            channel.setShowBadge(false);
            manager.createNotificationChannel(channel);
        }
        Intent open = new Intent(this, FirstCheckActivity.class)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TOP);
        int flags = PendingIntent.FLAG_UPDATE_CURRENT;
        if (Build.VERSION.SDK_INT >= 23) flags |= PendingIntent.FLAG_IMMUTABLE;
        PendingIntent pending = PendingIntent.getActivity(this, 7321, open, flags);
        NotificationCompat.Builder builder = new NotificationCompat.Builder(this, CHANNEL)
                .setSmallIcon(R.drawable.ic_leaf)
                .setContentTitle(title)
                .setContentText(text)
                .setContentIntent(pending)
                .setAutoCancel(true)
                .setOngoing(progress < 100);
        if (progress < 100) {
            builder.setProgress(100, Math.max(1, progress), false)
                    .setPriority(NotificationCompat.PRIORITY_LOW);
        }
        return builder.build();
    }

    @Override
    public IBinder onBind(Intent intent) {
        return null;
    }
}

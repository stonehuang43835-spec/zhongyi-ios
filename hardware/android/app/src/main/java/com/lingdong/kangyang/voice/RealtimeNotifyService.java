package com.lingdong.kangyang.voice;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.os.Build;
import android.os.IBinder;
import android.util.Log;

import androidx.core.app.NotificationCompat;

import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.net.HttpURLConnection;
import java.net.URL;

/** 常驻实时通知服务：SSE 长连接，家庭申请/审核结果秒级到达。 */
public class RealtimeNotifyService extends Service {
    private static final String TAG = "RealtimeNotify";
    private static final String CHANNEL = "realtime_notify";
    public static final String ACTION_DATA_SYNC = "com.lingdong.kangyang.voice.DATA_SYNC";
    private static final String PREF_SYNC = "realtime_sync";
    private static final String KEY_VERSION = "version";
    private static final int NOTIFICATION_ID = 7200;
    private volatile boolean running;
    private Thread streamThread;

    @Override
    public void onCreate() {
        super.onCreate();
        ensureChannel();
        Notification notification = new NotificationCompat.Builder(this, CHANNEL)
                .setSmallIcon(R.drawable.ic_bell)
                .setContentTitle("康养提醒服务运行中")
                .setContentText("家庭加入申请与审核结果会实时提醒")
                .setPriority(NotificationCompat.PRIORITY_MIN)
                .setOngoing(true)
                .setContentIntent(PendingIntent.getActivity(this, 0,
                        new Intent(this, MainActivity.class),
                        PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE))
                .build();
        startForeground(NOTIFICATION_ID, notification);
    }

    @Override
    public int onStartCommand(Intent intent, int flags, int startId) {
        if (intent != null && "stop".equals(intent.getAction())) {
            stopSelf();
            return START_NOT_STICKY;
        }
        if (!running) {
            running = true;
            streamThread = new Thread(this::streamLoop, "realtime-notify");
            streamThread.start();
        }
        return START_STICKY;
    }

    private void streamLoop() {
        // 3 秒轮询一次家庭申请/审核状态；普通短请求可穿透 nginx，避免 SSE 被代理缓冲。
        int tick = 0;
        while (running) {
            try {
                SessionStore store = new SessionStore(getApplicationContext());
                String token = store.token();
                if (token == null || token.trim().isEmpty()) {
                    Log.i(TAG, "no token, stop service");
                    break;
                }
                FamilyJoinNotifier.checkAll(getApplicationContext());
                FamilyAlertNotifier.poll(getApplicationContext());
                checkDataVersion();
                // 实时定位请求：每 ~15 秒检查一次（急事找老人时最多等 15 秒）。
                if (++tick % 5 == 0) {
                    LiveLocationReporter.pollAndReport(getApplicationContext());
                }
                Thread.sleep(3000);
            } catch (InterruptedException e) {
                Thread.currentThread().interrupt();
                break;
            } catch (Throwable e) {
                Log.w(TAG, "realtime poll failed: " + e.getMessage());
                try {
                    Thread.sleep(3000);
                } catch (InterruptedException ignored) {
                    Thread.currentThread().interrupt();
                    break;
                }
            }
        }
        running = false;
        stopSelf();
    }

    private void checkDataVersion() {
        try {
            SessionStore store = new SessionStore(getApplicationContext());
            String token = store.token();
            if (token == null || token.trim().isEmpty()) return;
            String base = store.server().replaceAll("/+$", "");
            java.net.HttpURLConnection conn = (java.net.HttpURLConnection)
                    new java.net.URL(base + "/api/v1/sync/state").openConnection();
            conn.setConnectTimeout(6000);
            conn.setReadTimeout(6000);
            conn.setRequestProperty("Authorization", "Bearer " + token);
            conn.setRequestProperty("Cache-Control", "no-store");
            int code = conn.getResponseCode();
            java.io.InputStream input = code >= 200 && code < 300
                    ? conn.getInputStream() : conn.getErrorStream();
            String body = readAll(input);
            conn.disconnect();
            if (code < 200 || code >= 300 || body == null) return;
            org.json.JSONObject json = new org.json.JSONObject(body);
            org.json.JSONObject data = json.optJSONObject("Data");
            if (data == null) data = json.optJSONObject("data");
            if (data == null) data = json;
            String version = data.optString("version", "");
            if (version.isEmpty()) return;
            String prefsName = PREF_SYNC + "_" + store.memberId();
            android.content.SharedPreferences prefs =
                    getSharedPreferences(prefsName, MODE_PRIVATE);
            String old = prefs.getString(KEY_VERSION, "");
            if (!old.isEmpty() && !old.equals(version)) {
                Intent intent = new Intent(ACTION_DATA_SYNC);
                intent.setPackage(getPackageName());
                sendBroadcast(intent);
                Log.i(TAG, "data version changed, broadcast sync");
            }
            prefs.edit().putString(KEY_VERSION, version).apply();
        } catch (Throwable e) {
            Log.w(TAG, "checkDataVersion failed: " + e.getMessage());
        }
    }

    private static String readAll(java.io.InputStream input) {
        if (input == null) return "";
        try (java.io.BufferedReader reader = new java.io.BufferedReader(
                new java.io.InputStreamReader(input, java.nio.charset.StandardCharsets.UTF_8))) {
            StringBuilder sb = new StringBuilder();
            String line;
            while ((line = reader.readLine()) != null) sb.append(line);
            return sb.toString();
        } catch (Throwable e) {
            return "";
        }
    }

    private void ensureChannel() {
        if (Build.VERSION.SDK_INT >= 26) {
            NotificationManager manager = getSystemService(NotificationManager.class);
            if (manager == null) return;
            NotificationChannel channel = new NotificationChannel(CHANNEL,
                    "实时提醒服务", NotificationManager.IMPORTANCE_MIN);
            channel.setDescription("保持家庭申请与审核结果实时送达");
            channel.setShowBadge(false);
            manager.createNotificationChannel(channel);
        }
    }

    @Override
    public void onDestroy() {
        running = false;
        if (streamThread != null) streamThread.interrupt();
        super.onDestroy();
    }

    @Override
    public IBinder onBind(Intent intent) {
        return null;
    }

    public static void start(Context context) {
        try {
            Intent intent = new Intent(context, RealtimeNotifyService.class);
            if (Build.VERSION.SDK_INT >= 26) {
                context.startForegroundService(intent);
            } else {
                context.startService(intent);
            }
        } catch (Throwable e) {
            Log.w(TAG, "start realtime service failed: " + e.getMessage());
        }
    }

    public static void stop(Context context) {
        try {
            Intent intent = new Intent(context, RealtimeNotifyService.class);
            intent.setAction("stop");
            context.stopService(intent);
        } catch (Throwable ignored) {
        }
    }
}

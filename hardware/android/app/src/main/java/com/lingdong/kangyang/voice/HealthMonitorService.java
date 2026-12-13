package com.lingdong.kangyang.voice;

import android.Manifest;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.content.pm.ServiceInfo;
import android.hardware.Sensor;
import android.hardware.SensorEvent;
import android.hardware.SensorEventListener;
import android.hardware.SensorManager;
import android.os.Build;
import android.os.Handler;
import android.os.IBinder;
import android.os.Looper;

import androidx.core.app.NotificationCompat;
import androidx.core.app.ServiceCompat;

/**
 * 常驻健康监测前台服务：App 退到后台/用户不打开时，仍周期性同步智能穿戴设备数据并检查异常，
 * 异常实时推送通知栏（AnomalyNotifier），满足「常活跃、实时提醒」的要求。
 */
public class HealthMonitorService extends Service {
    private static final String CHANNEL = "health_monitor";
    private static final int FOREGROUND_ID = 9001;
    private static final long TICK_MS = 60_000L; // 60s 一轮（前台服务常驻）

    private final Handler handler = new Handler(Looper.getMainLooper());
    private int tickCount;
    /** task-35：步数传感器（无权限/不支持时降级为仅 App 打开重置计时）。 */
    private SensorManager sensorManager;
    private SensorEventListener stepListener;
    private final Runnable tick = new Runnable() {
        @Override
        public void run() {
            tickCount++;
            boolean autoSyncRunning = RingAutoSync.isRunning();
            boolean bpMeasuring = RingBpMonitor.isMeasuring();
            try {
                // 0) 调度可观测：确认 60s 巡检在跑、以及这一轮被谁占着（task-8）。
                android.util.Log.d("HealthMonitor", "tick #" + tickCount
                        + " foreground=" + running + " autoSyncRunning=" + autoSyncRunning
                        + " bpMeasuring=" + bpMeasuring);
                // 1) 自动血压优先拿窗口（task-11：若先跑 sync，measureIfDue 看到的 autoSyncRunning
                //    必然为 true，导致 BP 在稳态永远 skip: autoSyncRunning）。
                RingBpMonitor.measureIfDue(getApplicationContext());
                // 1.5) 每 5 分钟核对账号下最近活跃设备（黄磊 IZ18 / 旧 C16 并存场景），
                //      切换后下一轮自动同步会读取当前佩戴设备；内部 10 分钟节流。
                if (tickCount == 1 || tickCount % 5 == 0) {
                    RingDeviceRestore.maybeRestore(getApplicationContext(), false, null);
                }
                // 2) 静默同步智能穿戴设备数据（task-11：已连接时也按 FRESH_MS 新鲜度门控，避免每 60s 全量读）
                RingAutoSync.maybeSync(getApplicationContext());
                // 2.5) 低电量 / 长时间未同步提醒（2026-12-12）：
                //      用户实测设备从 16:43 起失联，首页却一直显示 6 小时前的「电量 81%」，
                //      没有任何提示。这里每分钟巡检一次，≤10% 提醒充电、>2h 无数据提醒检查设备。
                WearableAlertNotifier.check(getApplicationContext());
                // 3) 拉取最新 summary 检查异常并实时通知
                AnomalyNotifier.checkFromBackend(getApplicationContext(), "");
                // 4) 久坐判定 + 每日个性化提醒（task-35）
                SedentaryReminder.check(getApplicationContext());
                // 5) 首页天气：每天 06:00 后第一次巡检后台更新（用户 6 点后打开首页即是最新）
                HomeWeather.refreshIfDue(getApplicationContext(), null, false);
                // 6) 每 10 分钟把最新抓取写入数据表；AI 快照在 2 小时边界前预取
                DataPrefetcher.maybePersistEvery10Min(getApplicationContext());
                DataPrefetcher.maybePrefetchForSlot(getApplicationContext());
                AiSlotPrefetcher.maybePrefetch(getApplicationContext());
            } catch (Throwable e) {
                android.util.Log.w("HealthMonitor", "tick #" + tickCount + " error", e);
            }
            handler.postDelayed(this, TICK_MS);
        }
    };

    @Override
    public void onCreate() {
        super.onCreate();
        createChannels();
        SedentaryReminder.ensureChannel(this);
        startStepCounter();
        running = true;
        try {
            Notification notification = buildForegroundNotification();
            if (Build.VERSION.SDK_INT >= 29) {
                ServiceCompat.startForeground(this, FOREGROUND_ID, notification,
                        ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC);
            } else {
                startForeground(FOREGROUND_ID, notification);
            }
        } catch (Throwable e) {
            android.util.Log.e("HealthMonitor", "startForeground failed", e);
            running = false;
            stopSelf();
            return;
        }
        handler.post(tick);
        // 服务由开机/自启拉起时先预取一次，不等用户打开 App 才开始取数。
        DataPrefetcher.prefetch(getApplicationContext(), "service-start");
    }

    @Override
    public int onStartCommand(Intent intent, int flags, int startId) {
        return START_STICKY;
    }

    @Override
    public void onDestroy() {
        running = false;
        handler.removeCallbacks(tick);
        if (sensorManager != null && stepListener != null) {
            try {
                sensorManager.unregisterListener(stepListener);
            } catch (Throwable ignored) {
            }
        }
        super.onDestroy();
    }

    /**
     * task-35：注册 TYPE_STEP_COUNTER 记录最近活动时间；无 ACTIVITY_RECOGNITION 权限
     * 或设备无传感器时降级（仅靠打开 App/上报重置计时），不阻塞前台服务。
     */
    private void startStepCounter() {
        try {
            if (Build.VERSION.SDK_INT >= 29
                    && checkSelfPermission(Manifest.permission.ACTIVITY_RECOGNITION)
                    != PackageManager.PERMISSION_GRANTED) {
                android.util.Log.i("HealthMonitor",
                        "step counter unavailable (no ACTIVITY_RECOGNITION), fallback: app-open/report reset");
                return;
            }
            sensorManager = (SensorManager) getSystemService(Context.SENSOR_SERVICE);
            if (sensorManager == null) return;
            Sensor sensor = sensorManager.getDefaultSensor(Sensor.TYPE_STEP_COUNTER);
            if (sensor == null) {
                android.util.Log.i("HealthMonitor", "no TYPE_STEP_COUNTER, fallback");
                return;
            }
            stepListener = new SensorEventListener() {
                @Override public void onSensorChanged(SensorEvent event) {
                    if (event == null || event.values == null || event.values.length == 0) return;
                    SedentaryReminder.onStepCounter(getApplicationContext(), (long) event.values[0]);
                }

                @Override public void onAccuracyChanged(Sensor sensor, int accuracy) { }
            };
            sensorManager.registerListener(stepListener, sensor, SensorManager.SENSOR_DELAY_NORMAL);
            android.util.Log.i("HealthMonitor", "step counter registered");
        } catch (Throwable e) {
            android.util.Log.w("HealthMonitor", "step counter register failed: " + e.getMessage());
        }
    }

    @Override
    public IBinder onBind(Intent intent) {
        return null;
    }

    private void createChannels() {
        try {
            NotificationManager manager = getSystemService(NotificationManager.class);
            if (manager == null) return;
            NotificationChannel channel = new NotificationChannel(CHANNEL, "健康监测服务",
                    NotificationManager.IMPORTANCE_LOW);
            channel.setDescription("灵动康养云在后台持续同步智能穿戴设备数据并监测健康异常");
            manager.createNotificationChannel(channel);
            AnomalyNotifier.ensureChannel(this);
        } catch (Throwable ignored) {
        }
    }

    private Notification buildForegroundNotification() {
        Intent open = NotificationRouter.forTarget(this, NotificationRouter.TARGET_HEALTH_STATUS);
        PendingIntent pi = NotificationRouter.pending(this, open, 9001);
        return new NotificationCompat.Builder(this, CHANNEL)
                .setSmallIcon(R.drawable.ic_bell)
                .setContentTitle("灵动康养云 · 健康监测中")
                .setContentText("每5分钟同步智能穿戴设备数据，每10分钟保存健康数据表；异常会立即提醒")
                .setOngoing(true)
                .setPriority(NotificationCompat.PRIORITY_LOW)
                .setContentIntent(pi)
                .build();
    }

    public static volatile boolean running;

    public static boolean isRunning() { return running; }

    public static void start(Context context) {
        try {
            Intent intent = new Intent(context, HealthMonitorService.class);
            if (android.os.Build.VERSION.SDK_INT >= 26) {
                context.startForegroundService(intent);
            } else {
                context.startService(intent);
            }
        } catch (Throwable ignored) {
        }
    }
}

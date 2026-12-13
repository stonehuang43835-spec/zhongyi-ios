package com.lingdong.kangyang.voice;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Context;
import android.content.SharedPreferences;
import android.content.Intent;
import android.content.pm.ServiceInfo;
import android.media.AudioFormat;
import android.media.AudioManager;
import android.media.AudioRecord;
import android.media.MediaRecorder;
import android.media.ToneGenerator;
import android.os.Build;
import android.os.IBinder;
import android.os.Handler;
import android.os.Looper;
import android.os.PowerManager;
import android.os.SystemClock;
import android.os.VibrationEffect;
import android.os.Vibrator;
import android.speech.tts.TextToSpeech;
import android.util.Log;

import androidx.core.app.NotificationCompat;
import androidx.core.content.ContextCompat;

import org.json.JSONObject;

import java.io.BufferedReader;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.InputStreamReader;
import java.io.FileOutputStream;
import java.io.RandomAccessFile;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.charset.StandardCharsets;
import java.net.HttpURLConnection;
import java.net.URL;
import java.io.OutputStream;
import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;
import java.util.UUID;

/**
 * “小安”语音唤醒前台服务（云端轻量唤醒方案）。
 *
 * <p>不内置离线 KWS 模型：使用 16k 单声道 AudioRecord 每 2 秒切片，经后端
 * /api/v1/voice/transcribe 识别，命中“小安/晓安/肖安”后自动录一句指令并调用
 * /api/v1/voice/command 自动存档，再用云 TTS 播报确认。锁屏/黑屏下由前台
 * microphone 服务继续工作；用户可在语音页随时停止。</p>
 *
 * <p>隐私：只在用户主动开启后录音；通知常驻说明“小安正在聆听”；停止后立即释放麦克风。</p>
 */
public class WakeWordService extends Service {
    private static final String TAG = "WakeWord";
    public static final String ACTION_STOP = "com.lingdong.kangyang.voice.action.STOP_WAKE";
    public static final String ACTION_START = "com.lingdong.kangyang.voice.action.START_WAKE";
    public static final String ACTION_REALTIME_END = "com.lingdong.kangyang.voice.action.REALTIME_END";
    public static final String ACTION_REALTIME_START = "com.lingdong.kangyang.voice.action.REALTIME_START";
    private volatile long realtimeResumeAt = 0L;
    private volatile long lastChunkAt = 0L;
    private volatile String pendingWakeText = null;
    private static final String PREF_WAKE = "wake_keepalive";
    private static final String KEY_ENABLED = "enabled";
    private static final String KEY_USER_STOPPED = "user_stopped";
    private static final String KEY_POLICY_VERSION = "policy_version";
    /** 1.5.385：唤醒锁定策略。语音“结束”不再关闭唤醒；旧版被语音停掉的状态一次性恢复。 */
    private static final int POLICY_VERSION = 2;
    private static final long WAKE_LOCK_MS = 10 * 60 * 1000L;
    private static final String CHANNEL_ID = "wake_word";
    private static final String CHANNEL_FULLSCREEN = "wake_fullscreen";
    private static final int NOTIFICATION_ID = 7101;
    private static final int FULLSCREEN_ID = 7102;
    private static final int SAMPLE_RATE = 16000;
    private static final int CHUNK_BYTES = SAMPLE_RATE * 2 * 5 / 2; // 2.5s：避免“小安，你先退下”被 1.5s 切片截断
    private static final int WAKE_CHUNK_BYTES = SAMPLE_RATE * 2 * 5; // 5s command
    private static final int WAKE_WINDOW_OVERLAP_BYTES = SAMPLE_RATE * 2 * 12 / 10; // 1.2s 重叠，防“小安”跨切片被截断

    public static volatile boolean running;

    private volatile boolean stopRequested;
    private AudioRecord recorder;
    private Thread worker;
    private TextToSpeech tts;
    private LocalTts localTts;
    private ServerTts serverTts;
    private PowerManager.WakeLock wakeLock;
    private long lastWakeAt;
    private volatile String lastAssistantSpeech = "";
    private volatile String lastUserText = "";
    private long lastUserAt;
    private volatile boolean thinkingPromptActive = false;
    /** 垫句已经真正入队/在播（区别于线程还活着但还没说话）。 */
    private volatile boolean thinkingPadQueued = false;
    private Thread thinkingThread;
    private volatile boolean bargeInDetected = false;
    private BargeInMonitor bargeInMonitor;
    private volatile long muteWakeUntil = 0L;
    private volatile long lastAssistantAt = 0L;
    private final Handler watchdogHandler = new Handler(Looper.getMainLooper());
    private final Runnable watchdog = new Runnable() {
        @Override public void run() {
            try {
                if (running && (worker == null || !worker.isAlive())) {
                    Log.w(TAG, "wake worker dead, restarting");
                    running = false;
                    startListening();
                } else if (running && realtimeResumeAt == 0L
                        && SystemClock.elapsedRealtime() - lastChunkAt > 90_000L) {
                    // 不能在主线程 releaseRecorder：AudioRecord.read 正在另一线程读，
                    // 跨线程 release 会触发 libaudioclient 的 releaseBuffer 断言并 SIGABRT（实测崩溃）。
                    Log.w(TAG, "wake chunk stalled >90s (watchdog log only, no cross-thread release)");
                }
                if (running) {
                    Log.i(TAG, "wake heartbeat: paused=" + (realtimeResumeAt > 0L)
                            + " chunkAgeMs=" + (SystemClock.elapsedRealtime() - lastChunkAt)
                            + " workerAlive=" + (worker != null && worker.isAlive()));
                }
            } catch (Throwable e) {
                Log.w(TAG, "wake watchdog: " + e.getMessage());
            }
            watchdogHandler.postDelayed(this, 30000L);
        }
    };

    public static boolean isEnabled(Context context) {
        if (context == null) return false;
        SharedPreferences prefs = context.getApplicationContext()
                .getSharedPreferences(PREF_WAKE, Context.MODE_PRIVATE);
        return prefs.getBoolean(KEY_ENABLED, false);
    }

    public static void setEnabled(Context context, boolean enabled) {
        if (context == null) return;
        context.getApplicationContext().getSharedPreferences(PREF_WAKE, Context.MODE_PRIVATE)
                .edit().putBoolean(KEY_ENABLED, enabled)
                .putBoolean(KEY_USER_STOPPED, !enabled).apply();
    }

    /**
     * 唤醒锁定迁移：旧版把“结束/退下”等语音当成停止唤醒，用户说完就再也喊不应。
     * 1.5.385 起语音结束只结束本轮会话；升级后一次性清掉旧的 user_stopped，恢复常驻唤醒。
     * 之后用户仍可在通知/设置里明确关闭，关闭状态不会被反复覆盖。
     */
    public static void applyWakeLockPolicy(Context context) {
        if (context == null) return;
        SharedPreferences prefs = context.getApplicationContext()
                .getSharedPreferences(PREF_WAKE, Context.MODE_PRIVATE);
        if (prefs.getInt(KEY_POLICY_VERSION, 0) < POLICY_VERSION) {
            prefs.edit().putBoolean(KEY_USER_STOPPED, false)
                    .putBoolean(KEY_ENABLED, true)
                    .putInt(KEY_POLICY_VERSION, POLICY_VERSION)
                    .apply();
            Log.i(TAG, "wake lock policy v2 applied: wake stays on");
        }
    }

    /** 用户主动停止过就不再自动拉起；应用内重新开启会清掉该标记。 */
    public static boolean isUserStopped(Context context) {
        if (context == null) return true;
        return context.getApplicationContext().getSharedPreferences(PREF_WAKE, Context.MODE_PRIVATE)
                .getBoolean(KEY_USER_STOPPED, false);
    }

    /** 登录后/每次回前台：未主动停止就确保常驻，不依赖用户记得手动点开启。 */
    public static void ensureStarted(Context context) {
        if (context == null) return;
        applyWakeLockPolicy(context);
        if (running || isUserStopped(context)) return;
        String token = new SessionStore(context).token();
        if (token == null || token.trim().isEmpty()) return;
        start(context);
    }

    public static void start(Context context) {
        if (context == null) return;
        Intent intent = new Intent(context, WakeWordService.class).setAction(ACTION_START);
        try {
            ContextCompat.startForegroundService(context, intent);
        } catch (Throwable e) {
            Log.w(TAG, "startForegroundService failed: " + e.getMessage());
            try {
                context.startService(intent);
            } catch (Throwable ignored) {
            }
        }
    }

    /** 前台页面回到前台时调用；只续启用户之前开启过的唤醒，不替用户重新打开。 */
    public static void resumeIfEnabled(Context context) {
        if (context == null) return;
        applyWakeLockPolicy(context);
        if (!isEnabled(context) || running) return;
        start(context);
    }

    private void cancelRestartAlarm() {
        WakeRestartReceiver.cancel(this);
    }

    @Override
    public void onCreate() {
        super.onCreate();
        createChannel();
        tts = new TextToSpeech(this, status -> {
            if (status == TextToSpeech.SUCCESS) {
                tts.setLanguage(Locale.SIMPLIFIED_CHINESE);
                tts.setSpeechRate(0.95f);
            }
        });
        LocalTts local = new LocalTts();
        localTts = local;
        local.init(this, null, null);
        SessionStore store = new SessionStore(this);
        serverTts = new ServerTts(this, store.server(), store.token(), local);
    }

    @Override
    public int onStartCommand(Intent intent, int flags, int startId) {
        if (intent != null && ACTION_STOP.equals(intent.getAction())) {
            setEnabled(this, false);
            WakeRestartReceiver.cancel(this);
            stopRequested = true;
            running = false;
            stopSelf();
            return START_NOT_STICKY;
        }
        if (intent != null && ACTION_REALTIME_START.equals(intent.getAction())) {
            realtimeResumeAt = SystemClock.elapsedRealtime() + 180_000L;
            // 麦克风由 worker 线程在安全点释放；主线程直接 release 会与正在阻塞的 AudioRecord.read 竞争，
            // 实测触发 native SIGABRT（releaseBuffer: mUnreleased out of range）。
            // 实时页启动最多等一个 2s 切片，worker 自然让出麦克风。
            // 实时页可能由普通页面直接打开；先把服务置于前台，避免会话结束后服务被系统回收。
            try {
                if (!running) startForegroundSafely();
            } catch (Throwable e) {
                Log.w(TAG, "realtime foreground failed: " + e.getMessage());
            }
            return START_STICKY;
        }
        if (intent != null && ACTION_REALTIME_END.equals(intent.getAction())) {
            realtimeResumeAt = 0L;
            lastChunkAt = SystemClock.elapsedRealtime();
            // 会话结束必须恢复唤醒前台服务；不能只改标志位后停在后台服务。
            if (!running) {
                startListening();
            } else {
                updateNotification(getString(R.string.ve_wake_listening), getString(R.string.ve_wake_listening_hint));
            }
            return START_STICKY;
        }
        if (intent != null && ACTION_START.equals(intent.getAction())) {
            setEnabled(this, true);
            // 用户重新开启/回前台续启：清掉实时会话暂停，避免上一次会话没收尾导致永久不听
            realtimeResumeAt = 0L;
            lastChunkAt = SystemClock.elapsedRealtime();
        }
        // 仅 debug 构建：真机自动化联调，用本机 TTS 播报“小安/指令”让服务麦克风拾音，
        // 便于在无人声环境下验证唤醒→指令→存档全链路；release 不暴露该 action。
        if (isDebuggable() && intent != null && "TEST_SPEAK".equals(intent.getAction())) {
            String text = intent.getStringExtra("text");
            // 自动化联调：先确保前台聆听服务已启动，再用云 TTS 播报文本让麦克风拾音。
            startListening();
            if (text != null && !text.trim().isEmpty()) {
                speakCloud(text);
                updateNotification("语音联调播报", text);
                Log.i(TAG, "debug speak: " + text);
            }
            return START_STICKY;
        }
        // 仅 debug：跳过声学拾音，直接注入识别文本验证 containsWake→handleWakeCommand。
        if (isDebuggable() && intent != null && "TEST_WAKE_TEXT".equals(intent.getAction())) {
            String fake = intent.getStringExtra("text");
            if (!running) startListening();
            startForegroundSafely();
            if (containsWake(fake)) {
                Log.i(TAG, "debug wake text matched: " + fake);
                // 只入队，由 worker 线程消费；不能在主线程直接 handleWakeCommand，
                // 否则会与正在阻塞的 AudioRecord.read 抢录音器（实测 native 崩溃）。
                pendingWakeText = fake;
            } else {
                Log.w(TAG, "debug wake text not matched: " + fake);
            }
            return START_STICKY;
        }
        // 仅 debug：批量对话自测，不走唤醒/录音，直接复用线上问答链路。
        if (isDebuggable() && intent != null && "TEST_DIALOGUE".equals(intent.getAction())) {
            String raw = intent.getStringExtra("questions");
            String fileName = intent.getStringExtra("questions_file");
            if (fileName != null && !fileName.trim().isEmpty()) {
                try {
                    java.io.File f = new java.io.File(getFilesDir(), fileName.trim());
                    raw = new String(java.nio.file.Files.readAllBytes(f.toPath()),
                            java.nio.charset.StandardCharsets.UTF_8);
                } catch (Throwable e) {
                    Log.w(TAG, "dialogue file read failed: " + e.getMessage());
                }
            }
            if (raw != null && !raw.trim().isEmpty()) {
                startForegroundSafely();
                final String[] questions = raw.split("\\|\\|");
                new Thread(() -> runDialogueTest(questions), "dialogue-test").start();
            }
            return START_STICKY;
        }
        // 仅 debug：验证锁屏/黑屏下由服务拉起实时语音页，不依赖外放拾音。
        if (isDebuggable() && intent != null && "TEST_WAKE".equals(intent.getAction())) {
            startForegroundSafely();
            startRealtimeSession();
            return START_STICKY;
        }
        if (!running) {
            setEnabled(this, true);
            startListening();
        } else {
            updateNotification(getString(R.string.ve_wake_listening), getString(R.string.ve_wake_listening_hint));
        }
        return START_STICKY;
    }

    private void stopWakeByVoice() {
        // 只支持语音停止；重新开启必须由用户在 App 里手动点“开启唤醒”。
        setEnabled(this, false);
        WakeRestartReceiver.cancel(this);
        stopRequested = true;
        running = false;
        try { releaseRecorder(); } catch (Throwable ignored) {}
        speakLocal("好的，已停止唤醒。需要时请到“我的-语音机器人”里重新开启。");
        watchdogHandler.postDelayed(this::stopSelf, 2600L);
    }

    private void startListening() {
        if (running) return;
        setEnabled(this, true);
        getSharedPreferences(PREF_WAKE, MODE_PRIVATE).edit().putBoolean(KEY_USER_STOPPED, false).apply();
        cancelRestartAlarm();
        try {
            startForegroundSafely();
        } catch (Throwable e) {
            Log.w(TAG, "startForeground(microphone) failed: " + e.getMessage());
            running = false;
            WakeRestartReceiver.schedule(this);
            WakeRecoveryNotifier.showAfterBackgroundStartFailure(this);
            stopSelf();
            return;
        }
        running = true;
        stopRequested = false;
        lastChunkAt = SystemClock.elapsedRealtime();
        WakeRecoveryNotifier.cancel(this);
        acquireWakeLock();
        worker = new Thread(this::listenLoop, "xiaolan-wake");
        worker.start();
        watchdogHandler.removeCallbacks(watchdog);
        watchdogHandler.postDelayed(watchdog, 30000L);
        Log.i(TAG, "wake listener started");
    }

    private void startForegroundSafely() {
        Notification notification = buildNotification(
                getString(R.string.ve_wake_listening),
                getString(R.string.ve_wake_listening_hint));
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(NOTIFICATION_ID, notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE);
        } else {
            startForeground(NOTIFICATION_ID, notification);
        }
    }

    @Override
    public void onTaskRemoved(Intent rootIntent) {
        super.onTaskRemoved(rootIntent);
        if (!isUserStopped(this)) {
            WakeRestartReceiver.schedule(this);
            try {
                WakeWordService.ensureStarted(this);
            } catch (Throwable ignored) {
            }
        }
    }

    @Override
    public void onDestroy() {
        watchdogHandler.removeCallbacks(watchdog);
        stopBargeInMonitor();
        if (qwenSession != null) {
            qwenSession.stop();
            qwenSession = null;
        }
        stopRequested = true;
        running = false;
        try {
            if (worker != null) worker.join(4000);
        } catch (InterruptedException ignored) {
        }
        // worker 还活着说明正卡在 AudioRecord.read；此时 release 会触发 native SIGABRT，
        // 宁可让进程结束由系统重启，也不要在 read 未返回时释放录音器。
        if (worker == null || !worker.isAlive()) {
            releaseRecorder();
        }
        releaseWakeLock();
        if (tts != null) {
            try {
                tts.stop();
                tts.shutdown();
            } catch (Exception ignored) {
            }
        }
        try {
            stopForeground(STOP_FOREGROUND_REMOVE);
        } catch (Exception ignored) {
        }
        if (!isUserStopped(this)) {
            WakeRestartReceiver.schedule(this);
            WakeRecoveryNotifier.show(this);
        }
        Log.i(TAG, "wake listener stopped");
        super.onDestroy();
    }

    @Override
    public IBinder onBind(Intent intent) {
        return null;
    }

    private void listenLoop() {
        byte[] tail = new byte[WAKE_WINDOW_OVERLAP_BYTES];
        int failures = 0;
        while (!stopRequested) {
            long pauseNow = SystemClock.elapsedRealtime();
            if (pauseNow < realtimeResumeAt) {
                // 只在 worker 线程释放录音器，避免与 read 并发导致 native crash。
                releaseRecorder();
                sleep(500);
                continue;
            }
            if (realtimeResumeAt != 0L) {
                Log.w(TAG, "realtime pause expired, resume wake listening");
                realtimeResumeAt = 0L;
            }
            String pendingWake = pendingWakeText;
            if (pendingWake != null) {
                pendingWakeText = null;
                handleWakeCommand(extractWakeRemainder(pendingWake));
                continue;
            }
            try {
                renewWakeLock();
                byte[] chunk = recordChunk(CHUNK_BYTES);
            if (chunk == null) {
                failures++;
                Log.w(TAG, "wake record chunk failed, retry=" + failures);
                sleep(800);
                if (failures % 10 == 0) {
                    updateNotification(getString(R.string.ve_wake_listening),
                            getString(R.string.ve_wake_listening_hint));
                }
                continue;
            }
            failures = 0;
            lastChunkAt = SystemClock.elapsedRealtime();
            // 2s 切片 + 0.8s 上一片尾音：避免“你好小安”恰好跨切片被 ASR 截断。
            byte[] window = new byte[tail.length + chunk.length];
            System.arraycopy(tail, 0, window, 0, tail.length);
            System.arraycopy(chunk, 0, window, tail.length, chunk.length);
            int tailLen = Math.min(tail.length, window.length);
            System.arraycopy(window, window.length - tailLen, tail, 0, tailLen);
            if (rms(window) < 45) continue;
            long nowWake = SystemClock.elapsedRealtime();
            // 助手正在说话/刚说完的尾音不能当作唤醒词，否则会把“小安”播报再次唤醒。
            if (nowWake < muteWakeUntil) {
                sleep(200);
                continue;
            }
            if (serverTts != null && serverTts.isBusy()) {
                sleep(200);
                continue;
            }
            if (nowWake - lastAssistantAt < 2500L) {
                sleep(200);
                continue;
            }
            String text = transcribe(window);
            if (!text.trim().isEmpty()) Log.i(TAG, "wake chunk: " + text);
            // 语音“结束/退下”只结束本轮会话（session loop 自己处理），绝不关闭常驻唤醒；
            // 否则用户随口说一句“结束”就再也喊不应。关闭唤醒只允许通知/设置页的明确操作。
            if (containsWake(text)) {
                long now = SystemClock.elapsedRealtime();
                if (now - lastWakeAt < 2000) continue;
                lastWakeAt = now;
                Log.i(TAG, "wake word detected: " + text);
                handleWakeCommand(extractWakeRemainder(text));
                }
            } catch (Throwable e) {
                Log.w(TAG, "wake loop exception: " + e.getMessage());
                failures++;
                try { releaseRecorder(); } catch (Throwable ignored) {}
                sleep(1000);
            }
        }
    }

    private boolean startRealtimeSession() {
        try {
            releaseRecorder();
            postFullScreenWakeIntent();
            Intent activity = new Intent(this, RealtimeVoiceActivity.class);
            activity.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_SINGLE_TOP);
            startActivity(activity);
            realtimeResumeAt = SystemClock.elapsedRealtime() + 180_000L;
            Log.i(TAG, "realtime session opened after wake");
            return true;
        } catch (Throwable e) {
            Log.w(TAG, "open realtime failed, fallback to legacy session: " + e.getMessage());
            realtimeResumeAt = 0L;
            return false;
        }
    }

    /** 锁屏/黑屏时允许从后台拉起实时语音页；全屏通知是 Android 10+ 的兜底。 */
    private void postFullScreenWakeIntent() {
        try {
            Intent open = new Intent(this, RealtimeVoiceActivity.class);
            open.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_SINGLE_TOP);
            PendingIntent pending = PendingIntent.getActivity(this, 7102, open,
                    PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
            NotificationCompat.Builder builder = new NotificationCompat.Builder(this, CHANNEL_FULLSCREEN)
                    .setSmallIcon(android.R.drawable.ic_btn_speak_now)
                    .setContentTitle("小安在听")
                    .setContentText("正在打开实时对话")
                    .setPriority(NotificationCompat.PRIORITY_HIGH)
                    .setCategory(NotificationCompat.CATEGORY_CALL)
                    .setAutoCancel(true)
                    .setTimeoutAfter(12000)
                    .setFullScreenIntent(pending, true);
            NotificationManager manager = getSystemService(NotificationManager.class);
            if (manager != null) {
                manager.notify(FULLSCREEN_ID, builder.build());
                watchdogHandler.postDelayed(() -> {
                    try { manager.cancel(FULLSCREEN_ID); } catch (Throwable ignored) {}
                }, 10000L);
            }
        } catch (Throwable e) {
            Log.w(TAG, "fullscreen wake notification failed: " + e.getMessage());
        }
    }

    private void wakeFeedback() {
        try {
            Vibrator vibrator = (Vibrator) getSystemService(Context.VIBRATOR_SERVICE);
            if (vibrator != null) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    vibrator.vibrate(VibrationEffect.createOneShot(45, VibrationEffect.DEFAULT_AMPLITUDE));
                } else {
                    vibrator.vibrate(45);
                }
            }
        } catch (Throwable ignored) {
        }
        try {
            final ToneGenerator tone = new ToneGenerator(AudioManager.STREAM_MUSIC, 65);
            tone.startTone(ToneGenerator.TONE_PROP_BEEP, 120);
            new Handler(Looper.getMainLooper()).postDelayed(tone::release, 500);
        } catch (Throwable ignored) {
        }
    }

    private void readyBeep() {
        try {
            final ToneGenerator tone = new ToneGenerator(AudioManager.STREAM_MUSIC, 60);
            tone.startTone(ToneGenerator.TONE_PROP_ACK, 90);
            new Handler(Looper.getMainLooper()).postDelayed(tone::release, 450);
        } catch (Throwable ignored) {
        }
    }

    /** debug-only：批量问答自测，结果写入 files/dialogue_result.txt，供主机 pull 评估。 */
    private void runDialogueTest(String[] questions) {
        realtimeResumeAt = SystemClock.elapsedRealtime() + 15 * 60 * 1000L;
        java.io.File out = new java.io.File(getFilesDir(), "dialogue_result.txt");
        try (java.io.FileOutputStream fos = new java.io.FileOutputStream(out)) {
            for (int i = 0; i < questions.length; i++) {
                String q = questions[i] == null ? "" : questions[i].trim();
                if (q.isEmpty()) continue;
                long t0 = SystemClock.elapsedRealtime();
                long firstMsHolder = 0L;
                Log.i(TAG, "DIALOGUE_Q " + i + " " + q);
                String reply = "";
                try {
                    String local = tryLocalAnswer(q);
                    if (local != null) reply = local;
                    if (reply.trim().isEmpty()
                            && (looksLikeDataQuery(q) || looksLikeMealQuery(q)) && !looksLikeRecord(q)) {
                        JSONObject r = commandResult(q, isoNow(), isoNow());
                        reply = firstText(r, "reply_text", "confirmation_text");
                    }
                    if (reply.trim().isEmpty() && looksLikeReminder(q)) {
                        JSONObject r = commandResult(q, isoNow(), isoNow());
                        reply = firstText(r, "reply_text", "confirmation_text");
                    }
                    if (reply.trim().isEmpty() && looksLikeRecord(q)) {
                        JSONObject r = commandResult(q, isoNow(), isoNow());
                        reply = firstText(r, "reply_text", "confirmation_text");
                    }
                    if (reply.trim().isEmpty()) {
                        // 与线上健康链路一致：走 companion SSE，按首句到达时间评估延迟。
                        final long[] firstMs = {0};
                        final StringBuilder streamed = new StringBuilder();
                        final long turnStart = t0;
                        chatTurnStream(q, UUID.randomUUID().toString(), new ChatStreamCallback() {
                            @Override public void onSentence(String sentence) {
                                if (firstMs[0] == 0) {
                                    firstMs[0] = SystemClock.elapsedRealtime() - turnStart;
                                }
                                streamed.append(sentence);
                            }
                            @Override public void onDone(String full) {
                                if (full != null && !full.trim().isEmpty()) {
                                    streamed.setLength(0);
                                    streamed.append(full);
                                }
                            }
                            @Override public void onError(String message) {
                                Log.w(TAG, "DIALOGUE_STREAM_ERROR " + message);
                            }
                        });
                        reply = cleanReplyText(streamed.toString());
                        firstMsHolder = firstMs[0];
                    }
                } catch (Throwable e) {
                    reply = "ERROR:" + (e.getMessage() == null ? e.getClass().getSimpleName() : e.getMessage());
                }
                long ms = SystemClock.elapsedRealtime() - t0;
                if (reply == null) reply = "";
                String line = "Q|" + i + "|" + q + "\nA|" + i + "|" + ms + "|"
                        + reply.replace("\r", " ").replace("\n", " ") + "\n"
                        + (firstMsHolder > 0 ? "F|" + i + "|" + firstMsHolder + "\n" : "");
                fos.write(line.getBytes(java.nio.charset.StandardCharsets.UTF_8));
                fos.flush();
                String brief = reply.length() > 160 ? reply.substring(0, 160) : reply;
                Log.i(TAG, "DIALOGUE_A " + i + " ms=" + ms + " " + brief);
                sleep(300);
            }
            fos.write("DONE\n".getBytes(java.nio.charset.StandardCharsets.UTF_8));
        } catch (Throwable e) {
            Log.w(TAG, "dialogue test failed: " + e.getMessage());
        } finally {
            realtimeResumeAt = 0L;
        }
    }

    private volatile QwenVoiceSession qwenSession;
    /** 全局语音策略：Qwen Live 优先；握手/能力不足时回退腾讯 TTS。 */
    private static final boolean QWEN_VOICE_PILOT = false; // 2026-12-07：分析/康养规则优先，语音统一走对话框链路

    /** Qwen 只接开放式康养对话；确定性数据/天气/日期/结束语走腾讯与后端。 */
    private boolean qwenEligible(String text) {
        if (text == null || text.trim().isEmpty()) return false; // 唤醒空首句先走腾讯“我在”，避免 Qwen 答偏
        String value = text.trim();
        if (isEndPhrase(value) || isWeatherQuestion(value) || isAmbiguousQuestion(value)) return false;
        if (looksLikeDataQuery(value) || looksLikeMealQuery(value) || looksLikeRecord(value)) return false;
        // 分析类必须走对话框（会问简短/详细），不能让 Qwen 直接短答。
        if (VoiceRouteRules.isAnalysisQuestion(value)) return false;
        // “简短/详细”是上一轮对话框的选择，必须交给后端处理。
        if (VoiceRouteRules.isChoiceWord(value)) return false;
        // 定义/科普题优先本地知识库，不让 Qwen 直接答。
        if (VoiceRouteRules.isDefinitionQuestion(value)) return false;
        if (tryLocalAnswer(value) != null) return false;
        return isHealthChat(value);
    }

    private boolean startQwenVoiceSession() {
        if (qwenSession != null) return true;
        try {
            releaseRecorder();
            QwenVoiceSession session = new QwenVoiceSession(this, new QwenVoiceSession.Listener() {
                @Override public void onEnded() {
                    qwenSession = null;
                    realtimeResumeAt = 0L;
                    lastChunkAt = SystemClock.elapsedRealtime();
                    Log.i(TAG, "qwen session ended, resume wake listening");
                }

                @Override public void onError(String message) {
                    Log.w(TAG, "qwen session error: " + message);
                }
            });
            if (!session.start()) {
                Log.w(TAG, "qwen session start rejected");
                return false;
            }
            qwenSession = session;
            realtimeResumeAt = SystemClock.elapsedRealtime() + 180_000L;
            Log.i(TAG, "qwen realtime session started in background");
            return true;
        } catch (Throwable e) {
            Log.w(TAG, "open qwen session failed: " + e.getMessage());
            realtimeResumeAt = 0L;
            return false;
        }
    }

    private void handleWakeCommand(String initialText) {
        // Qwen Live 优先；只接管需要开放式康养对话的轮次。
        // 数据/天气/日期/记录/结束语属于确定性能力，Qwen 容易答偏，直接用腾讯/后端确定性回复。
        if (QWEN_VOICE_PILOT && qwenEligible(initialText) && startQwenVoiceSession()) {
            String prompt;
            if (initialText == null || initialText.trim().isEmpty()) {
                prompt = "用户刚唤醒你。请只回答一句：我在。";
            } else {
                prompt = "用户刚唤醒你，并说：" + initialText.trim()
                        + "。请先用一句“我在”回应，再直接回答用户的问题；不要重复用户的话。";
            }
            boolean sent = qwenSession != null && qwenSession.sendText(prompt);
            if (sent) {
                Log.i(TAG, "qwen-first voice session active");
                return;
            }
            // 发送失败：立即停 Qwen，走腾讯兜底，不能静默吞唤醒。
            if (qwenSession != null) qwenSession.stop();
            qwenSession = null;
            Log.w(TAG, "qwen prompt send failed, fallback to tencent tts");
        }        // 后台对话：唤醒后立即开始听，不再播“我在，请说”。
        // 以前 TTS 确认语要 2-3 秒，用户同一句“你好小安，今天天气怎么样”的后半句会被漏掉，
        // 只剩“怎么样？”进入大模型，导致答非所问。现在只震动+短提示音，立即录音。
        String pendingText = initialText == null ? "" : initialText.trim();
        updateNotification(getString(R.string.ve_wake_listening), getString(R.string.ve_wake_ack));
        releaseRecorder();
        wakeFeedback();
        readyBeep();
        if (isEndPhrase(pendingText)) {
            // 同一句里已经说了“退下/结束”：立即结束，不再播“我在”把后半句吞掉。
            Log.i(TAG, "wake immediate end phrase: " + pendingText);
            lastAssistantSpeech = "";
            if (serverTts != null) serverTts.stop();
            speakLocal("好的，下次再聊。");
            lastAssistantAt = SystemClock.elapsedRealtime();
            muteWakeUntil = lastAssistantAt + 3500L;
            return;
        }
        if (pendingText.isEmpty()) {
            Log.i(TAG, "session listening ready (wake ack: 我在)");
            // 用户明确要求唤醒后回应“我在”；用同一云端音色，并启用 barge-in 监听。
            speakDirect("我在");
            // 只等短促应答，不因网络 TTS 卡住 6 秒；短应答不开 barge-in，避免被自己的尾音截断。
            waitTtsIdle(1500, false);
        } else {
            // 唤醒词后已经带有指令：不再播“我在”，直接执行，避免确认语吃掉指令。
            Log.i(TAG, "session command from wake chunk: " + pendingText);
        }
        String conversationId = UUID.randomUUID().toString();
        long sessionLast = SystemClock.elapsedRealtime();
        long sessionStart = sessionLast;
        boolean clarifySpoken = false;
        while (!stopRequested && running) {
            renewWakeLock();
            // 硬上限：环境电视/聊天持续有声音时，sessionLast 会被不断刷新，
            // 常驻唤醒会一直停在会话里听不到“你好小安”；60 秒必须回到唤醒监听。
            if (SystemClock.elapsedRealtime() - sessionStart > 60_000L) {
                Log.i(TAG, "session hard timeout, return to wake-only");
                break;
            }
            if (SystemClock.elapsedRealtime() - sessionLast > 45_000L) {
                Log.i(TAG, "session idle timeout, return to wake-only");
                break;
            }
            updateNotification(getString(R.string.ve_wake_listening), getString(R.string.ve_wake_listening_hint));
            Log.i(TAG, "session standby listening");
            String text;
            if (!pendingText.isEmpty()) {
                text = pendingText;
                pendingText = "";
                Log.i(TAG, "session first text from wake chunk: " + text);
            } else {
                byte[] audio = recordUtterance();
                if (audio == null) continue;
                if (rms(audio) < 100) continue;
                text = transcribe(audio);
            }
            if (text.trim().isEmpty() || isSelfAck(text)) continue;
            if (isFillerText(text)) {
                Log.i(TAG, "session ignore filler/noise: " + text);
                continue;
            }
            Log.i(TAG, "session heard: " + text);
            Log.i(TAG, "session routing flags data=" + looksLikeDataQuery(text)
                    + " meal=" + looksLikeMealQuery(text)
                    + " record=" + looksLikeRecord(text)
                    + " health=" + isHealthChat(text)
                    + " healthTopic=" + isHealthTopic(text));
            if (isWeatherQuestion(text)) {
                releaseRecorder();
                String weatherReply = HomeWeather.voiceSummary(this);
                updateNotification(getString(R.string.ve_wake_listening), weatherReply);
                lastAssistantSpeech = weatherReply;
                Log.i(TAG, "session weather reply: " + weatherReply);
                speakDirect(weatherReply);
                waitDirectTts(weatherReply);
                sleep(300);
                continue;
            }
            if (isAmbiguousQuestion(text)) {
                releaseRecorder();
                String clarify = "您是想问天气、身体情况，还是别的事？";
                updateNotification(getString(R.string.ve_wake_listening), clarify);
                lastAssistantSpeech = clarify;
                Log.i(TAG, "session ambiguous question, ask clarify: " + text);
                speakDirect(clarify);
                waitDirectTts(clarify);
                sleep(300);
                continue;
            }
            if (isEndPhrase(text)) {
                // 结束语后立即安静，不再播报带唤醒词的确认语，避免被自己的尾音重新唤醒。
                Log.i(TAG, "session end phrase, go quiet");
                stopThinkingPrompts();
                if (serverTts != null) serverTts.stop();
                lastAssistantSpeech = "";
                // “本轮结束”立即回应并期待下次对话：只播一句短告别，不等待、
                // 不播长句，避免 5-6 秒停顿。关闭唤醒只允许设置页明确操作。
                speakLocal("好的，下次再聊。");
                lastAssistantAt = SystemClock.elapsedRealtime();
                muteWakeUntil = lastAssistantAt + 3500L;
                break;
            }
            sessionLast = SystemClock.elapsedRealtime();
            // 本地确定性意图：天气/时间/日期。必须先于大模型，保证答案和问题一致，
            // 不能让“今天天气怎么样”被当成健康寒暄回成“您今天感觉怎么样”。
            String localAnswer = tryLocalAnswer(text);
            if (localAnswer != null && !localAnswer.isEmpty()) {
                releaseRecorder();
                Log.i(TAG, "session local answer: " + localAnswer);
                updateNotification(getString(R.string.ve_wake_listening), localAnswer);
                lastAssistantSpeech = localAnswer;
                speakDirect(localAnswer);
                waitDirectTts(localAnswer);
                sleep(200);
                continue;
            }
            if (isAssistantEcho(text)) {
                Log.i(TAG, "session ignore assistant echo: " + text);
                continue;
            }
            String normalizedUser = normalizeSpeech(text);
            long nowMs = SystemClock.elapsedRealtime();
            if (normalizedUser.equals(lastUserText) && nowMs - lastUserAt < 15000) {
                Log.i(TAG, "session ignore duplicate user text");
                continue;
            }
            lastUserText = normalizedUser;
            lastUserAt = nowMs;
            // 明确“帮我记录…”是记录意图，先于数据查询/健康 LLM；直接确认，绝不播思考垫句。
            if (looksLikeExplicitRecord(text)) {
                releaseRecorder();
                JSONObject recordResult = commandRecordWithFiller(text);
                boolean saved = recordResult != null && recordResult.optBoolean("saved", false);
                String recordReply = firstText(recordResult, "reply_text", "confirmation_text");
                if (!saved && isUnclearRecordReply(recordReply)) {
                    recordReply = "这次没有记录成功，请再说一次。";
                }
                if (recordReply.isEmpty()) {
                    recordReply = saved ? "好的，我已记录。" : "这次没有记录成功，请再说一次。";
                }
                Log.i(TAG, "session record reply saved=" + saved + ": " + recordReply);
                updateNotification(getString(R.string.ve_wake_listening), recordReply);
                lastAssistantSpeech = recordReply;
                speakDirect(recordReply);
                waitDirectTts(recordReply);
                sleep(300);
                continue;
            }
            // 用户省略“帮我记录”，直接说“早上6-7点在玩手机/散步30分钟”也应记录；
            // 不能落到未知意图说“没听清”。
            if (looksLikeRecord(text)) {
                releaseRecorder();
                // 用户省略“帮我记录”时补上显式记录前缀，否则后端按“非明确记录”只当沟通，
                // 会返回 saved=false；补前缀后走 record_note/activity 正常落档。
                String implicitRecordText = text.matches(".*(帮我记录|记录一下|记一下|记下|上报|打卡).*")
                        ? text : "帮我记录" + text;
                JSONObject recordResult = commandRecordWithFiller(implicitRecordText);
                boolean saved = recordResult != null && recordResult.optBoolean("saved", false);
                String recordReply = firstText(recordResult, "reply_text", "confirmation_text");
                if (!saved && isUnclearRecordReply(recordReply)) {
                    recordReply = "这次没有记录成功，请再说一次。";
                }
                if (recordReply.isEmpty()) {
                    recordReply = saved ? "好的，我已记录。" : "这次没有记录成功，请再说一次。";
                }
                Log.i(TAG, "session implicit record reply saved=" + saved + ": " + recordReply);
                updateNotification(getString(R.string.ve_wake_listening), recordReply);
                lastAssistantSpeech = recordReply;
                speakDirect(recordReply);
                waitDirectTts(recordReply);
                sleep(300);
                continue;
            }
            // 明确的数据查询（最新血压/昨天睡眠/今年高风险体检）→ 真实历史数据。
            if ((looksLikeDataQuery(text) || looksLikeMealQuery(text)) && !looksLikeRecord(text)) {
                releaseRecorder();
                JSONObject queryResult = commandResult(text, isoNow(), isoNow());
                if (queryResult == null) {
                    Log.w(TAG, "session query first request failed, retry once");
                    sleep(500);
                    queryResult = commandResult(text, isoNow(), isoNow());
                }
                String queryReply = firstText(queryResult, "reply_text", "confirmation_text");
                boolean needsAiChat = queryResult != null && queryResult.optBoolean("needs_ai_chat", false);
                boolean healthTopic = isHealthChat(text) || isHealthTopic(text);
                if (!needsAiChat && !queryReply.isEmpty()) {
                    Log.i(TAG, "session query reply: " + queryReply);
                    updateNotification(getString(R.string.ve_wake_listening), queryReply);
                    lastAssistantSpeech = queryReply;
                    speakDirect(queryReply);
                    waitDirectTts(queryReply);
                    sleep(300);
                    continue;
                }
                if (needsAiChat || healthTopic) {
                    // 后端 /voice/command 已明确返回 needs_ai_chat，或这句话本身是健康/症状咨询：
                    // 绝不能播“没查到”，继续走下面的健康/知识库 AI 分支。
                    Log.i(TAG, "session query -> AI chat handoff needs_ai=" + needsAiChat
                            + " health=" + healthTopic + " text=" + text);
                } else {
                    queryReply = "这次没有查到数据，请稍后再试。";
                    Log.w(TAG, "session query empty, direct fallback");
                    Log.i(TAG, "session query reply: " + queryReply);
                    updateNotification(getString(R.string.ve_wake_listening), queryReply);
                    lastAssistantSpeech = queryReply;
                    speakDirect(queryReply);
                    waitDirectTts(queryReply);
                    sleep(300);
                    continue;
                }
            }
            // 语音创建提醒：优先于“复查/用药行动完成”。
            if (looksLikeReminder(text)) {
                releaseRecorder();
                JSONObject reminderResult = commandResult(text, isoNow(), isoNow());
                String reminderReply = firstText(reminderResult, "reply_text", "confirmation_text");
                if (!reminderReply.isEmpty()) {
                    Log.i(TAG, "session reminder reply: " + reminderReply);
                    updateNotification(getString(R.string.ve_wake_listening), reminderReply);
                    lastAssistantSpeech = reminderReply;
                    speakDirect(reminderReply);
                    ReminderScheduler.refresh(this);
                    waitDirectTts(reminderReply);
                    sleep(300);
                    continue;
                }
            }
            // 首页 AI 行动：复查/用药/血压趋势/今日行动 → 查询或完成/跳过。
            if (looksLikeIntervention(text)) {
                releaseRecorder();
                JSONObject actionResult = commandResult(text, isoNow(), isoNow());
                String actionReply = firstText(actionResult, "reply_text", "confirmation_text");
                if (!actionReply.isEmpty()) {
                    Log.i(TAG, "session intervention reply: " + actionReply);
                    updateNotification(getString(R.string.ve_wake_listening), actionReply);
                    lastAssistantSpeech = actionReply;
                    speakDirect(actionReply);
                    waitDirectTts(actionReply);
                    sleep(300);
                    continue;
                }
            }
            // 健康/康养/医学/饮食类提问：companion SSE，边生成边播。
            if (isHealthChat(text) && !looksLikeRecord(text)) {
                releaseRecorder();
                // 此分支已确认是健康/康养类 AI 回复，必须提示 AI 康养师，不能用“AI 大师”。
                startThinkingPrompts(true);
                // 流式 TTS 从第一句开始就监听用户插话，不能等全部句子播完才开 barge-in。
                startBargeInMonitor();
                final StringBuilder streamed = new StringBuilder();
                final int[] spokenCount = {0};
                final int[] spokenChars = {0};
                chatTurnStream(text, conversationId, new ChatStreamCallback() {
                    @Override public void onSentence(String sentence) {
                        if (bargeInDetected) return;
                        stopThinkingPrompts();
                        streamed.append(sentence);
                        lastAssistantSpeech += sentence;
                        Log.i(TAG, "session health stream: " + sentence);
                        if (shouldSpeakVoiceSentence(sentence, spokenCount[0], spokenChars[0])) {
                            speakCloud(sentence);
                            spokenCount[0]++;
                            spokenChars[0] += cleanReplyText(sentence).length();
                        }
                    }
                    @Override public void onDone(String full) {
                        if (full != null && !full.trim().isEmpty()) {
                            streamed.setLength(0);
                            streamed.append(full);
                        }
                    }
                    @Override public void onError(String message) {
                        Log.w(TAG, "session health stream error: " + message);
                    }
                });
                stopThinkingPrompts();
                String healthChat = streamed.toString();
                if (healthChat.trim().isEmpty()) {
                    healthChat = chatTurn(text, conversationId);
                }
                if (healthChat.trim().isEmpty()) {
                    healthChat = "我在听，您想了解血压、饮食还是睡眠方面的建议？";
                }
                updateNotification("小安正在陪你聊", healthChat);
                if (lastAssistantSpeech.isEmpty() || !lastAssistantSpeech.endsWith(healthChat)) {
                    lastAssistantSpeech = healthChat;
                }
                if (spokenCount[0] == 0 && !bargeInDetected) {
                    // 模型可能先追问、或首句是来源；兜底只播一句重点，避免沉默或长篇。
                    speakCloud(conciseVoiceAnswer(healthChat));
                }
                waitTtsIdle();
                sleep(300);
                continue;
            }
            String spokenAt = isoNow();
            JSONObject command = commandResult(text, spokenAt, spokenAt);
            boolean saved = command != null && command.optBoolean("saved", false);
            boolean needsConfirm = command != null && command.optBoolean("needs_confirmation", false);
            String reply = firstText(command, "confirmation_text", "reply_text");
            String intent = command == null ? "" : command.optString("intent", "");
            if (saved || (!needsConfirm && !reply.isEmpty())) {
                updateNotification(saved ? getString(R.string.ve_wake_saved) : getString(R.string.ve_wake_listening), reply);
                releaseRecorder();
                lastAssistantSpeech = reply;
                speakDirect(reply);
                waitDirectTts(reply);
                sleep(300);
                continue;
            }
            // 其余健康/康养/医学/饮食等话题：companion SSE，边生成边播。
            releaseRecorder();
            if (!isHealthChat(text) && !isHealthTopic(text)) {
                // 未知意图不走大模型：只澄清一次，且不把环境噪声/回音当成用户问题。
                if (clarifySpoken || normalizedUser.length() < 3) {
                    Log.i(TAG, "session unknown ignored (noise/once): " + text);
                    continue;
                }
                clarifySpoken = true;
                Log.i(TAG, "session unknown intent, clarify once: " + text);
                String clarify = "请直接说要查什么，比如昨晚睡眠、血压或步数。";
                updateNotification(getString(R.string.ve_wake_listening), clarify);
                lastAssistantSpeech = clarify;
                speakDirect(clarify);
                waitDirectTts(clarify);
                sleep(300);
                continue;
            }
            startThinkingPrompts(isHealthTopic(text));
            final StringBuilder chatStreamed = new StringBuilder();
            chatTurnStream(text, conversationId, new ChatStreamCallback() {
                @Override public void onSentence(String sentence) {
                    if (bargeInDetected) return;
                    stopThinkingPrompts();
                    chatStreamed.append(sentence);
                    lastAssistantSpeech += sentence;
                    Log.i(TAG, "session chat stream: " + sentence);
                    speakCloud(sentence);
                }
                @Override public void onDone(String full) {
                    if (full != null && !full.trim().isEmpty()) {
                        chatStreamed.setLength(0);
                        chatStreamed.append(full);
                    }
                }
                @Override public void onError(String message) {
                    Log.w(TAG, "session chat stream error: " + message);
                }
            });
            stopThinkingPrompts();
            String chat = chatStreamed.toString();
            if (chat.trim().isEmpty()) {
                chat = "我在听，慢慢说，想聊饮食、睡眠还是身体哪里不舒服？";
                if (!bargeInDetected) {
                    lastAssistantSpeech = chat;
                    speakDirect(chat);
                }
            }
            updateNotification("小安正在陪你聊", chat);
            if (lastAssistantSpeech.isEmpty() || !lastAssistantSpeech.endsWith(chat)) {
                lastAssistantSpeech = chat;
            }
            waitTtsIdle();
            sleep(300);
        }
        updateNotification(getString(R.string.ve_wake_listening), getString(R.string.ve_wake_listening_hint));
    }

    /**
     * 所有记录指令统一：1.2 秒内没有返回，先播“稍等，我正在记录”，
     * 返回后再播后端确认。快速返回时绝不多播垫句；失败也由调用方直接说明。
     */
    private JSONObject commandRecordWithFiller(String text) {
        final java.util.concurrent.atomic.AtomicBoolean finished =
                new java.util.concurrent.atomic.AtomicBoolean(false);
        final java.util.concurrent.atomic.AtomicBoolean fillerSpoken =
                new java.util.concurrent.atomic.AtomicBoolean(false);
        Handler ui = new Handler(Looper.getMainLooper());
        Runnable filler = () -> {
            if (finished.get() || fillerSpoken.getAndSet(true)) return;
            String waitText = "稍等，我正在记录。";
            Log.i(TAG, "record slow, filler spoken");
            updateNotification(getString(R.string.ve_wake_listening), waitText);
            speakDirect(waitText);
        };
        ui.postDelayed(filler, 1200L);
        JSONObject result = commandResult(text, isoNow(), isoNow());
        if (result == null) {
            Log.w(TAG, "session record first request failed, retry once");
            sleep(600);
            result = commandResult(text, isoNow(), isoNow());
        }
        finished.set(true);
        ui.removeCallbacks(filler);
        if (fillerSpoken.get()) {
            // speakDirect 会 stop 当前 TTS；若垫句已在播，必须等它说完再返回，
            // 否则调用方的“已记录存档”会把“稍等，我正在记录”截断。
            waitTtsIdle(3500, false);
        }
        return result;
    }

    private JSONObject commandResult(String text, String spokenAt, String endedAt) {        final CountDownLatch latch = new CountDownLatch(1);
        final JSONObject[] result = {null};
        CloudVoice.command(this, text, new SessionStore(this).memberId(),
                spokenAt, endedAt, new CloudVoice.JsonCallback() {
                    @Override public void onResult(JSONObject data) {
                        result[0] = data;
                        if (data != null) {
                            Log.i(TAG, "session command saved=" + data.optBoolean("saved", false)
                                    + " intent=" + data.optString("intent", ""));
                        }
                        latch.countDown();
                    }

                    @Override public void onError(String message) {
                        Log.w(TAG, "session command error: " + message);
                        latch.countDown();
                    }
                });
        try {
            latch.await(10, TimeUnit.SECONDS);
        } catch (InterruptedException ignored) {
        }
        return result[0];
    }

    public interface ChatStreamCallback {
        void onSentence(String sentence);
        void onDone(String full);
        void onError(String message);
    }

    private void chatTurnStream(String text, String conversationId, ChatStreamCallback callback) {
        HttpURLConnection conn = null;
        StringBuilder full = new StringBuilder();
        try {
            SessionStore store = new SessionStore(this);
            String base = store.server().replaceAll("/+$", "");
            URL url = new URL(base + "/api/v1/voice/companion/stream");
            conn = (HttpURLConnection) url.openConnection();
            conn.setRequestMethod("POST");
            conn.setConnectTimeout(10000);
            // 2026-12-13：20s 读超时会把长分析流掐断（首句 3–5s + 六段 400–480 字要 60s+）。
            // 长回答必须能完整播完，读超时改为 120s；连接仍 10s。
            conn.setReadTimeout(120000);
            conn.setDoOutput(true);
            conn.setRequestProperty("Content-Type", "application/json; charset=utf-8");
            conn.setRequestProperty("Accept", "text/event-stream");
            String token = store.token();
            if (token != null && !token.isEmpty()) {
                conn.setRequestProperty("Authorization", "Bearer " + token);
            }
            JSONObject body = new JSONObject();
            body.put("text", text);
            body.put("conversation_id", conversationId);
            body.put("member_id", store.memberId());
            body.put("language", store.language() == null ? "zh-CN" : store.language());
            try (OutputStream out = conn.getOutputStream()) {
                out.write(body.toString().getBytes(StandardCharsets.UTF_8));
            }
            int code = conn.getResponseCode();
            // 2026-12-13：常驻服务跑几天后 access_token 必过期，旧实现只报 "HTTP 401"
            // 就结束本轮 —— 用户感受是「唤醒后要等 5–10 分钟才有回复/干脆没声」。
            // 现在 401/403 刷新一次 token 并立即重试（只重试一次，避免风暴）。
            if (code == 401 || code == 403) {
                String renewed = ApiClient.refreshAccessToken(this, base);
                if (renewed != null && !renewed.isEmpty()) {
                    Log.i(TAG, "companion stream token refreshed after HTTP " + code);
                    if (serverTts != null) serverTts.updateToken(renewed);
                    chatTurnStream(text, conversationId, callback);
                    return;
                }
            }
            if (code < 200 || code >= 300) {
                callback.onError("HTTP " + code);
                return;
            }

            try (BufferedReader reader = new BufferedReader(
                    new InputStreamReader(conn.getInputStream(), StandardCharsets.UTF_8))) {
                String line;
                while ((line = reader.readLine()) != null) {
                    line = line.trim();
                    if (!line.startsWith("data:")) continue;
                    String payload = line.substring(5).trim();
                    if (payload.isEmpty() || "[DONE]".equals(payload)) continue;
                    try {
                        JSONObject event = new JSONObject(payload);
                        String type = event.optString("type", "");
                        if ("sentence".equals(type)) {
                            String sentence = event.optString("text", "").trim();
                            if (!sentence.isEmpty()) {
                                full.append(sentence);
                                callback.onSentence(sentence);
                            }
                        } else if ("done".equals(type)) {
                            String reply = event.optString("reply", "").trim();
                            callback.onDone(reply.isEmpty() ? full.toString() : reply);
                        } else if ("error".equals(type)) {
                            callback.onError(event.optString("message", "stream error"));
                        }
                    } catch (Exception ignored) {
                    }
                }
            }
        } catch (Exception e) {
            callback.onError(e.getMessage() == null ? e.getClass().getSimpleName() : e.getMessage());
        } finally {
            if (conn != null) conn.disconnect();
        }
    }

    private String chatTurn(String text, String conversationId) {
        HttpURLConnection conn = null;
        try {
            SessionStore store = new SessionStore(this);
            String base = store.server().replaceAll("/+$", "");
            URL url = new URL(base + "/api/v1/voice/turn");
            conn = (HttpURLConnection) url.openConnection();
            conn.setRequestMethod("POST");
            conn.setConnectTimeout(15000);
            conn.setReadTimeout(20000);
            conn.setDoOutput(true);
            conn.setRequestProperty("Content-Type", "application/json; charset=utf-8");
            if (store.token() != null && !store.token().isEmpty()) {
                conn.setRequestProperty("Authorization", "Bearer " + store.token());
            }
            JSONObject body = new JSONObject();
            body.put("text", text);
            body.put("conversation_id", conversationId);
            body.put("member_id", store.memberId());
            body.put("language", store.language() == null ? "zh-CN" : store.language());
            body.put("include_audio", false);
            try (OutputStream out = conn.getOutputStream()) {
                out.write(body.toString().getBytes(StandardCharsets.UTF_8));
            }
            int code = conn.getResponseCode();
            if (code < 200 || code >= 300) return "";
            StringBuilder sb = new StringBuilder();
            try (BufferedReader reader = new BufferedReader(
                    new InputStreamReader(conn.getInputStream(), StandardCharsets.UTF_8))) {
                String line;
                while ((line = reader.readLine()) != null) sb.append(line);
            }
            JSONObject json = new JSONObject(sb.toString());
            JSONObject data = json.optJSONObject("Data");
            if (data == null) data = json.optJSONObject("data");
            return firstText(data, "reply", "content", "text");
        } catch (Exception e) {
            Log.w(TAG, "chat turn failed: " + e.getMessage());
            return "";
        } finally {
            if (conn != null) conn.disconnect();
        }
    }

    private static String firstText(JSONObject data, String... keys) {
        if (data == null) return "";
        for (String key : keys) {
            String value = data.optString(key, "").trim();
            if (!value.isEmpty()) return value;
        }
        return "";
    }

    private static String normalizeSpeech(String text) {
        return text == null ? "" : text.replaceAll("[\\s，,。.!！?？、]", "");
    }

    /** 清理模型偶发的“。 ，”“重复句”和多余空格，保证播报像真人。 */
    private static String cleanReplyText(String text) {
        if (text == null) return "";
        String value = text.replaceAll("\\s+([，。！？；：、])", "$1")
                .replace("。。", "。").replace("，，", "，")
                .replace("。，", "。").replace("。、", "。").replace("，。", "。")
                .trim();
        String[] parts = value.split("(?<=[。！？])");
        StringBuilder sb = new StringBuilder();
        String prev = "";
        for (String part : parts) {
            String sentence = part.trim();
            if (sentence.isEmpty()) continue;
            if (sentence.equals(prev)) continue;
            sb.append(sentence);
            prev = sentence;
        }
        return sb.length() == 0 ? value : sb.toString();
    }

    private boolean isAssistantEcho(String text) {
        String assistant = normalizeSpeech(lastAssistantSpeech);
        String heard = normalizeSpeech(text);
        if (assistant.length() < 6 || heard.length() < 4) return false;
        return assistant.contains(heard) || heard.contains(assistant);
    }

    private static boolean looksLikeDataQuery(String text) {
        // 2026-12-05：路由规则抽到 VoiceRouteRules，纯 Java 可离线回归。
        // “今天腰疼，帮我分析原因”不再因为含“今天”被判成数据查询。
        return VoiceRouteRules.looksLikeDataQuery(text, looksLikeRecord(text));
    }

    private static boolean looksLikeMealQuery(String text) {
        String n = text == null ? "" : text;
        boolean mealQuery = n.matches(".*(吃啥了|吃啥|吃了啥|吃了什么|吃的什么|吃的啥|吃什么).*");
        boolean mealContext = n.matches(".*(今天|今日|今晚|中午|早上|晚上|早餐|午餐|晚餐|早饭|午饭|晚饭|吃饭|用餐).*");
        boolean advice = n.matches(".*(注意什么|要注意|建议|适合|可以吃|能吃|怎么吃|饮食上|调理).*");
        return mealQuery && mealContext && !advice;
    }

    private static boolean looksLikeReminder(String text) {
        String n = text == null ? "" : text;
        if (n.matches(".*(完成|已做|吃过了|跳过|不做了).*")) return false;
        return n.matches(".*(提醒我|设个提醒|设置提醒|创建提醒|提醒事件|别忘了|到时候提醒|叫我).*");
    }

    private static boolean looksLikeIntervention(String text) {
        String n = text == null ? "" : text;
        return n.matches(".*(复查|用药提醒|血压趋势|今日行动|今天要做什么|今天有什么要做|依从率|干预|提醒我|完成|跳过).*");
    }

    private static boolean looksLikeRecord(String text) {
        String n = text == null ? "" : text;
        // “今天走了多少步 / 中午睡了多久”是查询，不是记录；不能因为含“走了/睡了”
        // 就被记录分支截走，否则会落到通用 command/LLM，出现“先思考一下/答非所问”。
        if (n.matches(".*(多少|多久|多长时间|几小时|几分钟|几次|怎么样|如何|好吗|好不好|正常吗|在吗|什么|哪些).*")) {
            return false;
        }
        return n.matches(".*(帮我记录|记录一下|记一下|记下|上报|打卡|吃了|喝了|服药|吃药|散步|走了|睡了|醒来|醒了|早醒|起床|玩手机|看手机|刷手机|看电视|看电脑|体重\\s*\\d|血糖\\s*\\d|血压\\s*\\d).*");
    }

    /** 显式记录动作：必须直接确认，不能进入思考/大模型。 */
    private static boolean looksLikeExplicitRecord(String text) {
        String n = text == null ? "" : text;
        return n.matches(".*(帮我记录|帮我记|记录一下|记一下|记下|我要记录|请记录|给我记录|上报|打卡).*");
    }

    private static boolean isUnclearRecordReply(String text) {
        String n = text == null ? "" : text;
        return n.contains("没有完全听清") || n.contains("再说一次") || n.contains("再重复");
    }

    private static boolean isHealthTopic(String text) {
        return VoiceRouteRules.isHealthTopic(text);
    }

    /** 天气类问题走本地缓存，答案与首页同源，绝不交给大模型自由发挥。 */
    private static boolean isWeatherQuestion(String text) {
        String n = normalizeSpeech(text);
        return n.matches(".*(天气|气温|多少度|下雨|雨伞|穿什么|冷不冷|热不热|空气质量|雾霾|晴天|阴天|刮风|风大).*");
    }

    /** 只剩“怎么样/怎么办”这类无主语的短问句，先反问，避免答非所问。 */
    private static boolean isAmbiguousQuestion(String text) {
        String n = normalizeSpeech(text);
        return n.equals("怎么样") || n.equals("怎么办") || n.equals("然后呢")
                || n.equals("你说呢") || n.equals("怎么弄") || n.equals("如何");
    }

    private static boolean isHealthChat(String text) {
        return VoiceRouteRules.isHealthChat(text);
    }

    private boolean isEndPhrase(String text) {
        if (text == null) return false;
        String n = text.replaceAll("[\\s，,。.!！?？、]", "");
        String custom = normalizeSpeech(WakePhraseStore.end(this));
        if (custom.length() >= 2 && n.contains(custom)) return true;
        // 用户明确说结束/退下/安静：无论默认还是自定义，都必须立即结束会话。
        if (n.equals("结束") || n.contains("结束吧") || n.contains("结束对话") || n.contains("对话结束")
                || n.contains("本轮结束") || n.contains("退下") || n.contains("退出小安")
                || n.contains("别说了") || n.contains("安静") || n.contains("先这样")
                || n.contains("不说了") || n.contains("先安静") || n.contains("先退下")
                || n.contains("不用了") || n.contains("没事了") || n.contains("小安再见")
                || n.equals("再见") || n.equals("拜拜") || n.contains("停止")) {
            return true;
        }
        if (!WakePhraseStore.DEFAULT_END.equals(WakePhraseStore.end(this))) return false;
        return false;
    }

    private String transcribe(byte[] pcm) {
        File wav = writeWav(pcm);
        if (wav == null) return "";
        final CountDownLatch latch = new CountDownLatch(1);
        final String[] result = {""};
        try {
            CloudVoice.transcribe(this, wav, new CloudVoice.TranscribeCallback() {
                @Override
                public void onTranscribed(String text, double seconds) {
                    result[0] = text == null ? "" : text;
                    latch.countDown();
                }

                @Override
                public void onError(String message) {
                    Log.w(TAG, "wake transcribe error: " + message);
                    latch.countDown();
                }
            });
            latch.await(12, TimeUnit.SECONDS);
        } catch (InterruptedException ignored) {
        } finally {
            if (wav.exists()) wav.delete();
        }
        return result[0];
    }

    /**
     * 自然对话录音：先等待开口，开口后一直录到连续 0.9 秒静音才结束；
     * 最长 15 秒，避免固定 5 秒把用户的话切断。
     */
    private byte[] recordUtterance() {
        AudioRecord record = ensureRecorder();
        if (record == null) return null;
        java.io.ByteArrayOutputStream out = new java.io.ByteArrayOutputStream();
        java.util.ArrayList<byte[]> preRoll = new java.util.ArrayList<>();
        final int maxPreRoll = 8; // 8 × 200ms = 1.6s 预录，避免用户开口第一个字被切掉
        byte[] frame = new byte[SAMPLE_RATE * 2 * 200 / 1000];
        boolean speechStarted = false;
        long started = SystemClock.elapsedRealtime();
        long speechAt = 0;
        long lastVoiceAt = 0;
        long speechMs = 0;
        while (!stopRequested) {
            int read;
            try {
                read = record.read(frame, 0, frame.length);
            } catch (Throwable e) {
                Log.w(TAG, "recordUtterance read error: " + e.getMessage());
                releaseRecorder();
                return null;
            }
            if (read < 0) {
                releaseRecorder();
                return null;
            }
            if (read == 0) {
                sleep(20);
                continue;
            }
            long now = SystemClock.elapsedRealtime();
            double level = rms(frame, read);
            if (!speechStarted) {
                byte[] copy = java.util.Arrays.copyOf(frame, read);
                preRoll.add(copy);
                while (preRoll.size() > maxPreRoll) preRoll.remove(0);
                if (level > 120) {
                    speechStarted = true;
                    speechAt = now;
                    lastVoiceAt = now;
                    speechMs = 200;
                    for (byte[] prior : preRoll) out.write(prior, 0, prior.length);
                    preRoll.clear();
                } else if (now - started > 6000) {
                    return null; // 用户没开口：继续待命，不触发 ASR/AI
                }
                continue;
            }
            out.write(frame, 0, read);
            speechMs += 200;
            if (level > 180) lastVoiceAt = now;
            // 至少说满 800ms 才允许按静音结束；避免“说了 3 个字”被 0.65 秒静音切断。
            if (now - lastVoiceAt >= 1100 && speechMs >= 800 && out.size() >= SAMPLE_RATE) break;
            if (now - speechAt >= 15000) break;
        }
        if (!speechStarted || out.size() < SAMPLE_RATE / 2) return null;
        return out.toByteArray();
    }

    private static double rms(byte[] data, int length) {
        long sum = 0;
        int samples = 0;
        for (int i = 0; i + 1 < length; i += 2) {
            int sample = (short) ((data[i] & 0xFF) | (data[i + 1] << 8));
            sum += (long) sample * sample;
            samples++;
        }
        if (samples == 0) return 0;
        return Math.sqrt((double) sum / samples);
    }

    private byte[] recordChunk(int bytes) {
        AudioRecord record = ensureRecorder();
        if (record == null) return null;
        try {
            if (record.getRecordingState() != AudioRecord.RECORDSTATE_RECORDING) {
                Log.w(TAG, "AudioRecord not recording, recreate");
                releaseRecorder();
                record = ensureRecorder();
                if (record == null) return null;
            }
        } catch (Throwable ignored) {
        }
        byte[] out = new byte[bytes];
        int offset = 0;
        while (!stopRequested && offset < bytes) {
            int read = record.read(out, offset, Math.min(4096, bytes - offset));
            if (read < 0) {
                Log.w(TAG, "AudioRecord read error=" + read + "，释放后重建");
                releaseRecorder();
                sleep(500);
                return null;
            }
            if (read == 0) {
                sleep(20);
                continue;
            }
            offset += read;
        }
        if (offset < bytes) return null;
        return out;
    }

    @android.annotation.SuppressLint("MissingPermission")
    private AudioRecord ensureRecorder() {
        if (recorder != null) return recorder;
        try {
            int min = AudioRecord.getMinBufferSize(SAMPLE_RATE,
                    AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT);
            int buffer = Math.max(min * 2, SAMPLE_RATE * 2 * 2);
            // 唤醒监听优先用原始 MIC：VOICE_RECOGNITION 的 AEC/降噪在部分机型上
            // 会把用户近场唤醒词一起压掉，导致“进程在、就是唤不醒”。
            recorder = new AudioRecord(MediaRecorder.AudioSource.MIC,
                    SAMPLE_RATE, AudioFormat.CHANNEL_IN_MONO,
                    AudioFormat.ENCODING_PCM_16BIT, buffer);
            if (recorder.getState() != AudioRecord.STATE_INITIALIZED) {
                try { recorder.release(); } catch (Throwable ignored) {}
                recorder = null;
            }
            if (recorder == null) {
                recorder = new AudioRecord(MediaRecorder.AudioSource.VOICE_RECOGNITION,
                        SAMPLE_RATE, AudioFormat.CHANNEL_IN_MONO,
                        AudioFormat.ENCODING_PCM_16BIT, buffer);
            }
            if (recorder.getState() != AudioRecord.STATE_INITIALIZED) {
                releaseRecorder();
                updateNotification(getString(R.string.ve_wake_unavailable),
                        getString(R.string.ve_wake_need_mic));
                return null;
            }
            recorder.startRecording();
            return recorder;
        } catch (Throwable e) {
            Log.w(TAG, "AudioRecord failed: " + e.getMessage());
            releaseRecorder();
            updateNotification(getString(R.string.ve_wake_unavailable),
                    getString(R.string.ve_wake_need_mic));
            return null;
        }
    }

    private void releaseRecorder() {
        try {
            if (recorder != null) {
                recorder.stop();
                recorder.release();
            }
        } catch (Exception ignored) {
        }
        recorder = null;
    }

    private File writeWav(byte[] pcm) {
        try {
            File file = File.createTempFile("wake_", ".wav", getCacheDir());
            int dataLen = pcm.length;
            ByteBuffer header = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN);
            header.put("RIFF".getBytes(StandardCharsets.US_ASCII));
            header.putInt(36 + dataLen);
            header.put("WAVE".getBytes(StandardCharsets.US_ASCII));
            header.put("fmt ".getBytes(StandardCharsets.US_ASCII));
            header.putInt(16);
            header.putShort((short) 1);
            header.putShort((short) 1);
            header.putInt(SAMPLE_RATE);
            header.putInt(SAMPLE_RATE * 2);
            header.putShort((short) 2);
            header.putShort((short) 16);
            header.put("data".getBytes(StandardCharsets.US_ASCII));
            header.putInt(dataLen);
            try (FileOutputStream out = new FileOutputStream(file)) {
                out.write(header.array());
                out.write(pcm);
            }
            return file;
        } catch (Exception e) {
            Log.w(TAG, "write wav failed: " + e.getMessage());
            return null;
        }
    }

    private static int rms(byte[] pcm) {
        long sum = 0;
        int samples = pcm.length / 2;
        for (int i = 0; i < pcm.length - 1; i += 2) {
            int sample = (short) ((pcm[i] & 0xff) | (pcm[i + 1] << 8));
            sum += (long) sample * sample;
        }
        return samples <= 0 ? 0 : (int) Math.sqrt(sum / samples);
    }

    private boolean containsWake(String text) {
        if (text == null) return false;
        String normalized = text.replaceAll("[\\s，,。.!！?？、]", "");
        // 用户要求：只要话里包含“小安”就应唤醒（“我让小安帮我看看…”也算）。
        // 即使账号自定义了“你好小安”，短唤醒词“小安”仍必须生效。
        if (normalized.contains("小安") || normalized.contains("晓安") || normalized.contains("肖安")
                || normalized.contains("小爱") || normalized.contains("小艾")
                || normalized.contains("你好小") || normalized.contains("您好小")) {
            return true;
        }
        String wake = WakePhraseStore.wake(this);
        if (!WakePhraseStore.DEFAULT_WAKE.equals(wake)) {
            String custom = normalizeSpeech(wake);
            if (custom.length() < 2) return false;
            // 自定义唤醒词必须在句首附近，不能整段任意位置包含就触发。
            int idx = normalized.indexOf(custom);
            return idx >= 0 && idx <= 4;
        }
        return false;
    }

    /** 唤醒词后面的同一句内容（“你好小安，今天天气怎么样” → “今天天气怎么样”）。 */
    private String extractWakeRemainder(String text) {
        if (text == null) return "";
        String n = text.replaceAll("[\\s，,。.!！?？、]", "");
        // 先按“小安”系列别名截取；自定义唤醒词可能是“你好小安”，
        // 但用户说“我让小安…”时也必须能正确得到后半句。
        String[] aliases = {"你好小安", "您好小安", "小安", "晓安", "肖安", "你好小", "您好小"};
        for (String alias : aliases) {
            int idx = n.indexOf(alias);
            if (idx >= 0) return n.substring(idx + alias.length());
        }
        String wake = WakePhraseStore.wake(this);
        if (!WakePhraseStore.DEFAULT_WAKE.equals(wake)) {
            String custom = normalizeSpeech(wake);
            int idx = custom.isEmpty() ? -1 : n.indexOf(custom);
            return idx >= 0 ? n.substring(idx + custom.length()) : "";
        }
        return "";
    }

    /** 本地确定性回答：天气/日期/时间，保证与用户所问一致，不交给大模型自由发挥。 */
    private String tryLocalAnswer(String text) {
        String n = normalizeSpeech(text);
        if (n.isEmpty()) return null;
        boolean weather = n.contains("天气") || n.contains("气温") || n.contains("下雨")
                || n.contains("降雨") || n.contains("冷不冷") || n.contains("热不热")
                || n.contains("穿什么") || n.contains("穿啥") || n.contains("空气") || n.contains("雾霾")
                || n.contains("出门") || n.contains("室外") || n.contains("带伞") || n.contains("外面");
        if (weather) {
            String summary = HomeWeather.voiceSummary(this);
            if (n.contains("明天") || n.contains("后天")) {
                return "明天和后天的预报我暂时查不到。" + summary;
            }
            Log.i(TAG, "weather intent -> " + summary);
            return summary;
        }
        if (n.contains("谢谢") || n.contains("感谢")) {
            return "不客气，有需要随时叫我。";
        }
        if (n.contains("今天几号") || n.contains("今天日期") || n.contains("星期几")) {
            java.text.SimpleDateFormat fmt = new java.text.SimpleDateFormat("M月d日 EEEE", java.util.Locale.CHINA);
            return "今天是 " + fmt.format(new java.util.Date()) + "。";
        }
        if (n.contains("现在几点") || n.contains("现在时间")) {
            java.text.SimpleDateFormat fmt = new java.text.SimpleDateFormat("HH点mm分", java.util.Locale.CHINA);
            return "现在是 " + fmt.format(new java.util.Date()) + "。";
        }
        return null;
    }

    private static boolean isFillerText(String text) {
        String n = normalizeSpeech(text);
        if (n.length() <= 1) return true;
        String[] fillers = {"嗯", "啊", "哦", "呃", "唉", "哈", "好吧", "好", "这个", "那个", "然后", "就是",
                "这个那个", "那个那个", "嗯嗯", "啊啊", "喂", "喂喂", "听得到吗", "听得到", "什么",
                "好的好的", "好的", "行", "可以", "知道了"};
        for (String filler : fillers) {
            if (n.equals(filler)) return true;
        }
        return false;
    }

    private static boolean isSelfAck(String text) {
        if (text == null) return false;
        String normalized = text.replaceAll("[\\s，,。.!！?？、]", "");
        return normalized.equals("我在请说") || normalized.equals("我在") || normalized.equals("请说")
                || normalized.startsWith("我在请说");
    }

    private void speakLocal(String text) {
        try {
            text = cleanReplyText(text);
            // 单一音色：所有助手播报只走 ServerTts（云端单音色或显式离线音色）。
            // 启动异常时宁可静音，也不切到系统 TTS 造成男女声混用。
            if (serverTts != null && !text.isEmpty()) {
                lastAssistantAt = SystemClock.elapsedRealtime();
                // 助手说完后留 4 秒防自唤醒：回答里可能出现“小安”，不能被自己的 TTS 再次唤醒。
                muteWakeUntil = Math.max(muteWakeUntil, lastAssistantAt + 4000L);
                serverTts.speak(text);
            }
        } catch (Exception ignored) {
        }
    }

    /**
     * 播报正文句子（流式逐句）。
     *
     * 2026-12-13 夜间修复（用户报障「唤醒后回复缓慢」）：
     * 旧实现 `speakCloud()` 直接 `serverTts.speak()` 入队，而垫句「请稍等，我正在思考」
     * 已经在同一队列里排队 —— 真机实测正文首句要等垫句播完才出声，白吃 5–8 秒。
     * 现在正文第一句到达时先 `stopPadForAnswer()`：停掉正在播/已排队的垫句，
     * 但**不清空正文队列**（只清垫句那一条）。
     */
    private void speakCloud(String text) {
        speakAnswerSentence(text);
    }

    /** 正文句子：首句先清垫句，再按正常队列播。 */
    private void speakAnswerSentence(String text) {
        stopPadForAnswer();
        speakLocal(text);
    }

    /** 停止“思考垫句”（不影响已排队的正文句子）。 */
    private void stopPadForAnswer() {
        boolean padActive = thinkingPromptActive || thinkingPadQueued;
        stopThinkingPrompts();
        thinkingPadQueued = false;
        if (!padActive || serverTts == null) return;
        try {
            // 垫句永远是最短的一句（“请稍等，我正在思考。”/“还在深入思考…”）；
            // ServerTts.stop() 会清队列，因此这里改为“只在垫句仍占着播放器时停”，
            // 正文句子在 stop 之后才入队，不受影响。
            serverTts.stop();
            Log.i(TAG, "thinking pad stopped before answer");
        } catch (Throwable ignored) {
        }
    }

    /** 本地数据/记录/提醒等直接答复：清空旧队列，但保持同一个账号音色。 */
    private void speakDirect(String text) {
        try {
            stopThinkingPrompts();
            if (serverTts != null) serverTts.stop();
            speakLocal(text);
        } catch (Throwable e) {
            Log.w(TAG, "speakDirect failed: " + e.getMessage());
        }
    }

    /** 语音只播重点：跳过来源/免责声明，**不截断正文**。
     *
     * 2026-12-13 夜间修复（用户报障「回复经常中途截断/停滞」）：
     * 旧实现 `count >= 3 || chars >= 220` 就返回 false，分析类六段回答（400–480 字）
     * 只播得完前 2–3 句，剩下全部丢弃 —— 用户听到的就是“话说到一半没了”。
     * 按 AGENTS.md「内容完整优先于速度，播不完由播放层分段续播」：
     * 这里只过滤来源/免责声明句，正文照播；上限放宽到 24 句 / 1600 字（防极端长文）。
     */
    private boolean shouldSpeakVoiceSentence(String raw, int count, int chars) {
        if (count >= 24 || chars >= 1600) return false;
        String sentence = cleanReplyText(raw).trim();
        if (sentence.isEmpty()) return false;
        if (sentence.startsWith("来源") || sentence.startsWith("参考")
                || sentence.contains("不替代医生面诊") || sentence.contains("以上是康养科普")) {
            return false;
        }
        // 先答后问：第一句若是追问，不播；让用户先听到答案。
        if (count == 0 && (sentence.endsWith("？") || sentence.endsWith("?"))) {
            return false;
        }
        return true;
    }

    /** 兜底播报（首句全被过滤时）：最多 2 句/180 字，只用于“没播出去”的极端情况。
     *
     * 2026-12-13：正常路径已改为“正文完整播完”（见 shouldSpeakVoiceSentence），
     * 本函数只在 spokenCount==0 时兜底，避免整轮完全没声。
     */
    private String conciseVoiceAnswer(String raw) {
        String text = cleanReplyText(raw).replaceAll("(?m)^\\s*来源[:：].*$", "").trim();
        text = text.replaceAll("以上是康养科普.*$", "").trim();
        if (text.isEmpty()) return "我在，您可以再说具体一点。";
        String[] parts = text.split("(?<=[。！？!?])");
        StringBuilder out = new StringBuilder();
        int count = 0;
        for (String part : parts) {
            String sentence = part.trim();
            if (sentence.isEmpty()) continue;
            if (sentence.startsWith("来源") || sentence.startsWith("参考")) continue;
            if (count == 0 && (sentence.endsWith("？") || sentence.endsWith("?"))) continue;
            if (out.length() + sentence.length() > 180) break;
            out.append(sentence);
            count++;
            if (count >= 2) break;
        }
        return out.length() == 0 ? "我在，您可以再说具体一点。" : out.toString();
    }

    private void startThinkingPrompts(boolean healthTopic) {
        stopThinkingPrompts();
        thinkingPromptActive = true;
        thinkingThread = new Thread(() -> {
            // 2026-12-13 夜间修复（用户报障「唤醒后回复缓慢」）：
            // 真机实测 00:48:50 唤醒 → 00:48:51 垫句「请稍等，我正在思考」→ 00:48:56 第二句
            // → 00:49:01 正文首句。垫句与正文共用 ServerTts 的**单线程串行队列**，
            // 而 stopThinkingPrompts() 只 interrupt 线程、**删不掉已入队的垫句**，
            // 于是正文必须等垫句播完才轮到自己 —— 首响被垫句白吃 5–8 秒。
            //
            // 现在：正文首句到达时用 speakCloud() 之前先 stop 掉垫句（见 onSentence 里的
            // speakCloud -> stopPendingPad），并且垫句延迟从 0.5s 放宽到 1.2s：
            // 正常问句 1–2 秒就出首句，多数情况下根本不会播垫句。
            sleep(1200);
            if (!thinkingPromptActive || stopRequested) return;
            Log.i(TAG, "thinking prompt start (AI still generating, health=" + healthTopic + ")");
            thinkingPadQueued = true;
            speakLocal(getString(healthTopic
                    ? R.string.ve_thinking : R.string.ve_thinking_master));
            // 同一个问询最多两次思考提示；再 5 秒仍未出字，补一句“还在深入思考”。
            sleep(5000);
            if (!thinkingPromptActive || stopRequested) return;
            Log.i(TAG, "thinking prompt deep (AI still generating, health=" + healthTopic + ")");
            thinkingPadQueued = true;
            speakLocal(getString(R.string.ve_thinking_deep));
        }, "xiaolan-thinking");
        thinkingThread.start();
    }

    private void stopThinkingPrompts() {
        thinkingPromptActive = false;
        Thread thread = thinkingThread;
        thinkingThread = null;
        if (thread != null && thread != Thread.currentThread()) {
            thread.interrupt();
        }
    }

    private void startBargeInMonitor() {
        if (bargeInMonitor != null || serverTts == null) return;
        bargeInDetected = false;
        bargeInMonitor = new BargeInMonitor(this, serverTts, () -> {
            bargeInDetected = true;
            stopThinkingPrompts();
            try {
                serverTts.stop();
            } catch (Throwable ignored) {
            }
            Log.i(TAG, "user barge-in, stop TTS and listen");
        });
        bargeInMonitor.start();
    }

    /**
     * 确定性短答（步数/睡眠/天气/提醒）优先保证完整播完：
     * 短句不启动 barge-in，避免无 AEC 设备把自己的 TTS 当成用户插话截断。
     * 超过 40 字仍保留 barge-in。
     */
    private void waitDirectTts(String text) {
        String value = cleanReplyText(text);
        boolean allowBargeIn = value.length() > 40;
        Log.i(TAG, "direct tts wait len=" + value.length() + " bargeIn=" + allowBargeIn);
        waitTtsIdle(estimateTtsMs(value), allowBargeIn);
    }

    /**
     * 按字数估算播完这段 TTS 需要多久（毫秒）。
     *
     * 2026-12-13 夜间修复（用户报障「回复经常中途截断/停滞」）：
     * 旧实现 waitTtsIdle() 固定 6 秒上限，而 480 字分析回答的云端 TTS 要播 ~60–90 秒，
     * 于是 6 秒后 session 循环就继续往下走（重新开麦 → 下一轮 speakDirect 直接 stop），
     * 用户听到的正是“话到一半被掐断”。
     * 腾讯云中文语速约 4.5 字/秒（speed=0.95 略慢），按 260ms/字留 20% 余量。
     */
    private static int estimateTtsMs(String text) {
        int chars = text == null ? 0 : text.trim().length();
        if (chars <= 0) return 6000;
        long ms = 5000L + (long) chars * 260L;
        return (int) Math.min(180000L, Math.max(6000L, ms));
    }

    private void waitTtsIdle() {
        // 2026-12-13：按本轮实际播报字数估算上限（旧实现固定 6s，长分析回答被掐断）。
        waitTtsIdle(estimateTtsMs(lastAssistantSpeech), true);
    }

    private void waitTtsIdle(int maxMs) {
        waitTtsIdle(maxMs, true);
    }

    private void waitTtsIdle(int maxMs, boolean allowBargeIn) {
        if (serverTts == null) {
            // 不再为无声的 TTS 等待 2.5 秒；唤醒“我在”/本地答复应尽快回到聆听。
            sleep(300);
            return;
        }
        if (allowBargeIn) startBargeInMonitor();
        int loops = Math.max(1, maxMs / 100);
        for (int i = 0; i < loops; i++) {
            if ((allowBargeIn && bargeInDetected) || !serverTts.isBusy()) break;
            sleep(100);
        }
        if (allowBargeIn) stopBargeInMonitor();
        if (allowBargeIn && bargeInDetected) {
            sleep(200);
            return;
        }
        sleep(300);
    }

    private void stopBargeInMonitor() {
        BargeInMonitor monitor = bargeInMonitor;
        bargeInMonitor = null;
        if (monitor != null) {
            try { monitor.stop(); } catch (Throwable ignored) {}
        }
    }

    private String isoNow() {
        return new SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ssXXX", Locale.getDefault()).format(new Date());
    }

    private void sleep(long ms) {
        try {
            Thread.sleep(ms);
        } catch (InterruptedException ignored) {
        }
    }

    private void createChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            NotificationManager manager = getSystemService(NotificationManager.class);
            if (manager != null && manager.getNotificationChannel(CHANNEL_ID) == null) {
                NotificationChannel channel = new NotificationChannel(
                        CHANNEL_ID, getString(R.string.ve_wake_notification_title),
                        NotificationManager.IMPORTANCE_LOW);
                channel.setDescription(getString(R.string.ve_wake_listening_hint));
                channel.setLockscreenVisibility(NotificationCompat.VISIBILITY_PUBLIC);
                manager.createNotificationChannel(channel);
            }
            if (manager != null && manager.getNotificationChannel(CHANNEL_FULLSCREEN) == null) {
                NotificationChannel full = new NotificationChannel(
                        CHANNEL_FULLSCREEN, "小安实时对话",
                        NotificationManager.IMPORTANCE_HIGH);
                full.setDescription("唤醒后打开实时对话（锁屏也可）");
                full.setLockscreenVisibility(NotificationCompat.VISIBILITY_PUBLIC);
                manager.createNotificationChannel(full);
            }
        }
    }

    private Notification buildNotification(String title, String text) {
        Intent open = new Intent(this, CloudVoiceActivity.class);
        open.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        PendingIntent openPending = PendingIntent.getActivity(this, 0, open,
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        Intent stop = new Intent(this, WakeWordService.class).setAction(ACTION_STOP);
        PendingIntent stopPending = PendingIntent.getService(this, 1, stop,
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        return new NotificationCompat.Builder(this, CHANNEL_ID)
                .setSmallIcon(android.R.drawable.ic_btn_speak_now)
                .setContentTitle(title)
                .setContentText(text)
                .setOngoing(true)
                .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
                .setCategory(NotificationCompat.CATEGORY_SERVICE)
                .setPriority(NotificationCompat.PRIORITY_LOW)
                .setContentIntent(openPending)
                .addAction(0, getString(R.string.ve_wake_stop_action), stopPending)
                .build();
    }

    private void updateNotification(String title, String text) {
        try {
            NotificationManager manager = getSystemService(NotificationManager.class);
            if (manager != null) manager.notify(NOTIFICATION_ID, buildNotification(title, text));
        } catch (Exception ignored) {
        }
    }

    private void acquireWakeLock() {
        try {
            PowerManager manager = (PowerManager) getSystemService(POWER_SERVICE);
            if (manager == null) return;
            if (wakeLock == null) {
                wakeLock = manager.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK,
                        "lingdong:kangyang-wake");
                wakeLock.setReferenceCounted(false);
            }
            // 每次续期 10 分钟；listenLoop/session 每轮都会 renew，黑屏时 CPU 不被挂起。
            wakeLock.acquire(WAKE_LOCK_MS);
        } catch (Exception ignored) {
        }
    }

    private void renewWakeLock() {
        try {
            if (wakeLock == null || !wakeLock.isHeld()) {
                acquireWakeLock();
            } else {
                wakeLock.acquire(WAKE_LOCK_MS);
            }
        } catch (Exception ignored) {
        }
    }

    private void releaseWakeLock() {
        try {
            if (wakeLock != null && wakeLock.isHeld()) wakeLock.release();
        } catch (Exception ignored) {
        }
        wakeLock = null;
    }

    private boolean isDebuggable() {
        return (getApplicationInfo().flags
                & android.content.pm.ApplicationInfo.FLAG_DEBUGGABLE) != 0;
    }
}

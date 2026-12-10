package com.lingdong.kangyang.voice;

import android.Manifest;
import android.app.KeyguardManager;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.media.AudioAttributes;
import android.media.AudioFormat;
import android.media.AudioRecord;
import android.media.AudioTrack;
import android.media.MediaPlayer;
import android.media.MediaRecorder;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.util.Base64;
import android.util.Log;
import android.view.Gravity;
import android.view.ViewGroup;
import android.view.WindowManager;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.core.app.ActivityCompat;
import androidx.core.content.ContextCompat;

import com.google.android.material.button.MaterialButton;

import org.json.JSONObject;

import java.io.File;
import java.io.FileOutputStream;
import java.util.ArrayDeque;

import okio.ByteString;
import okhttp3.OkHttpClient;
import okhttp3.Request;
import okhttp3.Response;
import okhttp3.WebSocket;
import okhttp3.WebSocketListener;

/**
 * 实时流式语音 MVP：PCM 持续上传，服务端 VAD/ASR/Agent/TTS 事件回传，边收边播。
 * 旧 VoiceActivity 的“每 2 秒上传文件 ASR”不在此页面使用。
 */
public class RealtimeVoiceActivity extends BaseActivity {
    private static final String TAG = "RealtimeVoice";
    private static final int SAMPLE_RATE = 16000;

    private final Handler main = new Handler(Looper.getMainLooper());
    private final OkHttpClient http = new OkHttpClient.Builder()
            .readTimeout(0, java.util.concurrent.TimeUnit.MILLISECONDS)
            .build();
    private WebSocket socket;
    private AudioRecord recorder;
    private Thread micThread;
    private volatile boolean running = false;
    private boolean endHandled = false;
    private volatile boolean playing = false;
    private volatile long muteSendUntil = 0L;
    private volatile long bargeInGraceUntil = 0L;
    private MediaPlayer player;
    private AudioTrack pcmTrack;
    private int pcmSeq = -1;
    private int pcmRate = SAMPLE_RATE;
    private boolean pcmActive = false;
    private volatile long pcmBytes = 0L;
    private long pcmStartedAt = 0L;
    private boolean pcmFirstChunkLogged = false;
    private final java.util.concurrent.ExecutorService pcmWriter =
            java.util.concurrent.Executors.newSingleThreadExecutor();
    private final ArrayDeque<String> audioQueue = new ArrayDeque<>();
    private TextView statusView;
    private TextView transcriptView;
    private TextView replyView;
    private final StringBuilder replyBuffer = new StringBuilder();
    private MediaPlayer testPlayer;
    private String testQuery = "";
    private String testSequence = "";

    @Override protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        showOverLockScreen();
        testQuery = getIntent() == null ? "" : getIntent().getStringExtra("test_query");
        if (testQuery == null) testQuery = "";
        testSequence = getIntent() == null ? "" : getIntent().getStringExtra("test_sequence");
        if (testSequence == null) testSequence = "";
        NativeUi.statusBar(this, true);
        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(dp(20), dp(24), dp(20), dp(24));

        MaterialButton close = NativeUi.ghostButton(this, "关闭");
        close.setOnClickListener(v -> finish());
        LinearLayout topRow = NativeUi.row(this);
        topRow.addView(close);
        android.view.View topSpacer = new android.view.View(this);
        topRow.addView(topSpacer, new LinearLayout.LayoutParams(0, 1, 1f));
        VoicePlaybackToggle.attach(topRow, this, NativeUi.color(this, R.color.care_ink),
                this::stopPlayback);
        root.addView(topRow);

        root.addView(NativeUi.eyebrow(this, "REALTIME VOICE"));
        root.addView(NativeUi.title(this, "小安在听"));
        statusView = NativeUi.body(this, "正在连接实时语音…");
        statusView.setPadding(0, dp(10), 0, dp(14));
        root.addView(statusView);

        transcriptView = NativeUi.body(this, "");
        transcriptView.setTextSize(18);
        transcriptView.setPadding(0, dp(8), 0, dp(8));
        root.addView(transcriptView);

        replyView = NativeUi.body(this, "");
        replyView.setTextSize(18);
        replyView.setPadding(0, dp(8), 0, dp(8));
        root.addView(replyView);

        TextView hint = NativeUi.body(this,
                "正在实时收音。说完一句会自动理解并回答；再次唤醒或关闭页面结束。");
        hint.setPadding(0, dp(18), 0, 0);
        root.addView(hint);
        setContentView(NativeUi.scroll(this, root));

        if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO)
                != PackageManager.PERMISSION_GRANTED) {
            ActivityCompat.requestPermissions(this, new String[]{Manifest.permission.RECORD_AUDIO}, 4201);
        } else {
            connect();
        }
    }

    private void showOverLockScreen() {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
                setShowWhenLocked(true);
                setTurnScreenOn(true);
            }
        } catch (Throwable ignored) {
        }
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                | WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
                | WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED
                | WindowManager.LayoutParams.FLAG_DISMISS_KEYGUARD);
        try {
            KeyguardManager keyguard = (KeyguardManager) getSystemService(KEYGUARD_SERVICE);
            if (keyguard != null && !keyguard.isKeyguardSecure()) {
                keyguard.requestDismissKeyguard(this, null);
            }
        } catch (Throwable ignored) {
        }
    }

    @Override public void onRequestPermissionsResult(int requestCode, String[] permissions, int[] results) {
        super.onRequestPermissionsResult(requestCode, permissions, results);
        if (requestCode == 4201) {
            if (results.length > 0 && results[0] == PackageManager.PERMISSION_GRANTED) connect();
            else {
                statusView.setText(UiTranslator.tr(RealtimeVoiceActivity.this, "没有麦克风权限，无法实时对话"));
            }
        }
    }

    private void connect() {
        SessionStore store = new SessionStore(this);
        String server = store.server();
        String token = store.token();
        String member = store.memberId();
        if (server == null || token == null || token.isEmpty() || member.isEmpty()) {
            statusView.setText(UiTranslator.tr(RealtimeVoiceActivity.this, "请先登录"));
            return;
        }
        String ws = server.replace("https://", "wss://").replace("http://", "ws://")
                .replaceAll("/+$", "");
        boolean qwen = getIntent() != null && getIntent().getBooleanExtra("qwen_realtime", false);
        String endpoint = qwen ? "/api/v1/voice/qwen" : "/api/v1/voice/realtime";
        String url = ws + endpoint + "?token=" + android.net.Uri.encode(token)
                + "&member_id=" + android.net.Uri.encode(member)
                + "&lang=" + android.net.Uri.encode(store.language())
                + "&conversation_id=" + android.net.Uri.encode(store.conversationId());
        socket = http.newWebSocket(new Request.Builder().url(url).build(), new WebSocketListener() {
            @Override public void onOpen(WebSocket webSocket, Response response) {
                main.post(() -> {
                    statusView.setText(UiTranslator.tr(RealtimeVoiceActivity.this, "已连接，我在听"));
                    // 先让后台唤醒服务释放麦克风，避免两个 AudioRecord 抢麦导致实时页无声。
                    try {
                        startService(new Intent(RealtimeVoiceActivity.this, WakeWordService.class)
                                .setAction(WakeWordService.ACTION_REALTIME_START));
                    } catch (Throwable ignored) {
                    }
                    // 真机自动化：把测试音频 PCM 直接注入实时 WebSocket，绕过扬声器/麦克风失真。
                    if (!testQuery.isEmpty() || !testSequence.isEmpty()) {
                        startInjectedTest();
                        return;
                    }
                    main.postDelayed(RealtimeVoiceActivity.this::startMic, 1500);
                });
            }

            @Override public void onMessage(WebSocket webSocket, String text) {
                main.post(() -> handleEvent(text));
            }

            @Override public void onFailure(WebSocket webSocket, Throwable t, Response response) {
                Log.w(TAG, "ws failure: " + t);
                main.post(() -> statusView.setText(UiTranslator.tr(RealtimeVoiceActivity.this, "实时语音连接失败，请稍后重试")));
            }

            @Override public void onClosed(WebSocket webSocket, int code, String reason) {
                main.post(() -> statusView.setText(UiTranslator.tr(RealtimeVoiceActivity.this, "实时语音已结束")));
            }
        });
    }

    private void handleEvent(String text) {
        try {
            JSONObject event = new JSONObject(text);
            String type = event.optString("type", "");
            if ("status".equals(type)) {
                statusView.setText(event.optString("text", "我在听"));
            } else if ("partial".equals(type)) {
                // 近流式：句末 ASR 之前先显示当前缓冲的部分识别结果。
                String partial = event.optString("text", "");
                if (!partial.isEmpty()) transcriptView.setText("识别中… " + partial);
            } else if ("asr".equals(type)) {
                String date = event.optString("date", "");
                transcriptView.setText((date.isEmpty() ? "" : date + " · ") + "你说：" + event.optString("text", ""));
                replyBuffer.setLength(0);
                replyView.setText("");
            } else if ("reply".equals(type)) {
                String sentence = event.optString("text", "");
                boolean append = event.optBoolean("append", false);
                if (!append) replyBuffer.setLength(0);
                replyBuffer.append(sentence);
                replyView.setText("小安：" + replyBuffer);
            } else if ("audio".equals(type)) {
                enqueueAudio(event.optString("data", ""));
            } else if ("audio_start".equals(type)) {
                startPcmPlayback(event.optInt("rate", SAMPLE_RATE), event.optInt("seq", 0));
            } else if ("audio_chunk".equals(type)) {
                if (event.optInt("seq", -1) == pcmSeq) appendPcm(event.optString("data", ""));
            } else if ("audio_end".equals(type)) {
                if (event.optInt("seq", -1) == pcmSeq) finishPcm();
            } else if ("pause".equals(type)) {
                enqueuePause(event.optInt("ms", 0));
            } else if ("conversation".equals(type)) {
                String conversationId = event.optString("id", "");
                if (!conversationId.isEmpty()) {
                    new SessionStore(this).saveConversationId(conversationId);
                }
            } else if ("end".equals(type)) {
                if (endHandled) return;
                endHandled = true;
                statusView.setText(UiTranslator.tr(RealtimeVoiceActivity.this, "本轮已结束，我先退下了"));
                stopMic();
                // 保留 socket，等服务端把“好的，我先退下了。需要时再叫我。”音频发完；
                // 立即 close 会把收尾语音截断。
                main.postDelayed(() -> {
                    if (socket != null) socket.close(1000, "end");
                    finish();
                }, 9000);
            } else if ("closed".equals(type)) {
                if (endHandled) return;
                endHandled = true;
                statusView.setText(UiTranslator.tr(RealtimeVoiceActivity.this, "本轮已结束，我先退下了"));
                stopMic();
                if (socket != null) socket.close(1000, "end");
                // 收尾音频已在播放队列里，留足播放时间再关页面。
                main.postDelayed(this::finish, 6000);
            } else if ("error".equals(type)) {
                statusView.setText(event.optString("text", "实时语音暂时不可用"));
            }
        } catch (Exception e) {
            Log.w(TAG, "bad event: " + e.getMessage());
        }
    }

    private void startMic() {
        if (running) return;
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO)
                != PackageManager.PERMISSION_GRANTED) {
            statusView.setText(UiTranslator.tr(RealtimeVoiceActivity.this, "需要麦克风权限"));
            ActivityCompat.requestPermissions(this, new String[]{Manifest.permission.RECORD_AUDIO}, 4201);
            return;
        }
        try {
            int min = AudioRecord.getMinBufferSize(SAMPLE_RATE, AudioFormat.CHANNEL_IN_MONO,
                    AudioFormat.ENCODING_PCM_16BIT);
            // 优先用 VOICE_COMMUNICATION 打开系统 AEC，避免小安自己的 TTS 被当成插话。
            recorder = new AudioRecord(MediaRecorder.AudioSource.VOICE_COMMUNICATION,
                    SAMPLE_RATE, AudioFormat.CHANNEL_IN_MONO,
                    AudioFormat.ENCODING_PCM_16BIT, Math.max(min, SAMPLE_RATE));
            if (recorder.getState() != AudioRecord.STATE_INITIALIZED) {
                try { recorder.release(); } catch (Throwable ignored) {}
                recorder = new AudioRecord(MediaRecorder.AudioSource.MIC,
                        SAMPLE_RATE, AudioFormat.CHANNEL_IN_MONO,
                        AudioFormat.ENCODING_PCM_16BIT, Math.max(min, SAMPLE_RATE));
            }
            if (recorder.getState() != AudioRecord.STATE_INITIALIZED) {
                Log.w(TAG, "AudioRecord not initialized state=" + recorder.getState());
                statusView.setText(UiTranslator.tr(RealtimeVoiceActivity.this, "麦克风不可用"));
                return;
            }
            recorder.startRecording();
            Log.i(TAG, "AudioRecord started source=MIC rate=" + SAMPLE_RATE);
            running = true;
            micThread = new Thread(() -> {
                byte[] buf = new byte[3200];
                int frames = 0;
                while (running) {
                    int read = recorder.read(buf, 0, buf.length);
                    if (read <= 0) continue;
                    if (++frames == 1) Log.i(TAG, "first mic frame bytes=" + read);
                    if (frames % 100 == 0) Log.i(TAG, "mic frames=" + frames + " rms=" + rms(buf, read));
                    // 播放期间仍然检测用户插话；检测到明显用户声就停播并继续上传。
                    long nowMs = android.os.SystemClock.elapsedRealtime();
                    // 播放开头给 AEC 一个稳定窗口；阈值提高，避免把系统 TTS 的起音误判成插话。
                    if (playing && nowMs >= bargeInGraceUntil && rms(buf, read) > 3200) {
                        stopPlayback();
                        sendInterrupt();
                    }
                    if (!playing && socket != null
                            && android.os.SystemClock.elapsedRealtime() >= muteSendUntil) {
                        socket.send(ByteString.of(buf, 0, read));
                    }
                }
            }, "realtime-mic");
            micThread.start();
        } catch (Throwable e) {
            Log.w(TAG, "start mic failed: " + e.getMessage());
            statusView.setText(UiTranslator.tr(RealtimeVoiceActivity.this, "麦克风启动失败"));
        }
    }

    /** 通知服务端取消当前回复；否则本地停了，服务端还会继续生成后续 TTS。 */
    private void sendInterrupt() {
        try {
            if (socket != null) {
                socket.send("{\"type\":\"interrupt\"}");
                Log.i(TAG, "sent interrupt after barge-in");
            }
        } catch (Throwable e) {
            Log.w(TAG, "send interrupt failed: " + e.getMessage());
        }
    }

    private void stopMic() {
        running = false;
        try { if (recorder != null) recorder.stop(); } catch (Throwable ignored) {}
        try { if (recorder != null) recorder.release(); } catch (Throwable ignored) {}
        recorder = null;
    }

    private void startInjectedTest() {
        new Thread(() -> {
            String[] queries = testSequence.isEmpty()
                    ? new String[]{testQuery}
                    : testSequence.split(",");
            try {
                for (int qi = 0; qi < queries.length; qi++) {
                    String name = queries[qi].trim();
                    if (name.isEmpty()) continue;
                    if (qi > 0) Thread.sleep(11000);
                    try (java.io.InputStream in = getAssets().open("voice_tests/" + name)) {
                        // 跳过 44 字节 WAV 头，按 100ms 帧注入。
                        byte[] header = new byte[44];
                        int skipped = in.read(header);
                        byte[] buffer = new byte[3200];
                        int read;
                        int frames = 0;
                        while ((read = in.read(buffer)) > 0) {
                            if (socket != null) socket.send(ByteString.of(buffer, 0, read));
                            frames++;
                            Thread.sleep(80);
                        }
                        for (int i = 0; i < 12; i++) {
                            if (socket != null) socket.send(ByteString.of(new byte[3200]));
                            Thread.sleep(100);
                        }
                        Log.i(TAG, "injected turn=" + (qi + 1) + " query=" + name
                                + " frames=" + frames + " header=" + skipped);
                    }
                }
            } catch (Throwable e) {
                Log.w(TAG, "inject test failed: " + e.getMessage());
            }
        }, "realtime-test-inject").start();
    }

    private void playTestQuery() {
        try (java.io.InputStream in = getAssets().open("voice_tests/" + testQuery)) {
            File file = new File(getCacheDir(), "test_" + testQuery);
            try (FileOutputStream out = new FileOutputStream(file)) {
                byte[] buffer = new byte[8192];
                int read;
                while ((read = in.read(buffer)) > 0) out.write(buffer, 0, read);
            }
            testPlayer = new MediaPlayer();
            testPlayer.setDataSource(file.getAbsolutePath());
            testPlayer.setOnCompletionListener(mp -> {
                try { mp.release(); } catch (Throwable ignored) {}
                testPlayer = null;
            });
            testPlayer.prepare();
            testPlayer.start();
            Log.i(TAG, "test query playback: " + testQuery);
        } catch (Throwable e) {
            Log.w(TAG, "test query failed: " + e.getMessage());
        }
    }

    /** L2：服务端 PCM 分块下发，AudioTrack 边收边播，首音不必等整句合成完。 */
    private void startPcmPlayback(int rate, int seq) {
        stopPcmPlayback();
        int min = AudioTrack.getMinBufferSize(rate, AudioFormat.CHANNEL_OUT_MONO,
                AudioFormat.ENCODING_PCM_16BIT);
        int bufferSize = Math.max(min, rate / 10 * 2 * 4);
        try {
            pcmTrack = new AudioTrack.Builder()
                    .setAudioAttributes(new AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_ASSISTANT)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                            .build())
                    .setAudioFormat(new AudioFormat.Builder()
                            .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                            .setSampleRate(rate)
                            .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                            .build())
                    .setBufferSizeInBytes(bufferSize)
                    .setTransferMode(AudioTrack.MODE_STREAM)
                    .build();
            pcmTrack.play();
        } catch (Throwable e) {
            Log.w(TAG, "pcm track start failed: " + e.getMessage());
            pcmTrack = null;
            return;
        }
        pcmSeq = seq;
        pcmRate = rate;
        pcmBytes = 0L;
        pcmStartedAt = android.os.SystemClock.elapsedRealtime();
        pcmFirstChunkLogged = false;
        pcmActive = true;
        playing = true;
        bargeInGraceUntil = pcmStartedAt + 1200L;
        Log.i(TAG, "pcm playback start seq=" + seq + " rate=" + rate);
    }

    private void appendPcm(String base64) {
        if (!pcmActive || pcmTrack == null) return;
        byte[] data;
        try {
            data = Base64.decode(base64, Base64.DEFAULT);
        } catch (Throwable e) {
            return;
        }
        if (data.length == 0) return;
        if (!pcmFirstChunkLogged) {
            pcmFirstChunkLogged = true;
            Log.i(TAG, "pcm first chunk after "
                    + (android.os.SystemClock.elapsedRealtime() - pcmStartedAt) + "ms");
        }
        final AudioTrack track = pcmTrack;
        if (track == null) return;
        pcmWriter.execute(() -> {
            try {
                int written = track.write(data, 0, data.length);
                if (written > 0) pcmBytes += written;
            } catch (Throwable e) {
                Log.w(TAG, "pcm write failed: " + e.getMessage());
            }
        });
    }

    private void finishPcm() {
        if (!pcmActive) return;
        pcmActive = false;
        final int seq = pcmSeq;
        long durationMs = pcmBytes * 1000L / Math.max(1, pcmRate * 2L);
        long elapsed = android.os.SystemClock.elapsedRealtime() - pcmStartedAt;
        long remain = Math.max(0L, durationMs - elapsed);
        Log.i(TAG, "pcm playback end seq=" + seq + " bytes=" + pcmBytes + " remain=" + remain);
        main.postDelayed(() -> {
            if (pcmSeq == seq) releasePcmTrack();
        }, remain + 150L);
    }

    private void releasePcmTrack() {
        AudioTrack track = pcmTrack;
        pcmTrack = null;
        pcmActive = false;
        pcmSeq = -1;
        if (track != null) {
            pcmWriter.execute(() -> {
                try { track.stop(); } catch (Throwable ignored) {}
                try { track.release(); } catch (Throwable ignored) {}
            });
        }
        playing = false;
        muteSendUntil = android.os.SystemClock.elapsedRealtime() + 2000L;
        playNext();
    }

    private void stopPcmPlayback() {
        pcmActive = false;
        AudioTrack track = pcmTrack;
        pcmTrack = null;
        if (track != null) {
            pcmWriter.execute(() -> {
                try { track.pause(); } catch (Throwable ignored) {}
                try { track.flush(); } catch (Throwable ignored) {}
                try { track.release(); } catch (Throwable ignored) {}
            });
        }
        pcmSeq = -1;
        pcmBytes = 0L;
    }

    private void enqueueAudio(String base64) {
        if (base64 == null || base64.isEmpty()) return;
        synchronized (audioQueue) {
            audioQueue.addLast("audio:" + base64);
        }
        playNext();
    }

    private void enqueuePause(int ms) {
        if (ms <= 0) return;
        synchronized (audioQueue) {
            audioQueue.addLast("pause:" + Math.min(1500, ms));
        }
        playNext();
    }

    private void playNext() {
        synchronized (audioQueue) {
            if (playing || player != null || audioQueue.isEmpty()) return;
            playing = true;
        }
        String item;
        synchronized (audioQueue) {
            item = audioQueue.pollFirst();
        }
        if (item == null) {
            playing = false;
            return;
        }
        if (item.startsWith("pause:")) {
            int ms;
            try {
                ms = Integer.parseInt(item.substring(6));
            } catch (Exception e) {
                ms = 0;
            }
            main.postDelayed(() -> {
                playing = false;
                playNext();
            }, ms);
            return;
        }
        String base64 = item.startsWith("audio:") ? item.substring(6) : item;
        try {
            byte[] data = Base64.decode(base64, Base64.DEFAULT);
            File file = new File(getCacheDir(), "realtime_tts_" + System.nanoTime() + ".mp3");
            try (FileOutputStream out = new FileOutputStream(file)) { out.write(data); }
            player = new MediaPlayer();
            player.setDataSource(file.getAbsolutePath());
            player.setOnCompletionListener(mp -> {
                try { mp.release(); } catch (Throwable ignored) {}
                player = null;
                playing = false;
                // TTS 刚播完的 2s 内不把扬声器尾音当用户说话，彻底杜绝“今天”自循环。
                muteSendUntil = android.os.SystemClock.elapsedRealtime() + 2000;
                file.delete();
                playNext();
            });
            player.prepare();
            bargeInGraceUntil = android.os.SystemClock.elapsedRealtime() + 1200L;
            player.start();
        } catch (Throwable e) {
            Log.w(TAG, "play audio failed: " + e.getMessage());
            playing = false;
            if (player != null) {
                try { player.release(); } catch (Throwable ignored) {}
                player = null;
            }
            playNext();
        }
    }

    private void stopPlayback() {
        synchronized (audioQueue) {
            audioQueue.clear();
        }
        stopPcmPlayback();
        try {
            if (player != null) {
                player.stop();
                player.release();
            }
        } catch (Throwable ignored) {
        }
        player = null;
        playing = false;
        bargeInGraceUntil = 0L;
    }

    private static double rms(byte[] data, int length) {
        long sum = 0;
        int n = 0;
        for (int i = 0; i + 1 < length; i += 2) {
            int sample = (short) ((data[i] & 0xFF) | (data[i + 1] << 8));
            sum += (long) sample * sample;
            n++;
        }
        return n == 0 ? 0 : Math.sqrt((double) sum / n);
    }

    @Override protected void onDestroy() {
        running = false;
        stopPlayback();
        pcmWriter.shutdownNow();
        stopMic();
        if (socket != null) {
            try { socket.close(1000, "destroy"); } catch (Throwable ignored) {}
            socket = null;
        }
        http.dispatcher().executorService().shutdown();
        try { if (testPlayer != null) { testPlayer.stop(); testPlayer.release(); } } catch (Throwable ignored) {}
        testPlayer = null;
        try {
            startService(new Intent(this, WakeWordService.class)
                    .setAction(WakeWordService.ACTION_REALTIME_END));
        } catch (Throwable ignored) {
        }
        super.onDestroy();
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }
}

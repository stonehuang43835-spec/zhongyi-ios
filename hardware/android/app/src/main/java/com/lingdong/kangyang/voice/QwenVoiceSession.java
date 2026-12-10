package com.lingdong.kangyang.voice;

import android.content.Context;
import android.media.AudioFormat;
import android.media.AudioRecord;
import android.media.AudioTrack;
import android.media.MediaRecorder;
import android.util.Base64;
import android.util.Log;

import org.json.JSONObject;

import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;

import okhttp3.OkHttpClient;
import okhttp3.Request;
import okhttp3.Response;
import okhttp3.WebSocket;
import okhttp3.WebSocketListener;

/**
 * 后台 Qwen-Audio-Live 实时会话：不弹页面，唤醒后直接建立 WebSocket，
 * 16k PCM 上行、24k PCM 下行，原生全双工/打断由 Qwen 负责。
 */
public final class QwenVoiceSession {
    private static final String TAG = "QwenVoice";
    private static final int MIC_RATE = 16000;
    private static final int FRAME_BYTES = 640; // 20ms
    private static final long MAX_SESSION_MS = 180_000L;

    public interface Listener {
        void onEnded();
        void onError(String message);
    }

    private final Context context;
    private final Listener listener;
    private final OkHttpClient http = new OkHttpClient.Builder()
            .connectTimeout(15, TimeUnit.SECONDS)
            .readTimeout(0, TimeUnit.MILLISECONDS)
            .pingInterval(20, TimeUnit.SECONDS)
            .build();
    private volatile boolean running;
    private volatile WebSocket socket;
    private volatile AudioRecord record;
    private volatile AudioTrack track;
    private volatile int trackRate = 24000;
    private volatile long startedAt;
    private volatile CountDownLatch readyLatch = new CountDownLatch(1);
    private volatile boolean micStarted;
    private final StringBuilder replyBuffer = new StringBuilder();
    private int replySentences;
    private volatile boolean limitCloseScheduled;
    private Thread micThread;
    private Thread watchdog;

    public QwenVoiceSession(Context context, Listener listener) {
        this.context = context.getApplicationContext();
        this.listener = listener;
    }

    public boolean start() {
        if (running) return true;
        SessionStore store = new SessionStore(context);
        String server = store.server();
        String token = store.token();
        String member = store.memberId();
        if (server == null || token == null || token.isEmpty() || member == null || member.isEmpty()) {
            return false;
        }
        String ws = server.replace("https://", "wss://").replace("http://", "ws://")
                .replaceAll("/+$", "");
        String url = ws + "/api/v1/voice/qwen?token=" + android.net.Uri.encode(token)
                + "&member_id=" + android.net.Uri.encode(member)
                + "&conversation_id=" + android.net.Uri.encode(store.conversationId())
                + "&lang=" + android.net.Uri.encode(store.language());
        running = true;
        readyLatch = new CountDownLatch(1);
        micStarted = false;
        replyBuffer.setLength(0);
        replySentences = 0;
        limitCloseScheduled = false;
        startedAt = System.currentTimeMillis();
        socket = http.newWebSocket(new Request.Builder().url(url).build(), new WebSocketListener() {
            @Override public void onOpen(WebSocket webSocket, Response response) {
                Log.i(TAG, "qwen ws open, waiting upstream ready");
            }

            @Override public void onMessage(WebSocket webSocket, String text) {
                handleEvent(text);
            }

            @Override public void onFailure(WebSocket webSocket, Throwable t, Response response) {
                Log.w(TAG, "qwen ws failure: " + t);
                finish("ws_failure");
            }

            @Override public void onClosed(WebSocket webSocket, int code, String reason) {
                Log.i(TAG, "qwen ws closed " + code);
                finish("ws_closed");
            }
        });
        watchdog = new Thread(() -> {
            while (running) {
                try { Thread.sleep(1000); } catch (InterruptedException ignored) { }
                if (running && System.currentTimeMillis() - startedAt > MAX_SESSION_MS) {
                    Log.i(TAG, "qwen session max duration, closing");
                    finish("timeout");
                }
            }
        }, "qwen-watchdog");
        watchdog.start();
        // 必须等后端 Qwen 上游真正 session.updated；否则以前 start() 假成功会吞掉唤醒。
        try {
            if (!readyLatch.await(8, TimeUnit.SECONDS) || !running) {
                Log.w(TAG, "qwen handshake timeout/failure, fall back");
                finish("handshake_timeout");
                return false;
            }
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            finish("handshake_interrupted");
            return false;
        }
        startMic();
        return true;
    }

    /** 唤醒后把首句/唤醒确认交给 Qwen，让它用 Qwen 自己的声音播报。 */
    public boolean sendText(String text) {
        WebSocket ws = socket;
        if (ws == null || text == null || text.trim().isEmpty()) return false;
        try {
            org.json.JSONObject body = new org.json.JSONObject();
            body.put("type", "user_text");
            body.put("text", text.trim());
            return ws.send(body.toString());
        } catch (Throwable e) {
            Log.w(TAG, "qwen sendText failed: " + e.getMessage());
            return false;
        }
    }

    private void handleEvent(String text) {
        try {
            JSONObject event = new JSONObject(text);
            String type = event.optString("type", "");
            if ("audio_start".equals(type)) {
                initTrack(event.optInt("rate", 24000));
            } else if ("audio_chunk".equals(type)) {
                byte[] pcm = Base64.decode(event.optString("data", ""), Base64.DEFAULT);
                AudioTrack player = track;
                if (player != null && pcm.length > 0) {
                    player.write(pcm, 0, pcm.length);
                }
            } else if ("audio_end".equals(type)) {
                // 保持 AudioTrack 等待下一轮；只在结束时释放。
            } else if ("ready".equals(type) || "status".equals(type)) {
                if (event.optBoolean("ready", false)
                        || "ready".equals(type)
                        || event.optString("text", "").contains("已连接")) {
                    readyLatch.countDown();
                }
            } else if ("end".equals(type)) {
                finish("server_end");
            } else if ("error".equals(type)) {
                Log.w(TAG, "qwen error event: " + event.optString("message", ""));
                finish("server_error");
            } else if ("reply".equals(type)) {
                String delta = event.optString("text", "");
                Log.i(TAG, "qwen reply: " + delta);
                replyBuffer.append(delta);
                replySentences += countSentenceEnds(delta);
                // Qwen 也会说多；语音只保留前 3 句/约 220 字，用户要“说重点”。
                if (replySentences >= 3 || replyBuffer.length() >= 220) {
                    Log.i(TAG, "qwen reply limit reached, stop and listen");
                    if (!limitCloseScheduled) {
                        limitCloseScheduled = true;
                        // 留 1.2s 让后端收到 session.turn.end 并落对话记录，再关音频。
                        new Thread(() -> {
                            sleep(1200);
                            finish("reply_limit");
                        }, "qwen-reply-limit").start();
                    }
                }
            } else if ("asr".equals(type)) {
                Log.i(TAG, "qwen heard: " + event.optString("text", ""));
            }
        } catch (Throwable e) {
            Log.w(TAG, "qwen event parse: " + e.getMessage());
        }
    }

    private void startMic() {
        if (micStarted) return;
        micStarted = true;
        try {
            int min = AudioRecord.getMinBufferSize(MIC_RATE, AudioFormat.CHANNEL_IN_MONO,
                    AudioFormat.ENCODING_PCM_16BIT);
            int source = MediaRecorder.AudioSource.VOICE_COMMUNICATION;
            record = new AudioRecord(source, MIC_RATE, AudioFormat.CHANNEL_IN_MONO,
                    AudioFormat.ENCODING_PCM_16BIT, Math.max(min, MIC_RATE * 2));
            if (record.getState() != AudioRecord.STATE_INITIALIZED) {
                record.release();
                record = new AudioRecord(MediaRecorder.AudioSource.MIC, MIC_RATE,
                        AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT,
                        Math.max(min, MIC_RATE * 2));
            }
            if (record.getState() != AudioRecord.STATE_INITIALIZED) {
                finish("mic_init");
                return;
            }
            record.startRecording();
            micThread = new Thread(() -> {
                byte[] buffer = new byte[FRAME_BYTES];
                // 丢掉 AudioRecord 启动前积压的缓冲，避免一上来就“突发”几秒音频触发 rate_limit。
                sleep(250);
                long nextAt = System.currentTimeMillis();
                while (running) {
                    int read = record.read(buffer, 0, buffer.length);
                    if (read <= 0) {
                        sleep(20);
                        continue;
                    }
                    WebSocket ws = socket;
                    if (ws == null) break;
                    ws.send(okio.ByteString.of(buffer, 0, read));
                    // Qwen 要求上行不超过 1.2 倍实时，按 25ms/帧（约 0.8 倍）保守节流。
                    nextAt += 25;
                    long wait = nextAt - System.currentTimeMillis();
                    if (wait > 0) sleep(wait);
                    else if (wait < -200) nextAt = System.currentTimeMillis();
                }
            }, "qwen-mic");
            micThread.start();
            Log.i(TAG, "qwen mic started");
        } catch (Throwable e) {
            Log.w(TAG, "qwen mic failed: " + e.getMessage());
            finish("mic_failed");
        }
    }

    private void initTrack(int rate) {
        if (track != null && rate == trackRate) return;
        releaseTrack();
        trackRate = rate;
        int min = AudioTrack.getMinBufferSize(rate, AudioFormat.CHANNEL_OUT_MONO,
                AudioFormat.ENCODING_PCM_16BIT);
        track = new AudioTrack.Builder()
                .setAudioAttributes(new android.media.AudioAttributes.Builder()
                        .setUsage(android.media.AudioAttributes.USAGE_ASSISTANT)
                        .setContentType(android.media.AudioAttributes.CONTENT_TYPE_SPEECH)
                        .build())
                .setAudioFormat(new AudioFormat.Builder()
                        .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                        .setSampleRate(rate)
                        .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                        .build())
                .setBufferSizeInBytes(Math.max(min * 2, rate))
                .setTransferMode(AudioTrack.MODE_STREAM)
                .build();
        track.play();
        Log.i(TAG, "qwen track start rate=" + rate);
    }

    private void releaseTrack() {
        AudioTrack player = track;
        track = null;
        if (player != null) {
            try { player.stop(); } catch (Throwable ignored) { }
            try { player.release(); } catch (Throwable ignored) { }
        }
    }

    public void stop() {
        finish("stop");
    }

    private synchronized void finish(String reason) {
        if (!running && socket == null && record == null) return;
        Log.i(TAG, "qwen session finish: " + reason);
        running = false;
        readyLatch.countDown();
        WebSocket ws = socket;
        socket = null;
        if (ws != null) {
            try { ws.close(1000, reason); } catch (Throwable ignored) { }
        }
        AudioRecord mic = record;
        record = null;
        if (mic != null) {
            try { mic.stop(); } catch (Throwable ignored) { }
            try { mic.release(); } catch (Throwable ignored) { }
        }
        releaseTrack();
        Thread thread = micThread;
        micThread = null;
        if (thread != null && thread != Thread.currentThread()) {
            try { thread.join(500); } catch (InterruptedException ignored) { }
        }
        http.dispatcher().executorService().shutdown();
        if (listener != null) listener.onEnded();
    }

    private static void sleep(long ms) {
        try { Thread.sleep(ms); } catch (InterruptedException ignored) { }
    }

    private static int countSentenceEnds(String text) {
        if (text == null) return 0;
        int count = 0;
        for (int i = 0; i < text.length(); i++) {
            char c = text.charAt(i);
            if (c == '。' || c == '！' || c == '？' || c == '!' || c == '?') count++;
        }
        return count;
    }
}

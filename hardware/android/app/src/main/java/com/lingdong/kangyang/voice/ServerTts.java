package com.lingdong.kangyang.voice;

import android.content.Context;
import android.media.AudioAttributes;
import android.media.MediaPlayer;
import android.net.Uri;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;

import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.ArrayDeque;
import java.util.Locale;
import java.util.Queue;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;

/**
 * 服务端 TTS 播放器：逐句请求 /api/v1/voice/tts，缓存 mp3 后串行播放。
 * MOSS-TTS-Nano 合成较慢，必须串行排队，避免并发拖垮服务器；失败时回退本地 TTS。
 */
public class ServerTts {
    private static final String TAG = "ServerTts";
    private static final ExecutorService EXECUTOR = Executors.newSingleThreadExecutor();
    private static final ExecutorService PREFETCH = Executors.newSingleThreadExecutor();
    private static final String CACHE_VERSION = "voice-robot-v2";
    private static final Handler MAIN = new Handler(Looper.getMainLooper());

    private final Queue<String> queue = new ArrayDeque<>();
    private final Context context;
    private final String baseUrl;
    private volatile String token;
    private final LocalTts fallback;
    private final File cacheDir;

    private volatile boolean running = false;
    private volatile boolean stopped = false;
    private volatile MediaPlayer current;
    private volatile String prefetching = "";

    public ServerTts(Context context, String baseUrl, String token, LocalTts fallback) {
        this.context = context.getApplicationContext();
        this.baseUrl = (baseUrl == null ? "" : baseUrl).replaceAll("/+$", "");
        this.token = token == null ? "" : token;
        this.fallback = fallback;
        this.cacheDir = new File(context.getCacheDir(), "server_tts");
        if (!cacheDir.exists()) cacheDir.mkdirs();
        resetCacheIfVersionChanged();
    }

    /** 交互式语音（问话回答、朗读按钮）始终播放；年龄开关只管被动播报。 */
    public void speak(String text) {
        if (text == null || text.trim().isEmpty()) return;
        stopped = false;
        synchronized (queue) {
            queue.add(text.trim());
            if (running) return;
            running = true;
        }
        EXECUTOR.execute(this::pump);
    }

    public boolean isBusy() {
        return running || current != null;
    }

    /** 被动播报（问候语、自动提醒、资讯播报）：受「语音播报」开关控制。 */
    public void speakPassive(String text) {
        if (!VoicePlaybackStore.isEnabled(context)) return;
        speak(text);
    }

    /** 常驻唤醒服务连续跑几天，access_token 过期后必须换新，否则 TTS 一直 401。 */
    public void updateToken(String value) {
        String next = value == null ? "" : value.trim();
        if (!next.isEmpty() && !next.equals(token)) token = next;
    }

    private String voiceId() {
        return VoiceRobotStore.voiceId(context);
    }

    private void pump() {
        while (!stopped) {
            String text;
            synchronized (queue) {
                text = queue.poll();
                if (text == null) {
                    running = false;
                    return;
                }
            }
            try {
                if (VoiceRobotStore.isOffline(context)) {
                    // 离线模式：固定本地女声；未下载语音包则静音并提示，不回退云端/系统音色。
                    if (!OfflineTtsPack.isReady(context)) {
                        Log.w(TAG, "offline engine selected but pack not downloaded");
                        continue;
                    }
                    final int estimate = Math.max(1200, text.length() * 180);
                    VoiceProgressHud.notifyPlayback(0, estimate, true);
                    final long start = System.currentTimeMillis();
                    final Runnable[] ticker = new Runnable[1];
                    ticker[0] = () -> {
                        if (stopped) {
                            VoiceProgressHud.notifyPlayback(0, 0, false);
                            return;
                        }
                        int position = (int) (System.currentTimeMillis() - start);
                        if (position >= estimate) {
                            VoiceProgressHud.notifyPlayback(0, 0, false);
                        } else {
                            VoiceProgressHud.notifyPlayback(position, estimate, true);
                            MAIN.postDelayed(ticker[0], 200);
                        }
                    };
                    MAIN.post(ticker[0]);
                    boolean played = SherpaTts.get(context).speakBlocking(text);
                    VoiceProgressHud.notifyPlayback(0, 0, false);
                    if (!played) {
                        Log.w(TAG, "offline tts failed, keep silent (do not switch voice)");
                    }
                    continue;
                }
                // 云端单一音色：绝不混入本地另一套声音。
                File audio = fetch(text);
                if (audio != null) {
                    prefetchNext();
                    playBlocking(audio);
                } else {
                    Log.w(TAG, "cloud tts returned empty, skip sentence");
                }
            } catch (Exception e) {
                // 保持当前音色；不切换本地/系统 TTS。
                Log.w(TAG, "server tts failed, skip sentence: " + e.getMessage());
            }
        }
        synchronized (queue) {
            running = false;
        }
    }

    private void prefetchNext() {
        String next;
        synchronized (queue) {
            next = queue.peek();
        }
        if (next == null || next.isEmpty()) return;
        synchronized (this) {
            if (next.equals(prefetching)) return;
            prefetching = next;
        }
        final String value = next;
        PREFETCH.execute(() -> {
            try {
                fetch(value);
            } catch (Exception e) {
                Log.d(TAG, "prefetch failed: " + e.getMessage());
            } finally {
                synchronized (this) {
                    if (value.equals(prefetching)) prefetching = "";
                }
            }
        });
    }

    private void resetCacheIfVersionChanged() {
        File marker = new File(cacheDir, ".cache_version");
        try {
            String current = "";
            if (marker.exists()) {
                byte[] bytes = new byte[(int) marker.length()];
                try (java.io.FileInputStream in = new java.io.FileInputStream(marker)) {
                    int read = in.read(bytes);
                    if (read > 0) current = new String(bytes, 0, read, StandardCharsets.UTF_8).trim();
                }
            }
            if (CACHE_VERSION.equals(current)) return;
            File[] old = cacheDir.listFiles((dir, name) -> name.endsWith(".mp3"));
            if (old != null) {
                for (File file : old) file.delete();
            }
            try (FileOutputStream out = new FileOutputStream(marker)) {
                out.write(CACHE_VERSION.getBytes(StandardCharsets.UTF_8));
            }
        } catch (Exception e) {
            Log.w(TAG, "clear old tts cache failed: " + e.getMessage());
        }
    }

    private synchronized File fetch(String text) throws Exception {
        File cached = cacheFile(text);
        if (cached.exists() && cached.length() > 512) return cached;
        try {
            return fetchRemote(text, cached);
        } catch (AuthError authError) {
            // 2026-12-13（用户报障「唤醒后 5–10 分钟才回复/中途停住」）：
            // 常驻服务跑几天后 access_token 过期，旧实现每句 TTS 都 401 → 该句直接静默跳过，
            // 用户听到的就是「回答播到一半没了」。这里刷新一次 token 并重试同一句。
            String renewed = ApiClient.refreshAccessToken(context, baseUrl);
            if (renewed != null && !renewed.isEmpty()) {
                updateToken(renewed);
                Log.i(TAG, "tts token refreshed after HTTP 401/403");
                return fetchRemote(text, cached);
            }
            throw authError;
        }
    }

    private static final class AuthError extends Exception {
        AuthError(String message) { super(message); }
    }

    private File fetchRemote(String text, File cached) throws Exception {
        HttpURLConnection conn = null;
        try {
            URL url = new URL(baseUrl + "/api/v1/voice/tts");
            conn = (HttpURLConnection) url.openConnection();
            conn.setRequestMethod("POST");
            conn.setConnectTimeout(5000);
            conn.setReadTimeout(10000);
            conn.setDoOutput(true);
            conn.setRequestProperty("Content-Type", "application/json; charset=utf-8");
            conn.setRequestProperty("Accept", "audio/mpeg");
            String currentToken = token;
            if (!currentToken.isEmpty()) conn.setRequestProperty("Authorization", "Bearer " + currentToken);
            JSONObject body = new JSONObject();
            body.put("text", text);
            body.put("voice", voiceId());
            byte[] payload = body.toString().getBytes(StandardCharsets.UTF_8);
            try (OutputStream os = conn.getOutputStream()) {
                os.write(payload);
            }
            int code = conn.getResponseCode();
            if (code == 401 || code == 403) {
                throw new AuthError("HTTP " + code);
            }
            if (code < 200 || code >= 300) {
                InputStream err = conn.getErrorStream();
                throw new IllegalStateException("HTTP " + code + " " + readAll(err));
            }
            byte[] audio;
            try (InputStream in = conn.getInputStream()) {
                audio = readBytes(in);
            }
            if (audio.length < 512) throw new IllegalStateException("empty audio");
            File temp = new File(cacheDir, cached.getName() + ".tmp");
            try (FileOutputStream out = new FileOutputStream(temp)) {
                out.write(audio);
            }
            if (!temp.renameTo(cached)) {
                temp.delete();
            }
            return cached;
        } finally {
            if (conn != null) conn.disconnect();
        }
    }

    private File cacheFile(String text) {
        try {
            MessageDigest digest = MessageDigest.getInstance("SHA-256");
            byte[] hash = digest.digest((CACHE_VERSION + "|" + voiceId() + "|" + text).getBytes(StandardCharsets.UTF_8));
            StringBuilder sb = new StringBuilder();
            for (byte b : hash) sb.append(String.format(Locale.US, "%02x", b));
            return new File(cacheDir, "tts_" + sb.substring(0, 24) + ".mp3");
        } catch (Exception e) {
            return new File(cacheDir, "tts_" + Math.abs(text.hashCode()) + ".mp3");
        }
    }

    private void playBlocking(File audio) throws Exception {
        if (stopped) return;
        CountDownLatch done = new CountDownLatch(1);
        MAIN.post(() -> {
            try {
                stopCurrent();
                MediaPlayer player = new MediaPlayer();
                player.setAudioAttributes(new AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ASSISTANT)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                        .build());
                player.setDataSource(context, Uri.fromFile(audio));
                player.setOnCompletionListener(mp -> {
                    VoiceProgressHud.notifyPlayback(0, 0, false);
                    try { mp.release(); } catch (Exception ignored) { }
                    if (current == mp) current = null;
                    done.countDown();
                });
                player.setOnErrorListener((mp, what, extra) -> {
                    VoiceProgressHud.notifyPlayback(0, 0, false);
                    try { mp.release(); } catch (Exception ignored) { }
                    if (current == mp) current = null;
                    done.countDown();
                    return true;
                });
                current = player;
                player.prepare();
                player.start();
                startPlaybackTicker(player);
            } catch (Exception e) {
                done.countDown();
                Log.w(TAG, "play failed: " + e.getMessage());
            }
        });
        done.await(180, TimeUnit.SECONDS);
    }

    private void startPlaybackTicker(final MediaPlayer player) {
        MAIN.post(new Runnable() {
            @Override
            public void run() {
                if (current != player) {
                    VoiceProgressHud.notifyPlayback(0, 0, false);
                    return;
                }
                try {
                    if (player.isPlaying()) {
                        int duration = player.getDuration();
                        int position = player.getCurrentPosition();
                        if (duration > 0) VoiceProgressHud.notifyPlayback(position, duration, true);
                        MAIN.postDelayed(this, 200);
                    } else {
                        VoiceProgressHud.notifyPlayback(0, 0, false);
                    }
                } catch (Exception ignored) {
                    VoiceProgressHud.notifyPlayback(0, 0, false);
                }
            }
        });
    }

    private void stopCurrent() {
        VoiceProgressHud.notifyPlayback(0, 0, false);
        MediaPlayer player = current;
        current = null;
        if (player != null) {
            try {
                player.stop();
                player.release();
            } catch (Exception ignored) { }
        }
    }

    public void stop() {
        synchronized (queue) {
            queue.clear();
        }
        SherpaTts.get(context).stop();
        MAIN.post(this::stopCurrent);
    }

    public void shutdown() {
        stopped = true;
        stop();
        SherpaTts.get(context).shutdown();
        synchronized (queue) {
            queue.clear();
        }
    }

    private static byte[] readBytes(InputStream in) throws Exception {
        if (in == null) return new byte[0];
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        byte[] buffer = new byte[8192];
        int read;
        while ((read = in.read(buffer)) != -1) out.write(buffer, 0, read);
        return out.toByteArray();
    }

    private static String readAll(InputStream in) {
        try {
            return new String(readBytes(in), StandardCharsets.UTF_8);
        } catch (Exception e) {
            return "";
        }
    }
}

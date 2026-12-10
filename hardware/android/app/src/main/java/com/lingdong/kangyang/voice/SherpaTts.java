package com.lingdong.kangyang.voice;

import android.content.Context;
import android.media.AudioAttributes;
import android.media.AudioFormat;
import android.media.AudioManager;
import android.media.AudioTrack;
import android.util.Log;

import com.k2fsa.sherpa.onnx.GeneratedAudio;
import com.k2fsa.sherpa.onnx.OfflineTts;
import com.k2fsa.sherpa.onnx.OfflineTtsConfig;
import com.k2fsa.sherpa.onnx.OfflineTtsModelConfig;
import com.k2fsa.sherpa.onnx.OfflineTtsVitsModelConfig;

import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;

/**
 * 本地离线中文 TTS：sherpa-onnx + VITS（vits-zh-hf-fanchen-C）。
 *
 * <p>目标：不依赖腾讯云 TTS，不产生按次费用；作为语音回复首选引擎，
 * 模型/初始化失败时由调用方回退云端 TTS。</p>
 *
 * <p>模型文件放在 assets/sherpa-tts，首次使用复制到 filesDir（sherpa-onnx
 * 需要真实文件路径，不能直接读 assets）。</p>
 */
public final class SherpaTts {
    private static final String TAG = "SherpaTts";
    private static final String ASSET_DIR = "sherpa-tts";
    private static final String[] FILES = {
            "vits-zh-hf-fanchen-C.onnx",
            "tokens.txt",
            "lexicon.txt",
            "phone.fst",
            "date.fst",
            "number.fst",
            "new_heteronym.fst",
    };
    private static final int SPEAKER_ID = 100;
    private static final float SPEED = 1.0f;
    public static final String[] PACK_FILES = FILES;

    private static SherpaTts instance;
    private static boolean disabled;

    private final Context context;
    private OfflineTts tts;
    private boolean initializing;
    private boolean ready;
    private volatile boolean stopped;
    private volatile AudioTrack currentTrack;

    private SherpaTts(Context context) {
        this.context = context.getApplicationContext();
    }

    public static synchronized SherpaTts get(Context context) {
        if (instance == null) {
            instance = new SherpaTts(context);
        }
        return instance;
    }

    /** 云端 TTS 失败/本地不可用时调用方可用 disabled 关闭本地引擎。 */
    public static synchronized void setDisabled(boolean value) {
        disabled = value;
    }

    public boolean isReady() {
        return ready;
    }

    /**
     * 同步合成并播放；返回 false 表示本地引擎不可用，调用方回退云端。
     * 必须在线程池/后台线程调用。
     */
    public boolean speakBlocking(String text) {
        if (disabled || text == null || text.trim().isEmpty()) return false;
        stopped = false;
        try {
            if (!ensureModel()) return false;
            long startMs = System.currentTimeMillis();
            GeneratedAudio audio = tts.generate(text.trim(), SPEAKER_ID, SPEED);
            if (audio == null || audio.getSamples() == null || audio.getSamples().length == 0) {
                Log.w(TAG, "generate returned empty");
                return false;
            }
            float seconds = audio.getSamples().length / (float) Math.max(1, audio.getSampleRate());
            Log.i(TAG, "generated samples=" + audio.getSamples().length
                    + " sampleRate=" + audio.getSampleRate()
                    + " audioSec=" + String.format(java.util.Locale.US, "%.2f", seconds)
                    + " synthMs=" + (System.currentTimeMillis() - startMs));
            playBlocking(audio.getSamples(), audio.getSampleRate());
            Log.i(TAG, "played textLen=" + text.trim().length());
            return true;
        } catch (Throwable e) {
            Log.w(TAG, "speak failed: " + e.getMessage());
            return false;
        }
    }

    public void stop() {
        stopped = true;
        AudioTrack track = currentTrack;
        if (track != null) {
            try {
                track.pause();
                track.flush();
            } catch (Throwable ignored) {
            }
            try {
                track.release();
            } catch (Throwable ignored) {
            }
            currentTrack = null;
        }
    }

    public synchronized void shutdown() {
        stop();
        if (tts != null) {
            try {
                tts.release();
            } catch (Throwable ignored) {
            }
            tts = null;
        }
        ready = false;
    }

    private synchronized boolean ensureModel() {
        if (ready && tts != null) return true;
        if (initializing) {
            // 另一个线程正在初始化，等待完成
            long deadline = System.currentTimeMillis() + 30000L;
            while (initializing && System.currentTimeMillis() < deadline) {
                try {
                    Thread.sleep(100L);
                } catch (InterruptedException ignored) {
                    Thread.currentThread().interrupt();
                    return false;
                }
            }
            return ready && tts != null;
        }
        initializing = true;
        try {
            File dir = new File(context.getFilesDir(), ASSET_DIR);
            if (!dir.exists()) dir.mkdirs();
            for (String name : FILES) {
                File target = new File(dir, name);
                if (target.exists() && target.length() > 0) continue;
                File temp = new File(dir, name + ".tmp");
                try (InputStream in = context.getAssets().open(ASSET_DIR + "/" + name);
                     OutputStream out = new FileOutputStream(temp)) {
                    byte[] buffer = new byte[256 * 1024];
                    int read;
                    while ((read = in.read(buffer)) > 0) {
                        out.write(buffer, 0, read);
                    }
                } catch (Throwable missingAsset) {
                    Log.w(TAG, "offline pack missing " + name + " (download it in 我的-语音机器人)");
                    return false;
                }
                if (!temp.renameTo(target)) {
                    temp.delete();
                }
            }
            OfflineTtsVitsModelConfig vits = OfflineTtsVitsModelConfig.builder()
                    .setModel(new File(dir, FILES[0]).getAbsolutePath())
                    .setTokens(new File(dir, "tokens.txt").getAbsolutePath())
                    .setLexicon(new File(dir, "lexicon.txt").getAbsolutePath())
                    .build();
            OfflineTtsModelConfig model = OfflineTtsModelConfig.builder()
                    .setVits(vits)
                    .setNumThreads(2)
                    .setDebug(false)
                    .build();
            String ruleFsts = new File(dir, "phone.fst").getAbsolutePath() + ","
                    + new File(dir, "date.fst").getAbsolutePath() + ","
                    + new File(dir, "number.fst").getAbsolutePath();
            OfflineTtsConfig config = OfflineTtsConfig.builder()
                    .setModel(model)
                    .setRuleFsts(ruleFsts)
                    .setMaxNumSentences(2)
                    .build();
            tts = new OfflineTts(config);
            ready = true;
            Log.i(TAG, "local VITS TTS ready, speakers=" + tts.getNumSpeakers()
                    + " sampleRate=" + tts.getSampleRate());
            return true;
        } catch (Throwable e) {
            Log.w(TAG, "init failed: " + e.getMessage());
            ready = false;
            tts = null;
            return false;
        } finally {
            initializing = false;
        }
    }

    private void playBlocking(float[] samples, int sampleRate) throws Exception {
        if (samples == null || samples.length == 0 || sampleRate <= 0) return;
        short[] pcm = new short[samples.length];
        for (int i = 0; i < samples.length; i++) {
            float value = Math.max(-1f, Math.min(1f, samples[i]));
            pcm[i] = (short) Math.round(value * 32767f);
        }
        int bytes = pcm.length * 2;
        AudioTrack track = new AudioTrack.Builder()
                .setAudioAttributes(new AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ASSISTANT)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                        .build())
                .setAudioFormat(new AudioFormat.Builder()
                        .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                        .setSampleRate(sampleRate)
                        .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                        .build())
                .setBufferSizeInBytes(Math.max(bytes, 4096))
                .setTransferMode(AudioTrack.MODE_STATIC)
                .build();
        currentTrack = track;
        try {
            track.write(pcm, 0, pcm.length);
            track.play();
            long durationMs = (long) (pcm.length * 1000L / Math.max(1, sampleRate));
            long deadline = System.currentTimeMillis() + durationMs + 2000L;
            while (!stopped && System.currentTimeMillis() < deadline) {
                if (track.getPlaybackHeadPosition() >= pcm.length) break;
                Thread.sleep(20L);
            }
        } finally {
            try {
                track.stop();
            } catch (Throwable ignored) {
            }
            try {
                track.release();
            } catch (Throwable ignored) {
            }
            if (currentTrack == track) currentTrack = null;
        }
    }
}

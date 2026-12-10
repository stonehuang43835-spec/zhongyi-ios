package com.lingdong.kangyang.voice;

import android.annotation.SuppressLint;
import android.content.Context;
import android.media.AudioFormat;
import android.media.AudioRecord;
import android.media.MediaRecorder;
import android.media.audiofx.AcousticEchoCanceler;
import android.util.Log;

/** TTS 播放期间的插话检测：AEC + 短时能量，用户一开口立即回调停止播报。 */
public final class BargeInMonitor {
    private static final String TAG = "BargeIn";
    private static final int SAMPLE_RATE = 16000;
    // 只把持续、明显高于扬声器回声的能量判为用户插话，避免把助手自己的 TTS 尾音截断。
    private static final int THRESHOLD = 1800;
    private static final int START_GRACE_MS = 500;
    private static final int NEED_LOUD_WINDOWS = 6;

    private final Context context;
    private final ServerTts tts;
    private final Runnable onInterrupt;
    private volatile boolean running;
    private Thread thread;
    private AudioRecord record;
    private AcousticEchoCanceler aec;

    public BargeInMonitor(Context context, ServerTts tts, Runnable onInterrupt) {
        this.context = context.getApplicationContext();
        this.tts = tts;
        this.onInterrupt = onInterrupt;
    }

    public void start() {
        running = true;
        thread = new Thread(this::loop, "barge-in-monitor");
        thread.start();
    }

    public void stop() {
        running = false;
        Thread t = thread;
        thread = null;
        if (t != null && t != Thread.currentThread()) {
            try { t.join(600); } catch (InterruptedException ignored) {}
        }
        release();
    }

    @SuppressLint("MissingPermission")
    private void loop() {
        try {
            int min = AudioRecord.getMinBufferSize(SAMPLE_RATE,
                    AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT);
            int buffer = Math.max(min, SAMPLE_RATE * 2 / 5);
            int source = AcousticEchoCanceler.isAvailable()
                    ? MediaRecorder.AudioSource.VOICE_COMMUNICATION
                    : MediaRecorder.AudioSource.VOICE_RECOGNITION;
            record = new AudioRecord(source, SAMPLE_RATE,
                    AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, buffer);
            if (record.getState() != AudioRecord.STATE_INITIALIZED) {
                release();
                return;
            }
            boolean aecAvailable = AcousticEchoCanceler.isAvailable();
            Log.i(TAG, "barge-in aec=" + aecAvailable);
            if (AcousticEchoCanceler.isAvailable()) {
                try {
                    aec = AcousticEchoCanceler.create(record.getAudioSessionId());
                    if (aec != null) aec.setEnabled(true);
                } catch (Throwable ignored) {
                }
            }
            record.startRecording();
            // 忽略播放启动/回声残留；没有 AEC 时再额外多等 1 秒，避免误截断。
            sleep(START_GRACE_MS + (aecAvailable ? 0 : 1000));
            byte[] data = new byte[1600]; // 50ms
            int loud = 0;
            while (running && !Thread.currentThread().isInterrupted()) {
                // 不因 TTS 句间空档退出：流式回答在等下一句时用户仍可打断。
                int read = record.read(data, 0, data.length);
                if (read <= 0) {
                    sleep(30);
                    continue;
                }
                double rms = rms(data, read);
                if (rms > THRESHOLD) {
                    loud++;
                    if (loud >= NEED_LOUD_WINDOWS) {
                        Log.i(TAG, "barge-in detected rms=" + (int) rms + " aec=" + aecAvailable);
                        if (onInterrupt != null) onInterrupt.run();
                        break;
                    }
                } else {
                    loud = 0;
                }
            }
        } catch (Throwable e) {
            Log.w(TAG, "barge-in monitor: " + e.getMessage());
        } finally {
            release();
        }
    }

    private void release() {
        try {
            if (aec != null) { aec.setEnabled(false); aec.release(); }
        } catch (Throwable ignored) {}
        aec = null;
        try {
            if (record != null) {
                if (record.getRecordingState() == AudioRecord.RECORDSTATE_RECORDING) record.stop();
                record.release();
            }
        } catch (Throwable ignored) {}
        record = null;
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

    private static void sleep(long ms) {
        try { Thread.sleep(ms); } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
        }
    }
}

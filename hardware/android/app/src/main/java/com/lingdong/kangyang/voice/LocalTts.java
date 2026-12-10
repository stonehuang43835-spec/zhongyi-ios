package com.lingdong.kangyang.voice;

import android.content.Context;
import android.os.Handler;
import android.os.Looper;
import android.speech.tts.TextToSpeech;

import java.util.ArrayDeque;
import java.util.Locale;
import java.util.Queue;

/** Android 本地 TTS：优先内置 sherpa-onnx VITS，失败回退系统 TTS，逐句队列。 */
public class LocalTts {
    private static final Handler MAIN = new Handler(Looper.getMainLooper());
    private TextToSpeech tts;
    private boolean ready = false;
    private Context context;
    private final Queue<String> queue = new ArrayDeque<>();

    public void init(Context context, Runnable onReady, StringCallback onError) {
        this.context = context.getApplicationContext();
        tts = new TextToSpeech(context.getApplicationContext(), status -> {
            if (status != TextToSpeech.SUCCESS) {
                if (onError != null) onError.onText("Local TTS initialization failed");
                return;
            }
            String language = new SessionStore(context).language();
            Locale locale = Locale.forLanguageTag(language);
            if (locale.getLanguage().isEmpty()) locale = Locale.SIMPLIFIED_CHINESE;
            int result = tts.setLanguage(locale);
            if (result == TextToSpeech.LANG_MISSING_DATA || result == TextToSpeech.LANG_NOT_SUPPORTED) {
                // 回退：先用英语，再尝试中文；仍失败则交给上层提示。
                result = tts.setLanguage(Locale.ENGLISH);
                if (result == TextToSpeech.LANG_MISSING_DATA || result == TextToSpeech.LANG_NOT_SUPPORTED) {
                    result = tts.setLanguage(Locale.SIMPLIFIED_CHINESE);
                }
                if (result == TextToSpeech.LANG_MISSING_DATA || result == TextToSpeech.LANG_NOT_SUPPORTED) {
                    if (onError != null) onError.onText("No offline voice pack for " + language);
                    return;
                }
            }
            tts.setSpeechRate(0.95f);
            tts.setPitch(1.0f);
            ready = true;
            while (!queue.isEmpty()) speakNow(queue.poll());
            if (onReady != null) onReady.run();
        });
    }

    public void speak(String text) {
        if (text == null || text.trim().isEmpty()) return;
        if (!ready) {
            queue.add(text.trim());
            return;
        }
        speakNow(text.trim());
    }

    private void speakNow(String text) {
        // 首选内置离线 VITS（无云端费用）；本地不可用时回退系统 TTS。
        final Context appContext = context != null ? context.getApplicationContext() : null;
        new Thread(() -> {
            if (appContext != null && SherpaTts.get(appContext).speakBlocking(text)) {
                return;
            }
            MAIN.post(() -> {
                if (tts != null) {
                    tts.speak(text, TextToSpeech.QUEUE_ADD, null, "robot-" + System.currentTimeMillis());
                }
            });
        }, "local-tts-speak").start();
    }

    public void stop() {
        queue.clear();
        if (context != null) SherpaTts.get(context).stop();
        if (tts != null) tts.stop();
    }

    public void shutdown() {
        queue.clear();
        if (context != null) SherpaTts.get(context).stop();
        if (tts != null) {
            tts.stop();
            tts.shutdown();
            tts = null;
        }
    }

    public interface StringCallback {
        void onText(String text);
    }
}
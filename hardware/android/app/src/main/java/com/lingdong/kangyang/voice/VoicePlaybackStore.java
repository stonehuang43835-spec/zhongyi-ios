package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;

import java.util.function.Consumer;

/**
 * 全局语音播放开关。
 *
 * <p>60 岁及以上默认开，60 岁以下默认关；用户手动切换后以手动值为准。
 * 语音播放页面只在右上角放一个开关，所有 TTS 播放统一读这里，避免各页各存一份。</p>
 */
public final class VoicePlaybackStore {
    private static final String PREF = "voice_playback";
    private static final String KEY_ENABLED = "enabled";
    private static final String KEY_AGE = "age";
    private static final Object LOCK = new Object();
    private static boolean loadingAge;

    private VoicePlaybackStore() {
    }

    private static SharedPreferences prefs(Context context) {
        return context.getApplicationContext()
                .getSharedPreferences(PREF, Context.MODE_PRIVATE);
    }

    /** 当前是否允许播放语音；没有手动值也没有年龄时按“关”处理，避免误播。 */
    public static boolean isEnabled(Context context) {
        if (context == null) return false;
        SharedPreferences p = prefs(context);
        if (p.contains(KEY_ENABLED)) return p.getBoolean(KEY_ENABLED, false);
        return p.getInt(KEY_AGE, 0) >= 60;
    }

    public static void setEnabled(Context context, boolean enabled) {
        if (context == null) return;
        prefs(context).edit().putBoolean(KEY_ENABLED, enabled).apply();
    }

    public static boolean hasExplicitChoice(Context context) {
        return context != null && prefs(context).contains(KEY_ENABLED);
    }

    /** 档案年龄就绪后写入默认值；已手动切换过则不覆盖。 */
    public static void ensureDefault(Context context, int age) {
        if (context == null || age <= 0) return;
        SharedPreferences p = prefs(context);
        SharedPreferences.Editor editor = p.edit().putInt(KEY_AGE, age);
        if (!p.contains(KEY_ENABLED)) {
            editor.putBoolean(KEY_ENABLED, age >= 60);
        }
        editor.apply();
    }

    /**
     * 页面首次打开时异步补一次年龄默认值（离线/接口失败保持当前值）。
     * 已有手动选择或已知年龄时不重复请求。
     */
    public static void ensureDefaultFromProfile(Context context, Consumer<Boolean> callback) {
        if (context == null) return;
        if (hasExplicitChoice(context)) {
            if (callback != null) callback.accept(isEnabled(context));
            return;
        }
        synchronized (LOCK) {
            if (loadingAge) {
                if (callback != null) callback.accept(isEnabled(context));
                return;
            }
            loadingAge = true;
        }
        HealthContext.load(context, ctx -> {
            ensureDefault(context, ctx.age);
            synchronized (LOCK) {
                loadingAge = false;
            }
            if (callback != null) callback.accept(isEnabled(context));
        });
    }
}

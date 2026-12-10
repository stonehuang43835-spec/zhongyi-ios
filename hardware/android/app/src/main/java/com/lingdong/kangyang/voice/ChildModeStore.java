package com.lingdong.kangyang.voice;

import android.content.Context;

/**
 * S9 儿童模式（轻量版）：给家里小朋友用的界面。
 *
 * v1 只做“称呼 + 语气”层：首页问候改成“小朋友，…”，其它页面数据口径、安全提示不变；
 * 后续再按需隐藏老人家功能（外出定位/SOS 等暂不隐藏，避免误以为功能丢失）。
 */
public final class ChildModeStore {
    private static final String PREFS = "child_mode";
    private static final String KEY_ENABLED = "enabled";

    private ChildModeStore() {
    }

    public static boolean isEnabled(Context context) {
        if (context == null) return false;
        try {
            return context.getApplicationContext()
                    .getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                    .getBoolean(KEY_ENABLED, false);
        } catch (Throwable ignored) {
            return false;
        }
    }

    public static void setEnabled(Context context, boolean enabled) {
        if (context == null) return;
        try {
            context.getApplicationContext()
                    .getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                    .edit().putBoolean(KEY_ENABLED, enabled).apply();
        } catch (Throwable ignored) {
        }
    }

    public static String prefix(Context context) {
        return isEnabled(context) ? "小朋友，" : "";
    }
}

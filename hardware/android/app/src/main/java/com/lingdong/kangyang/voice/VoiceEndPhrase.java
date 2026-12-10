package com.lingdong.kangyang.voice;

import android.content.Context;

/** 统一结束语判定：默认“本轮结束”，并读取账号自定义结束语。 */
public final class VoiceEndPhrase {
    private VoiceEndPhrase() {
    }

    public static boolean matches(Context context, String raw) {
        if (raw == null) return false;
        String text = raw.replaceAll("[\\s，,。.!！?？、]", "");
        if (text.isEmpty()) return false;
        try {
            String custom = WakePhraseStore.end(context);
            String normalized = custom == null ? "" : custom.replaceAll("[\\s，,。.!！?？、]", "");
            if (normalized.length() >= 2 && text.contains(normalized)) return true;
        } catch (Throwable ignored) {
        }
        return text.equals("结束") || text.equals("本轮结束") || text.contains("本轮结束")
                || text.contains("结束对话") || text.contains("对话结束")
                || text.contains("退下") || text.contains("退出小安")
                || text.contains("别说了") || text.contains("不说了") || text.contains("安静") || text.contains("先这样")
                || text.contains("不用了") || text.contains("没事了") || text.contains("小安再见")
                || text.equals("再见") || text.equals("拜拜") || text.contains("停止");
    }
}

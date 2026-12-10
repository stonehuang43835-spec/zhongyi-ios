package com.lingdong.kangyang.voice;

/** 只允许“语音停止唤醒”；绝不允许语音重新开启（服务停止后麦克风不再监听）。 */
public final class VoiceStopPhrase {
    private VoiceStopPhrase() {
    }

    public static boolean matches(String text) {
        if (text == null) return false;
        String n = text.replaceAll("[\\s，,。.!！?？、]", "");
        return n.contains("停止唤醒") || n.contains("关闭唤醒") || n.contains("关掉唤醒")
                || n.contains("停止监听") || n.contains("停止聆听")
                || n.contains("别听了") || n.contains("不要听了")
                || n.contains("停止小安");
    }
}

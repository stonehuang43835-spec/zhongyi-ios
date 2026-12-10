package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;

/** 语音机器人音色：本地只保存一个音色 ID，云端 TTS/本地播报共用，杜绝男女声混用。 */
public final class VoiceRobotStore {
    public static final String DEFAULT_VOICE_ID = "101002";
    private static final String PREFS = "voice_robot";
    private static final String KEY_VOICE_ID = "voice_id";
    private static final String KEY_OFFLINE = "offline_engine";
    private static final String KEY_REMINDER_VOICE = "reminder_voice_enabled";

    public static final String[][] PRESETS = new String[][]{
            {"101001", "小安·温柔女声", "女", "中年", "温和、清晰"},
            {"101002", "小安·亲切女声", "女", "青年", "亲切、轻快"},
            {"101003", "小安·知性女声", "女", "中年", "沉稳、知性"},
            {"101005", "小安·成熟女声", "女", "长辈", "从容、舒缓"},
            {"101004", "小安·沉稳男声", "男", "中年", "沉稳、可靠"},
            {"101006", "小安·青年男声", "男", "青年", "清朗、自然"},
            {"101007", "小安·醇厚男声", "男", "中年", "醇厚、亲切"},
            {"101009", "小安·长辈男声", "男", "长辈", "稳重、慢节奏"}
    };

    private VoiceRobotStore() {
    }

    private static SharedPreferences prefs(Context context) {
        return context.getApplicationContext().getSharedPreferences(PREFS, Context.MODE_PRIVATE);
    }

    public static String voiceId(Context context) {
        String value = prefs(context).getString(KEY_VOICE_ID, DEFAULT_VOICE_ID);
        return isKnown(value) ? value : DEFAULT_VOICE_ID;
    }

    public static void setVoiceId(Context context, String voiceId) {
        if (!isKnown(voiceId)) return;
        prefs(context).edit().putString(KEY_VOICE_ID, voiceId).apply();
    }

    /** 提醒到点语音播报开关（默认开启；关闭后只发通知不播报）。 */
    public static boolean reminderVoiceEnabled(Context context) {
        return prefs(context).getBoolean(KEY_REMINDER_VOICE, true);
    }

    public static void setReminderVoiceEnabled(Context context, boolean value) {
        prefs(context).edit().putBoolean(KEY_REMINDER_VOICE, value).apply();
    }

    public static boolean isOffline(Context context) {
        return prefs(context).getBoolean(KEY_OFFLINE, false);
    }

    public static void setOffline(Context context, boolean value) {
        prefs(context).edit().putBoolean(KEY_OFFLINE, value).apply();
    }

    public static boolean isKnown(String voiceId) {
        for (String[] item : PRESETS) {
            if (item[0].equals(voiceId)) return true;
        }
        return false;
    }

    public static String[] preset(String voiceId) {
        for (String[] item : PRESETS) {
            if (item[0].equals(voiceId)) return item;
        }
        return PRESETS[0];
    }

    public static String label(Context context, String voiceId) {
        String[] item = preset(voiceId);
        return item[1] + " · " + item[2] + " · " + item[3];
    }
}

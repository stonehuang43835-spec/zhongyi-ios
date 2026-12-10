package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;

import org.json.JSONArray;
import org.json.JSONObject;

import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

/** 本机语音记录（task-97）：转写文本/时间/意图/状态，支持撤销与存档提示；仅当前账号可见。 */
public final class VoiceUtteranceStore {
    private static final String PREF = "voice_utterances_local";

    private VoiceUtteranceStore() {
    }

    private static SharedPreferences prefs(Context context) {
        String member = new SessionStore(context).memberId();
        return context.getApplicationContext()
                .getSharedPreferences(PREF + "_" + (member == null ? "" : member), Context.MODE_PRIVATE);
    }

    private static String nowText() {
        return new SimpleDateFormat("MM-dd HH:mm", Locale.getDefault()).format(new Date());
    }

    /** 保存一条转写记录，返回本机 id。 */
    public static String save(Context context, String transcript, String intent, String utteranceId) {
        try {
            JSONArray list = list(context);
            JSONObject item = new JSONObject();
            String id = "local_" + System.currentTimeMillis();
            item.put("id", id);
            item.put("utterance_id", utteranceId == null ? "" : utteranceId);
            item.put("text", transcript);
            item.put("intent", intent == null ? "" : intent);
            item.put("time", nowText());
            item.put("status", "processed");
            list.put(item);
            prefs(context).edit().putString("items", list.toString()).apply();
            return id;
        } catch (Exception e) {
            return "";
        }
    }

    public static JSONArray list(Context context) {
        try {
            String raw = prefs(context).getString("items", "[]");
            return new JSONArray(raw == null ? "[]" : raw);
        } catch (Exception e) {
            return new JSONArray();
        }
    }

    public static JSONObject latest(Context context) {
        JSONArray list = list(context);
        return list.optJSONObject(list.length() - 1);
    }

    public static void markUndone(Context context, String localId) {
        try {
            JSONArray list = list(context);
            for (int i = 0; i < list.length(); i++) {
                JSONObject item = list.optJSONObject(i);
                if (item != null && localId.equals(item.optString("id", ""))) {
                    item.put("status", "undone");
                }
            }
            prefs(context).edit().putString("items", list.toString()).apply();
        } catch (Exception ignored) {
        }
    }

    public static void markArchived(Context context, String localId) {
        try {
            JSONArray list = list(context);
            for (int i = 0; i < list.length(); i++) {
                JSONObject item = list.optJSONObject(i);
                if (item != null && localId.equals(item.optString("id", ""))) {
                    item.put("status", "archived");
                }
            }
            prefs(context).edit().putString("items", list.toString()).apply();
        } catch (Exception ignored) {
        }
    }
}

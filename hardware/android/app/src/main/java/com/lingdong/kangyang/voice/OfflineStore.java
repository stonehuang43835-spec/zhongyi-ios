package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;
import android.util.Base64;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.File;
import java.io.FileOutputStream;

/** 离线包缓存：文本 JSON + TTS mp3 文件（断网播报）。 */
public class OfflineStore {
    private static final String PREF = "voice_robot_offline";
    private static final String KEY_PACK = "pack_json";
    private static final String KEY_TIME = "pack_time";
    private final SharedPreferences prefs;
    private final File audioDir;

    public OfflineStore(Context context) {
        prefs = context.getApplicationContext().getSharedPreferences(PREF, Context.MODE_PRIVATE);
        audioDir = new File(context.getApplicationContext().getFilesDir(), "offline_audio");
        if (!audioDir.exists()) audioDir.mkdirs();
    }

    public void savePack(JSONObject pack) {
        prefs.edit().putString(KEY_PACK, pack.toString()).putLong(KEY_TIME, System.currentTimeMillis()).apply();
        JSONArray audios = pack.optJSONArray("audios");
        if (audios == null) return;
        for (int i = 0; i < audios.length(); i++) {
            JSONObject item = audios.optJSONObject(i);
            if (item == null) continue;
            String base64 = item.optString("audio_base64", "");
            String key = item.optString("key", "audio_" + i).replaceAll("[^a-zA-Z0-9_-]", "_");
            if (base64.isEmpty()) continue;
            try (FileOutputStream out = new FileOutputStream(new File(audioDir, key + ".mp3"))) {
                out.write(Base64.decode(base64, Base64.DEFAULT));
            } catch (Exception ignored) {
            }
        }
    }

    public JSONObject loadPack() {
        String raw = prefs.getString(KEY_PACK, "");
        if (raw == null || raw.isEmpty()) return null;
        try {
            return new JSONObject(raw);
        } catch (Exception e) {
            return null;
        }
    }

    public long lastSyncTime() {
        return prefs.getLong(KEY_TIME, 0L);
    }

    public File audioFile(String key) {
        String safe = key.replaceAll("[^a-zA-Z0-9_-]", "_");
        return new File(audioDir, safe + ".mp3");
    }
}
package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;

import org.json.JSONObject;

import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Iterator;
import java.util.Locale;

/**
 * Health Connect 睡眠分期缓存（华为运动健康/三星健康等写入 Health Connect 的分期）。
 *
 * <p>IZ18 的分期来自 Veepoo PPG 算法，与华为手表不是同源；当系统 Health Connect 有
 * 深睡/浅睡/REM/清醒分钟数时，睡眠详情优先展示这部分，并明确标注来源。没有 HC 分期时
 * 仍回退 IZ18，不改变原有数据。</p>
 */
public final class SleepStageStore {
    private static final String PREFS = "sleep_stage_source";
    private static final int KEEP_DAYS = 14;

    private final SharedPreferences prefs;

    public SleepStageStore(Context context) {
        prefs = context.getApplicationContext().getSharedPreferences(PREFS, Context.MODE_PRIVATE);
    }

    public synchronized void save(String date, int deep, int light, int rem, int awake, long at) {
        if (date == null || date.isEmpty() || (deep <= 0 && light <= 0 && rem <= 0)) return;
        try {
            JSONObject value = new JSONObject()
                    .put("date", date)
                    .put("deep", Math.max(0, deep))
                    .put("light", Math.max(0, light))
                    .put("rem", Math.max(0, rem))
                    .put("awake", Math.max(0, awake))
                    .put("at", at);
            prefs.edit().putString(date, value.toString()).apply();
            prune();
        } catch (Exception ignored) {
        }
    }

    /** 最近一条 HC 分期；超过 3 天视为过期，避免拿旧数据覆盖今晚的 IZ18。 */
    public synchronized JSONObject latest() {
        String bestDate = null;
        String bestRaw = null;
        long bestAt = 0;
        for (String key : prefs.getAll().keySet()) {
            String raw = prefs.getString(key, null);
            if (raw == null) continue;
            try {
                JSONObject value = new JSONObject(raw);
                long at = value.optLong("at", 0);
                if (at > bestAt) {
                    bestAt = at;
                    bestDate = key;
                    bestRaw = raw;
                }
            } catch (Exception ignored) {
            }
        }
        if (bestRaw == null) return null;
        if (System.currentTimeMillis() - bestAt > 3L * 24 * 60 * 60 * 1000) return null;
        try {
            return new JSONObject(bestRaw).put("date", bestDate);
        } catch (Exception ignored) {
            return null;
        }
    }

    private void prune() {
        try {
            long cutoff = System.currentTimeMillis() - KEEP_DAYS * 24L * 60 * 60 * 1000;
            SharedPreferences.Editor editor = prefs.edit();
            for (String key : prefs.getAll().keySet()) {
                String raw = prefs.getString(key, null);
                if (raw == null) continue;
                JSONObject value = new JSONObject(raw);
                if (value.optLong("at", 0) < cutoff) editor.remove(key);
            }
            editor.apply();
        } catch (Exception ignored) {
        }
    }

    public static String today() {
        return new SimpleDateFormat("yyyy-MM-dd", Locale.CHINA).format(new Date());
    }
}

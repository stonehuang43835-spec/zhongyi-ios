package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;

import org.json.JSONObject;

import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

/**
 * 首页康养准则本地缓存（task-40）：按「slot+date」保存，并记录 valid_until / next_update_at。
 *
 * <p>页面先用缓存渲染，再按是否过期决定后台刷新；跨 2 小时边界后自动重拉。</p>
 */
public final class DailyGuidanceCache {
    private static final String PREF = "daily_guidance_cache";

    private DailyGuidanceCache() {
    }

    private static final int CACHE_SCHEMA = 3;

    private static SharedPreferences prefs(Context context) {
        SharedPreferences preferences = context.getApplicationContext()
                .getSharedPreferences(PREF, Context.MODE_PRIVATE);
        int appVersion = 0;
        try {
            appVersion = context.getPackageManager().getPackageInfo(context.getPackageName(), 0).versionCode;
        } catch (Throwable ignored) {
        }
        if (preferences.getInt("cache_schema", 0) != CACHE_SCHEMA
                || preferences.getInt("cache_app_version", 0) != appVersion) {
            // 旧版本缓存可能包含原始字段/旧的三餐文案，升级后强制失效，避免继续显示不合格内容。
            preferences.edit().clear()
                    .putInt("cache_schema", CACHE_SCHEMA)
                    .putInt("cache_app_version", appVersion)
                    .apply();
        }
        return preferences;
    }

    public static String today() {
        return new SimpleDateFormat("yyyy-MM-dd", Locale.CHINA).format(new Date());
    }

    public static JSONObject get(Context context, String memberId) {
        if (memberId == null || memberId.isEmpty()) return null;
        try {
            String raw = prefs(context).getString("data_" + memberId, "");
            if (!raw.isEmpty()) {
                JSONObject cached = new JSONObject(raw);
                // 旧安装只有 prefs 缓存：首次读取时补写 SQLite ai_data 表。
                if (LocalDataDb.get(context).getAiData(memberId, "daily_guidance") == null) {
                    if (!cached.has("saved_at")) {
                        cached.put("saved_at", prefs(context).getLong("saved_at_" + memberId, 0L));
                    }
                    LocalDataDb.get(context).putAiData(memberId, "daily_guidance", cached,
                            System.currentTimeMillis());
                }
                return cached;
            }
        } catch (Exception ignored) {
        }
        // 数据库表兜底：清 prefs/换进程后仍然先显示最近一次方案，不闪白板。
        return LocalDataDb.get(context).getAiData(memberId, "daily_guidance");
    }

    /** 跨时段/日期时主动失效，避免继续渲染上一时段内容。 */
    public static void invalidate(Context context, String memberId) {
        if (context == null || memberId == null || memberId.isEmpty()) return;
        prefs(context).edit()
                .remove("data_" + memberId)
                .remove("date_" + memberId)
                .remove("slot_" + memberId)
                .remove("valid_until_" + memberId)
                .remove("next_update_" + memberId)
                .remove("saved_at_" + memberId)
                .apply();
    }

    /** 保存最近一次成功响应；slot/valid_until 优先取响应字段，缺失按本地 2 小时段计算。 */
    public static void save(Context context, String memberId, JSONObject data) {
        if (context == null || memberId == null || memberId.isEmpty() || data == null) return;
        try {
            JSONObject copy = new JSONObject(data.toString());
            JSONObject slot = copy.optJSONObject("slot");
            int slotIndex = slot == null ? GuidanceSlot.indexNow() : slot.optInt("index", GuidanceSlot.indexNow());
            long now = System.currentTimeMillis();
            long validUntil = WearableFreshness.toMillis(copy.optString("valid_until", ""));
            if (validUntil <= 0) validUntil = GuidanceSlot.validUntil(slotIndex, now);
            long nextUpdate = WearableFreshness.toMillis(copy.optString("next_update_at", ""));
            copy.put("date", today());
            copy.put("slot_index", slotIndex);
            SharedPreferences.Editor editor = prefs(context).edit()
                    .putString("data_" + memberId, copy.toString())
                    .putString("date_" + memberId, today())
                    .putInt("slot_" + memberId, slotIndex)
                    .putLong("valid_until_" + memberId, validUntil)
                    .putLong("next_update_" + memberId, nextUpdate > 0 ? nextUpdate : validUntil)
                    .putLong("saved_at_" + memberId, now);
            editor.apply();
            LocalDataDb.get(context).putAiData(memberId, "daily_guidance", copy, now);
        } catch (Exception ignored) {
        }
    }

    public static long savedAt(Context context, String memberId) {
        long prefsAt = prefs(context).getLong("saved_at_" + memberId, 0L);
        if (prefsAt > 0) return prefsAt;
        JSONObject db = LocalDataDb.get(context).getAiData(memberId, "daily_guidance");
        return db == null ? 0L : db.optLong("saved_at", 0L);
    }

    public static long validUntil(Context context, String memberId) {
        return prefs(context).getLong("valid_until_" + memberId, 0L);
    }

    public static long nextUpdateAt(Context context, String memberId) {
        long value = prefs(context).getLong("next_update_" + memberId, 0L);
        return value > 0 ? value : validUntil(context, memberId);
    }

    public static int cachedSlot(Context context, String memberId) {
        return prefs(context).getInt("slot_" + memberId, -1);
    }

    /** 是否仍属于今天的当前时段且未过期（不需要后台刷新）。 */
    public static boolean isValidForCurrentSlot(Context context, String memberId) {
        if (context == null || memberId == null || memberId.isEmpty()) return false;
        String date = prefs(context).getString("date_" + memberId, "");
        if (!today().equals(date)) return false;
        if (cachedSlot(context, memberId) != GuidanceSlot.indexNow()) return false;
        long validUntil = validUntil(context, memberId);
        return validUntil > System.currentTimeMillis();
    }

    /** 是否仍属于今天（用于「已保留最近建议」提示判断）。 */
    public static boolean isToday(Context context, String memberId) {
        return today().equals(prefs(context).getString("date_" + memberId, ""));
    }
}

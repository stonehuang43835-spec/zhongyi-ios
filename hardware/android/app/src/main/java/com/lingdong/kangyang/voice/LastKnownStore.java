package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;

import org.json.JSONObject;

import java.util.HashMap;
import java.util.Iterator;
import java.util.Map;

/**
 * 最近一次成功响应的本地缓存（task-25）：页面打开先渲染历史数据，再后台刷新；
 * 刷新失败时保留旧数据，不出现“待同步/正在解析/空列表”空态。
 *
 * <p>只缓存服务端成功返回的 JSON（快照），不做业务加工；同一 key 后写覆盖先写。
 * 内存缓存避免重复 JSON 解析；SharedPreferences 保证冷启动可用。</p>
 */
public final class LastKnownStore {
    private static final String TAG = "LastKnownStore";
    private static final String PREFS = "last_known_snapshots";
    private static final Map<String, JSONObject> MEMORY = new HashMap<>();

    private LastKnownStore() {
    }

    /** 组合缓存 key：路径 + 成员/参数，避免不同成员/周期互相覆盖。 */
    public static String key(String path, String... parts) {
        StringBuilder builder = new StringBuilder(path == null ? "" : path);
        if (parts != null) {
            for (String part : parts) {
                builder.append('|').append(part == null ? "" : part);
            }
        }
        return builder.toString();
    }

    public static synchronized JSONObject get(Context context, String key) {
        if (key == null || key.isEmpty()) return null;
        JSONObject memory = MEMORY.get(key);
        if (memory != null) return memory;
        try {
            SharedPreferences prefs = prefs(context);
            String raw = prefs.getString(key, null);
            if (raw == null || raw.trim().isEmpty()) return null;
            JSONObject data = new JSONObject(raw);
            MEMORY.put(key, data);
            android.util.Log.i(TAG, "hit " + key);
            return data;
        } catch (Throwable e) {
            android.util.Log.w(TAG, "get " + key + " fail: " + e.getMessage());
            return null;
        }
    }

    /** 保存最近一次成功响应；data 为空时忽略。 */
    public static synchronized void put(Context context, String key, JSONObject data) {
        if (context == null || key == null || key.isEmpty() || data == null) return;
        MEMORY.put(key, data);
        android.util.Log.i(TAG, "save " + key + " bytes=" + data.toString().length());
        try {
            prefs(context).edit()
                    .putString(key, data.toString())
                    .putLong(key + "|at", System.currentTimeMillis())
                    .apply();
        } catch (Throwable e) {
            android.util.Log.w(TAG, "put " + key + " fail: " + e.getMessage());
        }
    }

    /** 最近一次保存时间（本地毫秒）；无缓存返回 0。 */
    public static long savedAt(Context context, String key) {
        if (context == null || key == null || key.isEmpty()) return 0L;
        try {
            return prefs(context).getLong(key + "|at", 0L);
        } catch (Throwable ignored) {
            return 0L;
        }
    }

    /** 设备数据同步后清掉与可穿戴/评分/档案相关的全部快照（task-30）。 */
    public static synchronized void invalidateWearable(Context context) {
        if (context == null) return;
        try {
            SharedPreferences prefs = prefs(context);
            java.util.List<String> remove = new java.util.ArrayList<>();
            for (String key : prefs.getAll().keySet()) {
                if (key.endsWith("|at")) continue;
                if (isWearableKey(key)) remove.add(key);
            }
            synchronized (MEMORY) {
                MEMORY.keySet().removeIf(LastKnownStore::isWearableKey);
            }
            SharedPreferences.Editor editor = prefs.edit();
            for (String key : remove) editor.remove(key).remove(key + "|at");
            editor.apply();
            android.util.Log.i(TAG, "invalidateWearable removed=" + remove.size());
        } catch (Throwable e) {
            android.util.Log.w(TAG, "invalidateWearable fail: " + e.getMessage());
        }
    }

    private static boolean isWearableKey(String key) {
        if (key == null) return false;
        return key.startsWith("home_metrics|") || key.startsWith("care_wearable|")
                || key.startsWith("health_overview|") || key.startsWith("archive|")
                || key.startsWith("member_detail|");
    }

    public static synchronized void clear(Context context, String key) {
        if (context == null || key == null) return;
        MEMORY.remove(key);
        try {
            prefs(context).edit().remove(key).remove(key + "|at").apply();
        } catch (Throwable ignored) {
        }
    }

    /** 缓存条目数量（诊断用）。 */
    public static synchronized int size(Context context) {
        try {
            return prefs(context).getAll().size();
        } catch (Throwable ignored) {
            return MEMORY.size();
        }
    }

    private static SharedPreferences prefs(Context context) {
        return context.getApplicationContext()
                .getSharedPreferences(PREFS, Context.MODE_PRIVATE);
    }

    /** 把 JSON 对象的全部 key 拼接（调试日志用，避免打印敏感内容）。 */
    public static String describe(JSONObject data) {
        if (data == null) return "null";
        StringBuilder builder = new StringBuilder("{");
        Iterator<String> keys = data.keys();
        while (keys.hasNext()) {
            String key = keys.next();
            if (builder.length() > 1) builder.append(',');
            builder.append(key);
        }
        return builder.append('}').toString();
    }
}

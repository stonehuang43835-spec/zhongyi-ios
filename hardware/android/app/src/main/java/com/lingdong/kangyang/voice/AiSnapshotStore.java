package com.lingdong.kangyang.voice;

import android.content.Context;

import org.json.JSONObject;

/**
 * AI/档案生成内容的统一快照规则：
 * 1) 生成成功先写入数据库表（LocalDataDb.ai_data）；
 * 2) 页面/登录先读最近一次快照立即展示，不显示白板/加载占位；
 * 3) 10 分钟内不重复刷新；超过 10 分钟才允许后台刷新，刷新失败保留旧快照。
 *
 * <p>新增任何 AI 生成卡片都必须走这里，不得只在内存里保留。</p>
 */
public final class AiSnapshotStore {
    public static final long MAX_AGE_MS = 10 * 60 * 1000L;

    private AiSnapshotStore() {
    }

    public static JSONObject load(Context context, String memberId, String kind) {
        if (context == null || memberId == null || memberId.isEmpty()
                || kind == null || kind.isEmpty()) return null;
        try {
            LocalDataDb db = LocalDataDb.get(context);
            JSONObject payload = db.getAiData(memberId, kind);
            if (payload == null) return null;
            if (!payload.has("saved_at")) {
                payload.put("saved_at", db.getAiDataUpdatedAt(memberId, kind));
            }
            return payload;
        } catch (Exception e) {
            return null;
        }
    }

    public static void save(Context context, String memberId, String kind, JSONObject payload) {
        if (context == null || memberId == null || memberId.isEmpty()
                || kind == null || kind.isEmpty() || payload == null) return;
        try {
            JSONObject copy = new JSONObject(payload.toString());
            copy.put("saved_at", System.currentTimeMillis());
            copy.put("member_id", memberId);
            LocalDataDb.get(context).putAiData(memberId, kind, copy, System.currentTimeMillis());
        } catch (Exception ignored) {
        }
    }

    public static long savedAt(JSONObject payload) {
        return payload == null ? 0L : payload.optLong("saved_at", 0L);
    }

    public static boolean isFresh(JSONObject payload) {
        long savedAt = savedAt(payload);
        return savedAt > 0 && System.currentTimeMillis() - savedAt < MAX_AGE_MS;
    }
}

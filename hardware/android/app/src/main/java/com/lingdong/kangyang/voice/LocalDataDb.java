package com.lingdong.kangyang.voice;

import android.content.ContentValues;
import android.content.Context;
import android.database.Cursor;
import android.database.sqlite.SQLiteDatabase;
import android.database.sqlite.SQLiteOpenHelper;

import org.json.JSONObject;

import java.util.Iterator;

/**
 * 本地数据表：健康数据/每日准则/AI 数据的最后一份快照。
 *
 * 规则：页面打开先读这里的最新记录立即展示；后台最多 10 分钟刷新一次，
 * 每次刷新成功都覆盖保存到表里；刷新失败不清空、不回顶。
 */
public final class LocalDataDb extends SQLiteOpenHelper {
    private static final String DB_NAME = "lingdong_local.db";
    private static final int DB_VERSION = 1;

    private static volatile LocalDataDb instance;

    public static LocalDataDb get(Context context) {
        if (instance == null) {
            synchronized (LocalDataDb.class) {
                if (instance == null) {
                    instance = new LocalDataDb(context.getApplicationContext());
                }
            }
        }
        return instance;
    }

    private LocalDataDb(Context context) {
        super(context, DB_NAME, null, DB_VERSION);
    }

    @Override public void onCreate(SQLiteDatabase db) {
        db.execSQL("CREATE TABLE IF NOT EXISTS health_snapshots (" +
                "member_id TEXT PRIMARY KEY," +
                "summary TEXT NOT NULL DEFAULT '{}'," +
                "metrics TEXT NOT NULL DEFAULT '{}'," +
                "updated_at INTEGER NOT NULL DEFAULT 0," +
                "fetched_at INTEGER NOT NULL DEFAULT 0)");
        db.execSQL("CREATE TABLE IF NOT EXISTS health_metrics (" +
                "member_id TEXT NOT NULL," +
                "metric_key TEXT NOT NULL," +
                "value_text TEXT," +
                "value REAL," +
                "unit TEXT," +
                "measured_at TEXT," +
                "latest_at TEXT," +
                "updated_at INTEGER NOT NULL DEFAULT 0," +
                "PRIMARY KEY(member_id, metric_key))");
        db.execSQL("CREATE TABLE IF NOT EXISTS daily_guidance (" +
                "member_id TEXT NOT NULL," +
                "slot_date TEXT NOT NULL," +
                "slot_index INTEGER NOT NULL," +
                "payload TEXT NOT NULL," +
                "generated_at INTEGER NOT NULL DEFAULT 0," +
                "PRIMARY KEY(member_id, slot_date, slot_index))");
        db.execSQL("CREATE TABLE IF NOT EXISTS ai_data (" +
                "member_id TEXT NOT NULL," +
                "kind TEXT NOT NULL," +
                "payload TEXT NOT NULL," +
                "updated_at INTEGER NOT NULL DEFAULT 0," +
                "PRIMARY KEY(member_id, kind))");
    }

    @Override public void onUpgrade(SQLiteDatabase db, int oldVersion, int newVersion) {
        // 只增不删；当前版本没有破坏性升级
    }

    /** 保存一次健康数据快照，并把各指标拆成 latest 记录。 */
    public synchronized void saveHealthSnapshot(String memberId, JSONObject summary,
                                                JSONObject metrics, long now) {
        if (memberId == null || memberId.isEmpty()) return;
        SQLiteDatabase db = getWritableDatabase();
        db.beginTransaction();
        try {
            ContentValues snap = new ContentValues();
            snap.put("member_id", memberId);
            snap.put("summary", summary == null ? "{}" : summary.toString());
            snap.put("metrics", metrics == null ? "{}" : metrics.toString());
            snap.put("updated_at", now);
            snap.put("fetched_at", now);
            db.insertWithOnConflict("health_snapshots", null, snap, SQLiteDatabase.CONFLICT_REPLACE);

            JSONObject types = summary == null ? null : summary.optJSONObject("types");
            if (types != null) {
                Iterator<String> keys = types.keys();
                while (keys.hasNext()) {
                    String key = keys.next();
                    JSONObject item = types.optJSONObject(key);
                    if (item == null) continue;
                    upsertMetric(db, memberId, key, item.optString("latest", ""),
                            item.optDouble("value", 0), item.optString("unit", ""),
                            item.optString("measured_at", ""), item.optString("latest_at", ""), now);
                }
            }
            JSONObject bp = summary == null ? null : summary.optJSONObject("blood_pressure_latest");
            if (bp != null) {
                upsertMetric(db, memberId, "blood_pressure", bp.optString("value_text", ""),
                        bp.optDouble("systolic", 0), "mmHg", bp.optString("at", ""),
                        bp.optString("at", ""), now);
            }
            db.setTransactionSuccessful();
        } finally {
            db.endTransaction();
        }
    }

    private static void upsertMetric(SQLiteDatabase db, String memberId, String key,
                                     String text, double value, String unit,
                                     String measuredAt, String latestAt, long now) {
        ContentValues cv = new ContentValues();
        cv.put("member_id", memberId);
        cv.put("metric_key", key);
        cv.put("value_text", text);
        cv.put("value", value);
        cv.put("unit", unit);
        cv.put("measured_at", measuredAt);
        cv.put("latest_at", latestAt);
        cv.put("updated_at", now);
        db.insertWithOnConflict("health_metrics", null, cv, SQLiteDatabase.CONFLICT_REPLACE);
    }

    /** 读取最新健康快照；没有返回 null。 */
    /** 换绑设备时清掉旧设备的首页健康快照，避免旧睡眠/步数被当成新设备数据。 */
    public synchronized void clearHealthSnapshot(String memberId) {
        if (memberId == null || memberId.isEmpty()) return;
        try {
            getWritableDatabase().delete("health_snapshots", "member_id=?", new String[]{memberId});
        } catch (Throwable ignored) {
        }
    }

    public synchronized JSONObject getHealthSnapshot(String memberId) {
        if (memberId == null || memberId.isEmpty()) return null;
        try (Cursor c = getReadableDatabase().query("health_snapshots",
                new String[]{"summary", "metrics", "updated_at", "fetched_at"},
                "member_id=?", new String[]{memberId}, null, null, null)) {
            if (!c.moveToFirst()) return null;
            JSONObject out = new JSONObject();
            try {
                out.put("summary", new JSONObject(c.getString(0)));
                out.put("metrics", new JSONObject(c.getString(1)));
            } catch (Exception e) {
                return null;
            }
            out.put("updated_at", c.getLong(2));
            out.put("fetched_at", c.getLong(3));
            return out;
        } catch (Exception e) {
            return null;
        }
    }

    public synchronized long getLastFetchAt(String memberId) {
        JSONObject snap = getHealthSnapshot(memberId);
        return snap == null ? 0L : snap.optLong("fetched_at", 0L);
    }

    /** 读取某个指标最近一次落库值；没有返回 null。 */
    public synchronized JSONObject getMetric(String memberId, String metricKey) {
        if (memberId == null || memberId.isEmpty() || metricKey == null || metricKey.isEmpty()) {
            return null;
        }
        try (Cursor c = getReadableDatabase().query("health_metrics",
                new String[]{"value_text", "value", "unit", "measured_at", "latest_at", "updated_at"},
                "member_id=? AND metric_key=?", new String[]{memberId, metricKey},
                null, null, null)) {
            if (!c.moveToFirst()) return null;
            JSONObject out = new JSONObject();
            out.put("value_text", c.getString(0) == null ? "" : c.getString(0));
            out.put("value", c.getDouble(1));
            out.put("unit", c.getString(2) == null ? "" : c.getString(2));
            out.put("measured_at", c.getString(3) == null ? "" : c.getString(3));
            out.put("latest_at", c.getString(4) == null ? "" : c.getString(4));
            out.put("fetched_at", c.getLong(5));
            return out;
        } catch (Exception e) {
            return null;
        }
    }

    public synchronized void saveGuidance(String memberId, int slotIndex, String slotDate,
                                          JSONObject payload, long now) {
        if (memberId == null || memberId.isEmpty() || payload == null) return;
        ContentValues cv = new ContentValues();
        cv.put("member_id", memberId);
        cv.put("slot_date", slotDate == null ? "" : slotDate);
        cv.put("slot_index", slotIndex);
        cv.put("payload", payload.toString());
        cv.put("generated_at", now);
        getWritableDatabase().insertWithOnConflict("daily_guidance", null, cv,
                SQLiteDatabase.CONFLICT_REPLACE);
    }

    public synchronized JSONObject getGuidance(String memberId, int slotIndex, String slotDate) {
        if (memberId == null || memberId.isEmpty()) return null;
        try (Cursor c = getReadableDatabase().query("daily_guidance",
                new String[]{"payload"}, "member_id=? AND slot_index=? AND slot_date=?",
                new String[]{memberId, String.valueOf(slotIndex), slotDate == null ? "" : slotDate},
                null, null, null)) {
            if (!c.moveToFirst()) return null;
            return new JSONObject(c.getString(0));
        } catch (Exception e) {
            return null;
        }
    }

    public synchronized long getGuidanceGeneratedAt(String memberId, int slotIndex, String slotDate) {
        if (memberId == null || memberId.isEmpty()) return 0L;
        try (Cursor c = getReadableDatabase().query("daily_guidance",
                new String[]{"generated_at"}, "member_id=? AND slot_index=? AND slot_date=?",
                new String[]{memberId, String.valueOf(slotIndex), slotDate == null ? "" : slotDate},
                null, null, null)) {
            return c.moveToFirst() ? c.getLong(0) : 0L;
        } catch (Exception e) {
            return 0L;
        }
    }

    /** 通用 AI/业务数据表：kind 如 daily_report / health_score / intervention。 */
    public synchronized void putAiData(String memberId, String kind, JSONObject payload, long now) {
        if (memberId == null || memberId.isEmpty() || kind == null || payload == null) return;
        ContentValues cv = new ContentValues();
        cv.put("member_id", memberId);
        cv.put("kind", kind);
        cv.put("payload", payload.toString());
        cv.put("updated_at", now);
        getWritableDatabase().insertWithOnConflict("ai_data", null, cv,
                SQLiteDatabase.CONFLICT_REPLACE);
    }

    public synchronized long getAiDataUpdatedAt(String memberId, String kind) {
        if (memberId == null || memberId.isEmpty() || kind == null) return 0L;
        try (Cursor c = getReadableDatabase().query("ai_data", new String[]{"updated_at"},
                "member_id=? AND kind=?", new String[]{memberId, kind}, null, null, null)) {
            return c.moveToFirst() ? c.getLong(0) : 0L;
        } catch (Exception e) {
            return 0L;
        }
    }

    public synchronized JSONObject getAiData(String memberId, String kind) {
        if (memberId == null || memberId.isEmpty() || kind == null) return null;
        try (Cursor c = getReadableDatabase().query("ai_data", new String[]{"payload"},
                "member_id=? AND kind=?", new String[]{memberId, kind}, null, null, null)) {
            if (!c.moveToFirst()) return null;
            return new JSONObject(c.getString(0));
        } catch (Exception e) {
            return null;
        }
    }
}

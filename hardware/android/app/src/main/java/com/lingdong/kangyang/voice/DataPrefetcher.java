package com.lingdong.kangyang.voice;

import android.content.Context;
import android.util.Log;

import org.json.JSONObject;

import java.util.Calendar;
import java.util.Locale;

/**
 * 后台数据预取：在 2 小时时段边界前 1 分钟，把健康数据/摘要提前拉到本地。
 *
 * <p>目标：用户打开任意页面时先读到已经更新的最近数据，而不是打开后才开始请求。
 * 只预取服务端健康数据，不改写档案/评分；失败保留旧快照。</p>
 */
public final class DataPrefetcher {
    private static final String TAG = "DataPrefetch";
    private static volatile long lastRunAt;
    private static final long MIN_RUN_MS = 60_000L;
    /** 数据表写入上限：每 10 分钟最多保存一次，和前端 5 分钟刷新解耦。 */
    private static final long DB_SAVE_MS = 10 * 60 * 1000L;
    private static volatile long lastDbSaveAt;

    private DataPrefetcher() {
    }

    /** HealthMonitorService 每 60s 调一次；在每个偶数小时的前一分钟（xx:59）预取。 */
    public static void maybePrefetchForSlot(Context context) {
        if (context == null) return;
        Calendar now = Calendar.getInstance(Locale.CHINA);
        int minute = now.get(Calendar.MINUTE);
        int hour = now.get(Calendar.HOUR_OF_DAY);
        // 2 小时时段从偶数小时开始；xx:59 预取，00:00 前一次。
        boolean beforeBoundary = minute == 59 && (hour % 2 == 1 || hour == 23);
        if (beforeBoundary) prefetch(context, "slot-" + hour + ":59", false);
    }

    /**
     * 用户强制规则：数据表每 10 分钟必须保存一次（与前端 5 分钟刷新解耦）。
     * force=true 绕过 slot 预取留下的 60 秒节流，避免 10 分钟落库被吞掉。
     */
    public static void maybePersistEvery10Min(Context context) {
        if (context == null) return;
        long now = System.currentTimeMillis();
        synchronized (DataPrefetcher.class) {
            if (now - lastDbSaveAt < DB_SAVE_MS) return;
            lastDbSaveAt = now;
        }
        prefetch(context, "10min-db", true);
    }

    public static void prefetch(Context context, String reason) {
        prefetch(context, reason, false);
    }

    public static void prefetch(Context context, String reason, boolean force) {
        if (context == null) return;
        long now = System.currentTimeMillis();
        synchronized (DataPrefetcher.class) {
            if (!force && now - lastRunAt < MIN_RUN_MS) return;
            lastRunAt = now;
        }
        final Context app = context.getApplicationContext();
        final String memberId = new SessionStore(app).memberId();
        if (memberId == null || memberId.isEmpty()) return;
        Log.i(TAG, "prefetch start reason=" + reason + " force=" + force + " member=" + memberId);
        final ApiClient api = new ApiClient(app);
        api.get("/api/v1/members/" + memberId + "/wearables/summary?days=1",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject summary) {
                        api.get("/api/v1/members/" + memberId
                                        + "/wearables/metrics?days=1&limit=300",
                                new ApiClient.JsonCallback() {
                                    @Override public void onSuccess(JSONObject metrics) {
                                        save(app, memberId, summary, metrics, reason);
                                    }

                                    @Override public void onError(String message) {
                                        save(app, memberId, summary, null, reason);
                                    }
                                });
                    }

                    @Override public void onError(String message) {
                        Log.w(TAG, "prefetch summary failed reason=" + reason + " msg=" + message);
                    }
                });
    }

    /** 问候内容统一由 AiSlotPrefetcher 按 2 小时时段预取（见 AiSlotPrefetcher#prefetchTarget）。 */

    private static void save(Context app, String memberId, JSONObject summary,
                             JSONObject metrics, String reason) {
        long now = System.currentTimeMillis();
        try {
            LocalDataDb db = LocalDataDb.get(app);
            long lastDb = db.getLastFetchAt(memberId);
            if (lastDb <= 0 || now - lastDb >= DB_SAVE_MS) {
                db.saveHealthSnapshot(memberId, summary, metrics, now);
                Log.i(TAG, "db snapshot saved reason=" + reason
                        + " lastDbAge=" + (lastDb <= 0 ? -1 : now - lastDb) + "ms");
            } else {
                Log.i(TAG, "db snapshot skipped, 10min window remaining="
                        + (DB_SAVE_MS - (now - lastDb)) + "ms reason=" + reason);
            }
            JSONObject snapshot = new JSONObject();
            snapshot.put("summary", summary == null ? new JSONObject() : summary);
            snapshot.put("metrics", metrics == null ? new JSONObject() : metrics);
            snapshot.put("fetched_at", now);
            LastKnownStore.put(app, LastKnownStore.key("home_metrics", memberId), snapshot);
            Log.i(TAG, "prefetch saved reason=" + reason + " member=" + memberId);
        } catch (Throwable e) {
            Log.w(TAG, "prefetch save failed: " + e.getMessage());
        }
    }
}

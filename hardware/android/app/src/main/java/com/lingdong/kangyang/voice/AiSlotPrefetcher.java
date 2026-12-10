package com.lingdong.kangyang.voice;

import android.content.Context;
import android.text.TextUtils;
import android.util.Log;

import org.json.JSONObject;

import java.text.SimpleDateFormat;
import java.util.Calendar;
import java.util.Date;
import java.util.Locale;

/**
 * 全局 AI 边界预取：在每 2 小时时段边界前 1 分钟，把下一时段的
 * 康养准则、AI 今日行动、档案 AI/健康概览全部写入本地快照。
 *
 * <p>规则：不等待智能穿戴设备；用当前已有数据生成；失败保留旧内容。
 * 页面在整点只读本地快照，不再现场等网络。</p>
 */
public final class AiSlotPrefetcher {
    private static final String TAG = "AiSlotPrefetch";
    /** 提前多久开始预取。 */
    private static final long LEAD_MS = 60_000L;
    /** 整点后仍允许补一次，避免服务 tick 落在 59 分前后错位。 */
    private static final long CATCH_UP_MS = 90_000L;

    private static volatile long lastBoundary;

    private AiSlotPrefetcher() {
    }

    /** 由 HealthMonitorService 每 60 秒调用。 */
    public static void maybePrefetch(Context context) {
        if (context == null) return;
        long now = System.currentTimeMillis();
        int current = GuidanceSlot.indexNow();
        long currentStart = slotStart(current, now);
        long nextBoundary = GuidanceSlot.validUntil(current, now);
        long sinceStart = now - currentStart;

        // 刚跨过 2 小时边界 90 秒内：补当前时段。服务可能被系统延迟启动/重启，
        // 不能因为错过边界前 1 分钟就让整个时段没有 AI 快照。
        if (sinceStart >= 0 && sinceStart <= CATCH_UP_MS) {
            synchronized (AiSlotPrefetcher.class) {
                if (lastBoundary == currentStart) return;
                lastBoundary = currentStart;
            }
            prefetchTarget(context, current, todayDate(now), "catch-up");
            return;
        }

        long delta = nextBoundary - now;
        if (delta > LEAD_MS || delta < 0) return;
        synchronized (AiSlotPrefetcher.class) {
            if (lastBoundary == nextBoundary) return;
            lastBoundary = nextBoundary;
        }
        int next = (current + 1) % 12;
        prefetchTarget(context, next, targetDate(context, next, current, false), "auto-boundary");
    }

    /** 当前时段开始时间（含 00:00 与跨日正确性）。 */
    private static long slotStart(int slot, long now) {
        Calendar calendar = Calendar.getInstance(Locale.CHINA);
        calendar.setTimeInMillis(now);
        calendar.set(Calendar.HOUR_OF_DAY, GuidanceSlot.clamp(slot) * 2);
        calendar.set(Calendar.MINUTE, 0);
        calendar.set(Calendar.SECOND, 0);
        calendar.set(Calendar.MILLISECOND, 0);
        return calendar.getTimeInMillis();
    }

    private static String todayDate(long now) {
        return new SimpleDateFormat("yyyy-MM-dd", Locale.US).format(new Date(now));
    }

    /** 手动/测试入口：只预取下一时段，不依赖当前分钟。 */
    public static void prefetchNextSlot(Context context, String reason) {
        if (context == null) return;
        long now = System.currentTimeMillis();
        int current = GuidanceSlot.indexNow();
        int next = (current + 1) % 12;
        prefetchTarget(context, next, targetDate(context, next, current, false),
                reason == null ? "manual" : reason);
    }

    private static String targetDate(Context context, int target, int current, boolean afterBoundary) {
        Calendar calendar = Calendar.getInstance(Locale.CHINA);
        // 跨零点：22–24 之后是明天 00–02。
        if (!afterBoundary && current == 11 && target == 0) {
            calendar.add(Calendar.DAY_OF_MONTH, 1);
        }
        return new SimpleDateFormat("yyyy-MM-dd", Locale.US).format(calendar.getTime());
    }

    private static void prefetchTarget(final Context context, final int slot,
                                       final String slotDate, final String reason) {
        final Context app = context.getApplicationContext();
        final String memberId = new SessionStore(app).memberId();
        if (TextUtils.isEmpty(memberId)) return;
        String language = new SessionStore(app).language();
        if (TextUtils.isEmpty(language)) language = "zh-CN";
        final String lang = language;
        final String encodedLang = android.net.Uri.encode(lang);
        final long requestedAt = System.currentTimeMillis();
        Log.i(TAG, "prefetch start slot=" + slot + " date=" + slotDate
                + " reason=" + reason + " member=" + memberId);

        // 1) 首页康养准则：写入 daily_guidance(slot_date, slot_index)。
        new ApiClient(app).get("/api/v1/daily-guidance/members/" + memberId
                        + "?lang=" + encodedLang + "&slot=" + slot + "&refresh=true",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        if (data == null) return;
                        LocalDataDb.get(app).saveGuidance(memberId, slot, slotDate,
                                data, System.currentTimeMillis());
                        AiSlotCache.mark(app, memberId, AiSlotCache.KIND_GUIDANCE,
                                slot, slotDate, requestedAt);
                        Log.i(TAG, "guidance saved slot=" + slot + " date=" + slotDate);
                    }

                    @Override public void onError(String message) {
                        Log.w(TAG, "guidance failed slot=" + slot + ": " + message);
                    }
                });

        // 2) 首页 AI 今日行动。
        new ApiClient(app).get("/api/v1/interventions/members/" + memberId
                        + "/today?lang=" + encodedLang,
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        if (data == null) return;
                        InterventionTodayStore.save(app, memberId, data);
                        AiSlotCache.mark(app, memberId, AiSlotCache.KIND_INTERVENTION,
                                slot, slotDate, requestedAt);
                        Log.i(TAG, "intervention saved slot=" + slot);
                    }

                    @Override public void onError(String message) {
                        Log.w(TAG, "intervention failed: " + message);
                    }
                });

        // 3) 档案页/健康状态页健康概览。
        new ApiClient(app).get("/api/v1/records/members/" + memberId
                        + "/health-overview?refresh=true",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        if (data == null) return;
                        LastKnownStore.put(app,
                                LastKnownStore.key("care_overview", memberId), data);
                        LastKnownStore.put(app,
                                LastKnownStore.key("health_overview", memberId), data);
                        AiSlotCache.mark(app, memberId, AiSlotCache.KIND_HEALTH_OVERVIEW,
                                slot, slotDate, requestedAt);
                        AiSlotCache.mark(app, memberId, AiSlotCache.KIND_CARE_OVERVIEW,
                                slot, slotDate, requestedAt);
                        Log.i(TAG, "health overview saved slot=" + slot);
                    }

                    @Override public void onError(String message) {
                        Log.w(TAG, "health overview failed: " + message);
                    }
                });

        // 4) 档案 AI 综合解读 + 健康状态 AI 深度解读。
        new ApiClient(app).get("/api/v1/records/members/" + memberId
                        + "/health-overview/ai?lang=" + encodedLang,
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        if (data == null) return;
                        LastKnownStore.put(app,
                                LastKnownStore.key("health_overview_ai", memberId, lang), data);
                        try {
                            String text = CareOverviewAiFormatter.build(app, data);
                            LastKnownStore.put(app,
                                    LastKnownStore.key("care_overview_ai", memberId, lang),
                                    new JSONObject().put("text", text));
                        } catch (Throwable e) {
                            Log.w(TAG, "care ai format failed: " + e.getMessage());
                        }
                        AiSlotCache.mark(app, memberId,
                                AiSlotCache.healthOverviewAiKind(lang), slot, slotDate, requestedAt);
                        AiSlotCache.mark(app, memberId,
                                AiSlotCache.careOverviewAiKind(lang), slot, slotDate, requestedAt);
                        Log.i(TAG, "health overview ai saved slot=" + slot);
                    }

                    @Override public void onError(String message) {
                        Log.w(TAG, "health overview ai failed: " + message);
                    }
                });

        // 5) 首页问候：同一 2 小时时段只预取一次（不再按 hour 每小时请求）。
        new ApiClient(app).get("/api/v1/daily-care/morning?local_hour=" + (slot * 2)
                        + "&local_date=" + slotDate,
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        if (data == null) return;
                        LastKnownStore.put(app,
                                LastKnownStore.key("home_morning", memberId, slotDate,
                                        String.valueOf(slot)), data);
                        AiSlotCache.mark(app, memberId, AiSlotCache.KIND_MORNING,
                                slot, slotDate, requestedAt);
                        Log.i(TAG, "morning saved slot=" + slot + " date=" + slotDate);
                    }

                    @Override public void onError(String message) {
                        Log.w(TAG, "morning failed: " + message);
                    }
                });
    }
}

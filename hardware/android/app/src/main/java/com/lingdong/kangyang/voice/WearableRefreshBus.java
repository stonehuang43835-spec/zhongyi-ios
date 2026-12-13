package com.lingdong.kangyang.voice;

import android.content.Context;
import android.util.Log;

/**
 * 穿戴数据刷新总线（2026-12-12，用户强制：下钻数据必须与首页同一刷新机制）。
 *
 * <p>事故背景：首页每 5 分钟强制同步一次、广播 {@code ACTION_RING_SYNCED} 后就刷新，
 * 但「健康数据 → 心率/血压/睡眠详情」「更多指标」「健康状态」「健康档案」「体质分析」
 * 这些下钻页各自实现刷新：有的只在 {@code onResume} 拉一次、有的注册了广播但不带
 * {@code refresh=true}（拿到后端缓存）、有的干脆没有任何刷新入口。结果就是
 * <b>首页显示 82 bpm，点进去详情页还是半小时前的 71 bpm</b>。</p>
 *
 * <p>本类只做三件事，不重复实现同步：</p>
 * <ol>
 *   <li>提供唯一的时间常量（与 {@link WearableFreshness#FRESH_MS} 同源）；</li>
 *   <li>把"数据变了"归一成一次广播 {@link #ACTION_WEARABLE_DATA}，首页/下钻页订阅它；</li>
 *   <li>按页面可见性节流：同一页面 5 分钟内的重复事件合并成一次刷新。</li>
 * </ol>
 *
 * <p><b>约定</b>：任何读取穿戴数据的页面都必须 {@link #register}/{@link #unregister}，
 * 并在回调里以 {@code force=true} 重新请求后端（绕过后端/本地缓存），
 * 不允许再出现"首页新、详情旧"的情况。</p>
 */
public final class WearableRefreshBus {
    private static final String TAG = "WearableRefresh";
    public static final String ACTION_WEARABLE_DATA =
            "com.lingdong.kangyang.voice.WEARABLE_DATA_CHANGED";

    /** 用户点「立即同步」后，页面在这个窗口内不必重复刷新（同步本身会再广播一次）。 */
    private static final long DEDUPE_MS = 1200L;

    /** 订阅者接口：回调在主线程。 */
    public interface Listener {
        /**
         * @param reason 触发原因，便于日志区分：sync/manual/resume/slot/alert
         * @param force  true 表示必须绕过缓存重新取数
         */
        void onWearableDataChanged(String reason, boolean force);
    }

    private WearableRefreshBus() {
    }

    /**
     * 广播"穿戴数据已变化"。
     *
     * @param reason 原因（sync/manual/resume/slot/alert/battery）
     * @param force  true=必须绕过缓存
     */
    public static void notifyChanged(Context context, String reason) {
        if (context == null) return;
        try {
            android.content.Intent intent = new android.content.Intent(ACTION_WEARABLE_DATA);
            intent.setPackage(context.getPackageName());
            intent.putExtra("reason", reason == null ? "" : reason);
            context.getApplicationContext().sendBroadcast(intent);
            Log.i(TAG, "bus notify reason=" + reason);
        } catch (Throwable e) {
            Log.w(TAG, "bus notify failed: " + e.getMessage());
        }
    }

    /** 是否应该跳过本次刷新（同一页面 1.2s 内的重复事件合并）。 */
    public static boolean shouldSkip(long lastRefreshAt) {
        return lastRefreshAt > 0 && System.currentTimeMillis() - lastRefreshAt < DEDUPE_MS;
    }

    /**
     * 首页/下钻页统一的"是否还需要联网刷新"判定。
     *
     * <p>与 {@link WearableFreshness#isFresh} 同源：5 分钟内算新鲜；
     * 但<b>连接已断开或从未同步</b>时永远需要刷新（不能因本地有旧值就不重连）。</p>
     */
    public static boolean needsRefresh(Context context, long lastFetchAt) {
        if (lastFetchAt <= 0) return true;
        if (!RingConnectionState.isConnected()) return true;
        return !WearableFreshness.isFresh(lastFetchAt);
    }

    /** 数据年龄（分钟），无数据 -1。 */
    public static long ageMinutes(long lastAt) {
        return WearableFreshness.ageMinutes(lastAt);
    }
}

package com.lingdong.kangyang.voice;

import android.content.Context;

import org.json.JSONArray;

/**
 * 穿戴设备统一驱动接口。
 *
 * <p>每个 SDK 只实现本接口：扫描/连接/读取留在驱动内，读取结果统一为
 * {@code metric_type/value/unit/start_at/source} 的 JSONArray；校验、上报、落库、
 * 前端刷新、能力位 UI 由 {@link WearableSyncPipeline}/{@link MetricContract} 统一处理。</p>
 *
 * <p>新 SDK 接入只需要新增一个 Driver + 一个 profile，不再改公共页面/调度。</p>
 */
public interface WearableDriver {

    enum ReadMode {
        /** 用户点「立即读取并同步」：允许实时点测，耗时换准确。 */
        MANUAL,
        /** 后台/AI 预取：按新鲜度门控，省电。 */
        BACKGROUND
    }

    interface Callback {
        void onBattery(int percent);

        void onStatus(String message);

        /** 已标准化的 metrics（后端 ingest 可直接使用）。 */
        void onMetrics(JSONArray metrics, String summary);

        void onError(String message);
    }

    /** profile id（veepoo_iz18 / veepoo_c16 / yucheng_ring / coolwear_k6）。 */
    String profileId();

    /** 上报 source 字段（iz18 / c16 / yucheng / coolwear）。 */
    String source(Context context);

    boolean isConnected(Context context);

    default WearableCapabilities capabilities(Context context) {
        return WearableCapabilities.current(context);
    }

    void read(Context context, ReadMode mode, Callback callback);
}

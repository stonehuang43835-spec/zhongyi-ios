package com.lingdong.kangyang.voice;

import android.content.Context;

import org.json.JSONArray;

/** CoolWear K6 驱动：从 K6LiveStore 读取最近一次实时快照，走统一校验/上报。 */
public final class CoolWearWearableDriver implements WearableDriver {
    @Override public String profileId() {
        return "coolwear_k6";
    }

    @Override public String source(Context context) {
        return "coolwear";
    }

    @Override public boolean isConnected(Context context) {
        if (context == null) return false;
        return context.getSharedPreferences("k6_connection", Context.MODE_PRIVATE)
                .getBoolean("connected", false);
    }

    @Override public void read(Context context, ReadMode mode, Callback callback) {
        if (!isConnected(context)) {
            callback.onError("K6 未连接");
            return;
        }
        long updatedAt = K6LiveStore.updatedAt(context);
        if (updatedAt <= 0 || System.currentTimeMillis() - updatedAt > 15 * 60 * 1000L) {
            callback.onError("K6 实时数据已过期，请在 K6 页重新连接");
            return;
        }
        JSONArray metrics = K6LiveStore.snapshot(context);
        int battery = K6LiveStore.battery(context);
        if (battery > 0) callback.onBattery(battery);
        if (metrics.length() == 0) {
            callback.onError("K6 暂无实时数据，请先在 K6 页连接并等待读数");
            return;
        }
        callback.onMetrics(metrics, "K6 实时数据");
    }
}

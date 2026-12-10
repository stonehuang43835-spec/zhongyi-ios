package com.lingdong.kangyang.voice;

import android.content.Context;
import android.util.Log;

import org.json.JSONArray;

/**
 * 统一同步管线：驱动只产出统一指标，校验/上报/回调全部走这里。
 *
 * <p>现有 IZ18/YC 页面仍直调 {@link RingSyncManager}；迁移时改为调用本类即可。
 * 5 分钟前端刷新、10 分钟 LocalDataDb、2 小时 AI 预取由既有调度层负责，不在这里重复。</p>
 */
public final class WearableSyncPipeline {
    private static final String TAG = "WearablePipeline";

    public interface Callback {
        void onStatus(String message);

        void onSynced(String summary);

        void onError(String message);
    }

    private WearableSyncPipeline() {
    }

    public static void sync(Context context, WearableDriver driver, JSONArray metrics,
                            String summary, Callback callback) {
        sync(context, driver, null, metrics, summary, callback);
    }

    public static void sync(Context context, WearableDriver driver, String macOverride,
                            JSONArray metrics, String summary, Callback callback) {
        if (context == null) {
            if (callback != null) callback.onError("同步上下文为空");
            return;
        }
        if (driver == null) {
            if (callback != null) callback.onError("未识别的设备驱动");
            return;
        }
        JSONArray clean = MetricContract.sanitize(metrics, driver.source(context));
        if (clean.length() == 0) {
            if (callback != null) callback.onError("没有通过校验的指标");
            return;
        }
        String mac = macOverride;
        if (mac == null || mac.isEmpty()) {
            mac = RingConnectionState.lastMac(context);
        }
        if (mac == null || mac.isEmpty()) {
            mac = new RingDeviceStore(context).mac();
        }
        Log.i(TAG, "sync driver=" + driver.profileId() + " source=" + driver.source(context)
                + " metrics=" + clean.length() + " summary=" + summary);
        RingSyncManager.sync(context, mac, clean, new RingSyncManager.Callback() {
            @Override public void onStatus(String message) {
                if (callback != null) callback.onStatus(message);
            }

            @Override public void onSynced(String syncSummary) {
                if (callback != null) callback.onSynced(syncSummary);
            }

            @Override public void onError(String message) {
                if (callback != null) callback.onError(message);
            }
        });
    }
}

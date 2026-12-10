package com.lingdong.kangyang.voice;

import android.content.Context;

import com.veepoo.protocol.VPOperateManager;

import org.json.JSONArray;

/** IZ18 / C16（Veepoo 协议）驱动适配器：只做 SDK 调用，规则交给统一管线。 */
public final class VeepooWearableDriver implements WearableDriver {
    @Override public String profileId() {
        return "veepoo";
    }

    @Override public String source(Context context) {
        return WearableProfiles.isBandDevice(context) ? "c16" : "iz18";
    }

    @Override public boolean isConnected(Context context) {
        return RingConnectionState.isConnected();
    }

    @Override public void read(Context context, ReadMode mode, Callback callback) {
        try {
            VPOperateManager veepoo = VPOperateManager.getInstance();
            veepoo.init(context.getApplicationContext());
            RingReader.read(context, veepoo, new RingReader.Listener() {
                @Override public void onBattery(int percent) {
                    callback.onBattery(percent);
                }

                @Override public void onReady(JSONArray metrics, String summary) {
                    callback.onMetrics(metrics, summary);
                }

                @Override public void onError(String message) {
                    callback.onError(message);
                }
            }, mode == ReadMode.MANUAL);
        } catch (Throwable e) {
            callback.onError(e.getMessage() == null ? e.getClass().getSimpleName() : e.getMessage());
        }
    }
}

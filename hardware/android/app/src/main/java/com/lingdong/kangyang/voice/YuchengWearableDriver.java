package com.lingdong.kangyang.voice;

import android.content.Context;

import com.yucheng.ycbtsdk.Constants;
import com.yucheng.ycbtsdk.YCBTClient;

import org.json.JSONArray;

/** 玉成 YC121 驱动适配器：把历史读取包装成统一驱动。 */
public final class YuchengWearableDriver implements WearableDriver {
    @Override public String profileId() {
        return "yucheng_ring";
    }

    @Override public String source(Context context) {
        return "yucheng";
    }

    @Override public boolean isConnected(Context context) {
        try {
            return YCBTClient.connectState() == Constants.BLEState.ReadWriteOK;
        } catch (Throwable ignored) {
            return false;
        }
    }

    @Override public void read(Context context, ReadMode mode, Callback callback) {
        YuchengRingReader.read(context, new YuchengRingReader.Listener() {
            @Override public void onStatus(String message) {
                callback.onStatus(message);
            }

            @Override public void onMetrics(JSONArray metrics, String summary) {
                callback.onMetrics(metrics, summary);
            }

            @Override public void onError(String message) {
                callback.onError(message);
            }

            @Override public void onBattery(int percent) {
                callback.onBattery(percent);
            }
        });
    }
}

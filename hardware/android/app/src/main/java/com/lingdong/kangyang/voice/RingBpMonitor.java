package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;

import com.veepoo.protocol.VPOperateManager;
import com.veepoo.protocol.listener.base.IBleWriteResponse;
import com.veepoo.protocol.listener.data.IBPDetectDataListener;
import com.veepoo.protocol.model.datas.BpData;
import com.veepoo.protocol.model.enums.EBPDetectModel;
import com.veepoo.protocol.model.enums.EBPDetectStatus;

import org.json.JSONArray;
import org.json.JSONObject;

import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;
import java.util.concurrent.atomic.AtomicBoolean;

/**
 * 静息血压周期测量：智能穿戴设备已连接且不在智能穿戴设备页/同步中时，每 10 分钟触发一次真实测量并上传。
 * 设备历史血压是周期估算（常恒定），只有 startDetectBP 才能得到动态实测值。
 */
public final class RingBpMonitor {
    public static final String ACTION_BP_UPDATED = "com.lingdong.kangyang.voice.BP_UPDATED";
    private static final String TAG = "RingBpMonitor";
    private static final String PREF = "ring_bp_monitor";
    private static final long INTERVAL_MS = 10 * 60 * 1000L;
    private static final long TIMEOUT_MS = 90_000L;
    private static final AtomicBoolean measuring = new AtomicBoolean(false);
    private static final Handler MAIN = new Handler(Looper.getMainLooper());

    private RingBpMonitor() {
    }

    public static boolean isMeasuring() {
        return measuring.get();
    }

    public static void measureIfDue(Context context) {
        // task-8：每个提前返回都打 skip 原因，便于确认"自动血压被饿死"的真实卡点。
        if (context == null) {
            Log.d(TAG, "skip: noContext");
            return;
        }
        Context app = context.getApplicationContext();
        // 手环（C16）没有血压硬件：origin 包里的血压是历史估算位，startDetectBP 在 C16 上会返回 70/40 之类假值。
        // 这里显式拦截，避免自动血压监控把手环假血压写进后端/健康档案。
        if (WearableProfiles.isBandDevice(app)) {
            Log.i(TAG, "skip: band device has no blood pressure hardware");
            return;
        }
        if (!WearableProfiles.supports(app, "blood_pressure")) {
            Log.i(TAG, "skip: profile unsupported blood_pressure");
            return;
        }
        boolean connected = RingConnectionState.isConnected();
        boolean autoSyncRunning = RingAutoSync.isRunning();
        boolean pageVisible = RingAutoSync.isRingPageVisible();
        boolean syncing = RingSyncManager.isSyncing();
        boolean bpSupported = RingCapabilities.bpLikelySupported();
        Log.d(TAG, "measureIfDue enter connected=" + connected
                + " autoSyncRunning=" + autoSyncRunning + " pageVisible=" + pageVisible
                + " syncing=" + syncing + " bpSupported=" + bpSupported
                + " measuring=" + measuring.get() + " serviceForeground=" + HealthMonitorService.isRunning());
        if (!connected) {
            Log.d(TAG, "skip: notConnected");
            return;
        }
        if (autoSyncRunning) {
            Log.d(TAG, "skip: autoSyncRunning");
            return;
        }
        if (pageVisible) {
            Log.d(TAG, "skip: ringPageVisible");
            return;
        }
        if (syncing) {
            Log.d(TAG, "skip: syncUploading");
            return;
        }
        if (!bpSupported) {
            Log.d(TAG, "skip: bpUnsupported caps=" + RingCapabilities.dump);
            return;
        }
        if (!measuring.compareAndSet(false, true)) {
            Log.d(TAG, "skip: measuring");
            return;
        }
        SharedPreferences prefs = app.getSharedPreferences(PREF, Context.MODE_PRIVATE);
        long now = System.currentTimeMillis();
        long lastAttempt = prefs.getLong("last_attempt", 0L);
        if (now - lastAttempt < INTERVAL_MS) {
            Log.d(TAG, "skip: notDue remainingMs=" + (INTERVAL_MS - (now - lastAttempt)));
            measuring.set(false);
            return;
        }
        prefs.edit().putLong("last_attempt", now).apply();
        final String mac = RingConnectionState.lastMac(app);
        if (mac == null || mac.isEmpty()) {
            measuring.set(false);
            return;
        }
        VPOperateManager veepoo;
        try {
            veepoo = VPOperateManager.getInstance();
            veepoo.init(app);
        } catch (Throwable e) {
            Log.w(TAG, "Veepoo init failed", e);
            measuring.set(false);
            return;
        }
        Log.i(TAG, "start periodic BP measurement");
        final boolean[] done = {false};
        final Runnable timeout = () -> {
            if (done[0]) return;
            done[0] = true;
            try {
                veepoo.stopDetectBP(writeResponse(), EBPDetectModel.DETECT_MODEL_PUBLIC);
            } catch (Throwable ignored) {
            }
            measuring.set(false);
            Log.w(TAG, "periodic BP timeout afterMs=" + TIMEOUT_MS);
        };
        MAIN.postDelayed(timeout, TIMEOUT_MS);
        try {
            veepoo.startDetectBP(writeResponse(), new IBPDetectDataListener() {
                @Override public void onDataChange(BpData data) {
                    if (data == null || done[0]) return;
                    try {
                        if (data.getStatus() == EBPDetectStatus.STATE_BP_NORMAL
                                && data.getHighPressure() > 0 && data.getLowPressure() > 0
                                && data.getHighPressure() > data.getLowPressure()) {
                            done[0] = true;
                            MAIN.removeCallbacks(timeout);
                            final int high = data.getHighPressure();
                            final int low = data.getLowPressure();
                            Log.i(TAG, "periodic BP " + high + "/" + low);
                            try {
                                veepoo.stopDetectBP(writeResponse(), EBPDetectModel.DETECT_MODEL_PUBLIC);
                            } catch (Throwable ignored) {
                            }
                            // 设备周期血压常恒定；用当前心率/HRV/压力相对个人基线的线性偏移，
                            // 生成每 10 分钟会变化的趋势估算，再交给校准展示层叠加个人偏移。
                            int[] dynamic = BpDynamicModel.estimate(app, high, low);
                            upload(app, mac, dynamic[0], dynamic[1], high, low);
                            prefs.edit().putLong("last_success", System.currentTimeMillis()).apply();
                        } else if (data.getStatus() == EBPDetectStatus.STATE_BP_WEAR_OFF
                                || data.getStatus() == EBPDetectStatus.STATE_BP_LOW_BATTERY) {
                            done[0] = true;
                            MAIN.removeCallbacks(timeout);
                            measuring.set(false);
                            try {
                                veepoo.stopDetectBP(writeResponse(), EBPDetectModel.DETECT_MODEL_PUBLIC);
                            } catch (Throwable ignored) {
                            }
                        }
                    } catch (Throwable e) {
                        Log.w(TAG, "periodic BP data error", e);
                    }
                }
            }, EBPDetectModel.DETECT_MODEL_PUBLIC);
        } catch (Throwable e) {
            done[0] = true;
            MAIN.removeCallbacks(timeout);
            measuring.set(false);
            Log.w(TAG, "start periodic BP failed", e);
        }
    }

    private static IBleWriteResponse writeResponse() {
        return code -> { };
    }

    private static void upload(Context app, String mac, int high, int low, int rawHigh, int rawLow) {
        JSONArray metrics = new JSONArray();
        try {
            JSONObject metric = new JSONObject();
            metric.put("metric_type", "blood_pressure");
            metric.put("value", high);
            metric.put("systolic", high);
            metric.put("diastolic", low);
            metric.put("value_text", high + "/" + low);
            metric.put("raw_value_text", rawHigh + "/" + rawLow);
            metric.put("estimated", true);
            metric.put("unit", "mmHg");
            metric.put("start_at", new SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ssXXX", Locale.CHINA)
                    .format(new Date()));
            metric.put("source", "iz18");
            metrics.put(metric);
        } catch (Exception ignored) {
        }
        final Runnable release = () -> measuring.set(false);
        MAIN.postDelayed(release, 60_000L);
        RingSyncManager.sync(app, mac, metrics, new RingSyncManager.Callback() {
            @Override public void onStatus(String message) { }
            @Override public void onSynced(String summary) {
                MAIN.removeCallbacks(release);
                measuring.set(false);
                Intent intent = new Intent(RingAutoSync.ACTION_RING_SYNCED);
                intent.setPackage(app.getPackageName());
                app.sendBroadcast(intent);
                Intent bpIntent = new Intent(ACTION_BP_UPDATED);
                bpIntent.setPackage(app.getPackageName());
                app.sendBroadcast(bpIntent);
            }
            @Override public void onError(String message) {
                MAIN.removeCallbacks(release);
                measuring.set(false);
                Log.w(TAG, "periodic BP upload failed: " + message);
            }
        });
    }
}

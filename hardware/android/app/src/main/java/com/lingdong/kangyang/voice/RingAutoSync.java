package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.Intent;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;

import com.inuker.bluetooth.library.Code;
import com.yucheng.ycbtsdk.Constants;
import com.yucheng.ycbtsdk.YCBTClient;
import com.yucheng.ycbtsdk.response.BleConnectResponse;
import com.inuker.bluetooth.library.model.BleGattProfile;
import com.veepoo.protocol.VPOperateManager;
import com.veepoo.protocol.listener.base.IBleWriteResponse;
import com.veepoo.protocol.listener.base.IConnectResponse;
import com.veepoo.protocol.listener.base.INotifyResponse;
import com.veepoo.protocol.listener.data.IDeviceFuctionDataListener;
import com.veepoo.protocol.listener.data.IPwdDataListener;
import com.veepoo.protocol.listener.data.IResponseListener;
import com.veepoo.protocol.listener.data.ISocialMsgDataListener;
import com.veepoo.protocol.model.datas.DeviceFunctionPackage1;
import com.veepoo.protocol.model.datas.DeviceFunctionPackage2;
import com.veepoo.protocol.model.datas.DeviceFunctionPackage3;
import com.veepoo.protocol.model.datas.DeviceFunctionPackage4;
import com.veepoo.protocol.model.datas.DeviceFunctionPackage5;
import com.veepoo.protocol.model.datas.FunctionDeviceSupportData;
import com.veepoo.protocol.model.datas.FunctionSocailMsgData;
import com.veepoo.protocol.model.datas.PwdData;
import com.veepoo.protocol.model.enums.EPwdStatus;
import com.veepoo.protocol.model.enums.ETimeMode;
import com.veepoo.protocol.model.settings.DeviceTimeSetting;

import org.json.JSONArray;

/**
 * App 启动/回到前台时的静默智能穿戴设备同步：已配对过 IZ18 时自动连接 → 密码校验 → 批量读数 → 上报，
 * 用户不再需要每次点进「智能穿戴设备」页才有数据。
 *
 * <p>约束：
 * <ul>
 *   <li>只在 App 前台触发（MainActivity.onResume），数据 10 分钟内新鲜时跳过，避免频繁连 BLE；</li>
 *   <li>智能穿戴设备页可见时跳过，由页面自己的连接/同步流程负责，避免两个连接流程抢 BLE；</li>
 *   <li>静默失败不打扰用户，只写日志；成功后发 {@link #ACTION_RING_SYNCED} 广播让首页/档案页刷新。</li>
 * </ul></p>
 */
public final class RingAutoSync {
    public static final String ACTION_RING_SYNCED = "com.lingdong.kangyang.voice.RING_SYNCED";
    private static final String TAG = "RingAutoSync";
    /** 两次自动尝试的最小间隔。 */
    private static final long MIN_INTERVAL_MS = 5 * 60 * 1000L;
    /** 数据在这个时间内视为新鲜，不重复连接。 */
    private static final long FRESH_MS = 5 * 60 * 1000L;
    /** 整体看门狗（连接+密码+读数+上报）。 */
    private static final long WATCHDOG_MS = 180_000L;
        /** 连续失败次数与退避截止时间（task-8：避免"150s 失败 × 每 3 分钟"死循环）。 */
        private static volatile int consecutiveFailures;
        private static volatile long nextAttemptAfterMs;
        /** 连续失败 1 次后的最小退避（≥2 分钟）。 */
        private static final long BACKOFF_FIRST_MS = 2 * 60 * 1000L;
        /** 连续失败 ≥3 次后的退避（≥5 分钟）。 */
        private static final long BACKOFF_REPEAT_MS = 5 * 60 * 1000L;

    private static final Handler MAIN = new Handler(Looper.getMainLooper());
    private static volatile boolean running;
    private static volatile long lastAttemptMs;
    private static volatile boolean ringPageVisible;
    /** 最近一次触发同步的 App Context（失败断开时复用，避免 fail() 传 null）。 */
    private static volatile Context lastContext;
    private static final Runnable WATCHDOG = () -> {
        if (running) {
            Log.w(TAG, "auto sync watchdog timeout");
            fail("watchdog timeout " + WATCHDOG_MS + "ms");
        }
    };

    private RingAutoSync() {
    }

    public static boolean isRunning() {
        return running;
    }

    /** 智能穿戴设备页可见时置 true：页面自己负责连接/同步，自动同步让路。 */
    public static void setRingPageVisible(boolean visible) {
        ringPageVisible = visible;
    }

    public static boolean isRingPageVisible() {
        return ringPageVisible;
    }

    /** App 回到前台时调用：数据陈旧且已配对过智能穿戴设备才尝试。 */
    public static void maybeSync(Context context) {
        syncInternal(context, false);
    }

    /** 用户主动触发（如首页下拉/刷新按钮）：忽略新鲜度判断。 */
    public static void syncNow(Context context) {
        syncInternal(context, true);
    }

    private static synchronized void syncInternal(Context context, boolean force) {
        Log.i(TAG, "syncInternal force=" + force + " running=" + running + " pageVisible=" + ringPageVisible);
        if (running || ringPageVisible || RingBpMonitor.isMeasuring() || context == null) {
            // 明确记录让路原因：并发读数会踩坏 SDK 单例里的睡眠读状态，是"睡眠为空"的候选原因之一。
            Log.i(TAG, "skip: busy running=" + running + " pageVisible=" + ringPageVisible
                    + " bpMeasuring=" + RingBpMonitor.isMeasuring() + " hasContext=" + (context != null));
            return;
        }
        final Context app = context.getApplicationContext();
        WearableProfiles.ensureLoaded(app);
        WearableProfile profile = WearableProfiles.current(app);
        lastContext = app;
        // task-8 退避：连续失败后按 2min / 5min 冷却，避免"每 3 分钟 150s 失败"死循环。
        final long nowGate = System.currentTimeMillis();
        if (!force && nowGate < nextAttemptAfterMs) {
            Log.i(TAG, "skip: backoff failures=" + consecutiveFailures
                    + " remainingMs=" + (nextAttemptAfterMs - nowGate));
            return;
        }
        String sessionMember = new SessionStore(app).memberId();
        if (sessionMember == null || sessionMember.isEmpty()) {
            Log.i(TAG, "skip: no member");
            return;
        }
        // task-57 P0：后台静默连接前必须校验本地绑定归属（账号一致 + MAC 一致），
        // 避免登出/切换账号后用旧 ingest_token 接续连接已绑定设备。
        if (!RingSessionGuard.canSilentConnect(app)) {
            Log.i(TAG, "skip: ring session guard blocked silent connect");
            return;
        }
        final String mac = RingConnectionState.lastMac(app);
        if (mac == null || mac.isEmpty()) {
            Log.i(TAG, "skip: no mac");
            return;
        }
        if (isK6Active(app)) {
            syncK6(app, force);
            return;
        }
        if (profile != null && "yucheng".equalsIgnoreCase(profile.protocol)) {
            syncYucheng(app, mac, force);
            return;
        }
        final long now = System.currentTimeMillis();
        final boolean connected = RingConnectionState.isConnected();
        // task-11：新鲜度门控对"已连接/未连接"都生效。
        // 1.5.172 之前已连接时跳过该判断 → 每个 60s tick 全量读一次（约 7s、重复上报 4~6 条），
        // 且 HealthMonitor 同一 tick 里的自动血压永远看到 autoSyncRunning=true 被饿死。
        long lastSync = new RingDeviceStore(app).lastSyncAt();
        // 关键修复：数据新鲜 ≠ 连接正常。设备已断开时必须主动重连，不能被 5 分钟数据新鲜度挡掉。
        if (!force && connected && lastSync > 0 && now - lastSync < FRESH_MS) {
            Log.i(TAG, "skip: data fresh & connected ageMs=" + (now - lastSync));
            return;
        }
        if (!connected) {
            Log.i(TAG, "connection lost (dataAgeMs=" + (now - lastSync)
                    + "), proactive reconnect");
        }
        if (!connected && !force && now - lastAttemptMs < MIN_INTERVAL_MS
                && now < nextAttemptAfterMs) {
            // 断连时不要被“5 分钟最小间隔”二次挡住：失败退避已到期就应重连，
            // 否则 10:11 失败、10:13 退避到期仍要等到 10:16，超过用户要求的 5 分钟。
            Log.i(TAG, "skip: disconnected interval, lastAttemptAgeMs=" + (now - lastAttemptMs)
                    + " backoffRemainingMs=" + Math.max(0, nextAttemptAfterMs - now));
            return;
        }
        lastAttemptMs = now;
        running = true;
        MAIN.removeCallbacks(WATCHDOG);
        MAIN.postDelayed(WATCHDOG, WATCHDOG_MS);
        VPOperateManager veepoo;
        try {
            veepoo = VPOperateManager.getInstance();
            veepoo.init(app);
        } catch (Throwable e) {
            Log.e(TAG, "Veepoo init failed", e);
            fail("Veepoo SDK 初始化失败");
            return;
        }
        if (RingConnectionState.isConnected()) {
            Log.i(TAG, "already connected, read & sync mac=" + mac);
            readAndSync(app, veepoo, mac);
        } else {
            Log.i(TAG, "silent connect mac=" + mac);
            connectAndSync(app, veepoo, mac);
        }
    }

    private static void connectAndSync(Context app, VPOperateManager veepoo, String mac) {
        try {
            veepoo.connectDevice(mac, RingConnectionState.deviceName(), new IConnectResponse() {
                        @Override public void connectState(int code, BleGattProfile profile, boolean isOadModel) {
                            Log.i(TAG, "connectState code=" + code);
                            if (code != Code.REQUEST_SUCCESS) fail("连接智能穿戴设备失败 code=" + code);
                            // 成功后等 notifyState → confirmPassword
                        }
                    }, new INotifyResponse() {
                        @Override public void notifyState(int state) {
                            Log.i(TAG, "notifyState=" + state);
                            if (state == Code.REQUEST_SUCCESS) {
                                confirmPassword(app, veepoo, mac);
                            } else {
                                fail("智能穿戴设备通知开启失败 state=" + state);
                            }
                        }
                    });
        } catch (Throwable e) {
            Log.e(TAG, "connectDevice failed", e);
            fail("连接智能穿戴设备异常");
        }
    }

    private static void confirmPassword(Context app, VPOperateManager veepoo, String mac) {
        final boolean[] readStarted = {false};
        final IPwdDataListener pwdListener = new IPwdDataListener() {
            @Override public void onPwdDataChange(PwdData pwdData) {
                String status = "unknown";
                String version = "";
                EPwdStatus state = null;
                try {
                    if (pwdData != null) {
                        state = pwdData.getmStatus();
                        status = String.valueOf(state);
                        version = pwdData.getDeviceVersion();
                    }
                } catch (Throwable ignored) {
                }
                Log.i(TAG, "pwd状态变化 event=onPwdDataChange status=" + status + " deviceVersion=" + version);
                RingConnectionState.setConnected(app, mac, RingConnectionState.deviceName());
                new RingDeviceStore(app).saveDisplayName(RingConnectionState.deviceName());
                if (readStarted[0]) return;
                readStarted[0] = true;
                // 设备日期偏移会让“今天的午睡”记成昨天（真机日志：12/4 15:06 day=0 空、day=1 为 12/3 午睡）。
                // 密码校验成功后先把手机时间写入设备，再读睡眠；否则日期会持续错一天。
                if (state == EPwdStatus.CHECK_AND_TIME_SUCCESS || state == EPwdStatus.CHECK_SUCCESS
                        || state == EPwdStatus.SETTING_SUCCESS) {
                    syncDeviceTime(veepoo);
                }
                MAIN.postDelayed(() -> {
                    if (!running) return;
                    readAndSync(app, veepoo, mac);
                }, 350);
            }

            @Override public void onConnectionConfirmTimeout() {
                fail("密码校验超时");
            }
        };
        final IDeviceFuctionDataListener functionListener = new IDeviceFuctionDataListener() {
            @Override public void onFunctionSupportDataChange(FunctionDeviceSupportData data) {
                RingCapabilities.update(data);
            }
            @Override public void onDeviceFunctionPackage1Report(DeviceFunctionPackage1 data) { }
            @Override public void onDeviceFunctionPackage2Report(DeviceFunctionPackage2 data) { }
            @Override public void onDeviceFunctionPackage3Report(DeviceFunctionPackage3 data) { }
            @Override public void onDeviceFunctionPackage4Report(DeviceFunctionPackage4 data) { }
            @Override public void onDeviceFunctionPackage5Report(DeviceFunctionPackage5 data) { }
        };
        final ISocialMsgDataListener socialListener = new ISocialMsgDataListener() {
            @Override public void onSocialMsgSupportDataChange(FunctionSocailMsgData data) { }
            @Override public void onSocialMsgSupportDataChange2(FunctionSocailMsgData data) { }
        };
        try {
            veepoo.confirmDevicePwd(new IBleWriteResponse() {
                @Override public void onResponse(int code) {
                    Log.i(TAG, "confirmDevicePwd write response=" + code);
                }
            }, pwdListener, functionListener, socialListener, "0000", true);
        } catch (Throwable e) {
            Log.e(TAG, "confirmDevicePwd failed", e);
            fail("密码校验异常");
        }
    }

    /** 把手机时间写入设备：睡眠按设备日期归档，设备日期落后一天会把今天午睡记成昨天。 */
    public static void syncDeviceTime(VPOperateManager veepoo) {
        try {
            java.util.Calendar c = java.util.Calendar.getInstance();
            DeviceTimeSetting setting = new DeviceTimeSetting(
                    c.get(java.util.Calendar.YEAR),
                    c.get(java.util.Calendar.MONTH) + 1,
                    c.get(java.util.Calendar.DAY_OF_MONTH),
                    c.get(java.util.Calendar.HOUR_OF_DAY),
                    c.get(java.util.Calendar.MINUTE),
                    c.get(java.util.Calendar.SECOND),
                    ETimeMode.MODE_24);
            Log.i(TAG, "device time sync -> " + setting.getYear() + "-" + setting.getMonth() + "-"
                    + setting.getDay() + " " + setting.getHour() + ":" + setting.getMinute());
            veepoo.settingTime(new IBleWriteResponse() {
                @Override public void onResponse(int code) {
                    Log.i(TAG, "device time write response=" + code);
                }
            }, new IResponseListener() {
                @Override public void response(int code) {
                    Log.i(TAG, "device time sync response=" + code);
                }
            }, setting);
        } catch (Throwable e) {
            Log.w(TAG, "device time sync failed: " + e.getMessage());
        }
    }

    private static void readAndSync(final Context app, VPOperateManager veepoo, final String mac) {        final long readStartMs = System.currentTimeMillis();
        Log.i(TAG, "read start mac=" + (mac == null ? "" : mac));
        WearableDriver driver = WearableRegistry.current(app);
        if (driver == null) {
            fail("未识别的设备驱动");
            return;
        }
        driver.read(app, WearableDriver.ReadMode.BACKGROUND, new WearableDriver.Callback() {
            @Override public void onBattery(int percent) {
                Log.i(TAG, "battery=" + percent);
            }

            @Override public void onStatus(String message) {
                Log.i(TAG, "read status: " + message);
            }

            @Override public void onMetrics(JSONArray metrics, String summary) {
                Log.i(TAG, "read ready metrics=" + metrics.length() + " types=" + metricTypes(metrics)
                        + " readMs=" + (System.currentTimeMillis() - readStartMs) + " summary=" + summary);
                WearableSyncPipeline.sync(app, driver, metrics, summary,
                        new WearableSyncPipeline.Callback() {
                    @Override public void onStatus(String message) {
                        Log.i(TAG, "sync status: " + message);
                    }

                    @Override public void onSynced(String syncSummary) {
                        try { AnomalyNotifier.checkFromBackend(app, mac); } catch (Throwable ignored) { }
                        Log.i(TAG, "auto sync success: " + summary + " · " + syncSummary
                                + " (reset failures=" + consecutiveFailures + ")");
                        consecutiveFailures = 0;
                        nextAttemptAfterMs = 0L;
                        running = false;
                        MAIN.removeCallbacks(WATCHDOG);
                        // task-30：设备数据已更新，清掉兜底缓存与页面快照，避免继续展示同步前的旧记录。
                        WearableLatest.invalidate();
                        LastKnownStore.invalidateWearable(app);
                        Intent intent = new Intent(ACTION_RING_SYNCED);
                        intent.setPackage(app.getPackageName());
                        app.sendBroadcast(intent);
                        Log.i(TAG, "broadcast " + ACTION_RING_SYNCED);
                    }

                    @Override public void onError(String message) {
                        fail("上报失败：" + message);
                    }
                });
            }

            @Override public void onError(String message) {
                Log.w(TAG, "read error afterMs=" + (System.currentTimeMillis() - readStartMs) + ": " + message);
                fail("读数失败：" + message);
            }
        });
    }

    /** 上报指标类型列表（是否含 sleep 是"读到但没上报/被去重"的关键证据）。 */
    private static String metricTypes(JSONArray metrics) {
        if (metrics == null || metrics.length() == 0) return "none";
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < metrics.length(); i++) {
            org.json.JSONObject item = metrics.optJSONObject(i);
            if (item == null) continue;
            if (sb.length() > 0) sb.append(',');
            sb.append(item.optString("metric_type", "?"));
        }
        return sb.length() == 0 ? "none" : sb.toString();
    }

    /** task-57：登出/切换账号时静默断开 BLE（不断言成功，仅尽力）。 */
    public static void disconnectQuietly(Context context) {
        try {
            running = false;
            MAIN.removeCallbacks(WATCHDOG);
        } catch (Throwable ignored) {
        }
        try {
            VPOperateManager.getInstance().disconnectWatch(code -> Log.d(TAG, "logout disconnectWatch response=" + code));
        } catch (Throwable e) {
            Log.w(TAG, "logout disconnectWatch failed: " + e);
        }
        try {
            YCBTClient.disconnectBle();
        } catch (Throwable e) {
            Log.w(TAG, "logout YCBTClient.disconnectBle failed: " + e);
        }
        RingConnectionState.setDisconnected(context);
        Log.i(TAG, "disconnectQuietly done (logout/session change)");
    }

    private static boolean isK6Active(Context app) {
        try {
            String profile = new RingDeviceStore(app).profileId();
            if ("coolwear_k6".equalsIgnoreCase(profile)) return true;
            String active = WearableDeviceList.activeMac(app);
            org.json.JSONObject record = WearableDeviceList.record(app, active);
            return record != null && "coolwear_k6".equalsIgnoreCase(record.optString("profile_id"));
        } catch (Throwable ignored) {
            return false;
        }
    }

    /** K6 用 K6LiveStore 最近快照做 5 分钟自动同步；不在后台主动扫 BLE。 */
    private static void syncK6(final Context app, boolean force) {
        long now = System.currentTimeMillis();
        RingDeviceStore store = new RingDeviceStore(app);
        long lastSync = store.lastSyncAt();
        final K6Session k6 = K6Session.get(app);
        boolean connected = k6.isConnected();
        if (!force && connected && lastSync > 0 && now - lastSync < FRESH_MS) {
            Log.i(TAG, "k6 skip: fresh & connected ageMs=" + (now - lastSync));
            return;
        }
        // K6 不在后台主动扫 BLE；但已绑定且断开时，用已知 MAC 主动重连，不等待用户进设备页。
        if (!connected) {
            String mac = store.mac();
            if (mac != null && !mac.isEmpty()) {
                Log.i(TAG, "k6 connection lost, reconnect mac=" + mac);
                try {
                    k6.connect(mac, store.displayName());
                } catch (Throwable e) {
                    Log.w(TAG, "k6 reconnect failed: " + e.getMessage());
                }
            }
        }
        final WearableDriver driver = WearableRegistry.byProfile("coolwear_k6");
        if (driver == null) {
            fail("K6 驱动未注册");
            return;
        }
        running = true;
        MAIN.removeCallbacks(WATCHDOG);
        MAIN.postDelayed(WATCHDOG, WATCHDOG_MS);
        driver.read(app, WearableDriver.ReadMode.BACKGROUND, new WearableDriver.Callback() {
            @Override public void onBattery(int percent) {
            }

            @Override public void onStatus(String message) {
                Log.i(TAG, "k6 read: " + message);
            }

            @Override public void onMetrics(JSONArray metrics, String summary) {
                String mac = new RingDeviceStore(app).mac();
                WearableSyncPipeline.sync(app, driver, mac, metrics, summary,
                        new WearableSyncPipeline.Callback() {
                    @Override public void onStatus(String message) {
                        Log.i(TAG, "k6 sync: " + message);
                    }

                    @Override public void onSynced(String syncSummary) {
                        running = false;
                        MAIN.removeCallbacks(WATCHDOG);
                        consecutiveFailures = 0;
                        nextAttemptAfterMs = 0L;
                        WearableLatest.invalidate();
                        LastKnownStore.invalidateWearable(app);
                        Intent intent = new Intent(ACTION_RING_SYNCED);
                        intent.setPackage(app.getPackageName());
                        app.sendBroadcast(intent);
                        Log.i(TAG, "k6 auto sync success: " + summary + " · " + syncSummary);
                    }

                    @Override public void onError(String message) {
                        fail("k6 upload: " + message);
                    }
                });
            }

            @Override public void onError(String message) {
                fail("k6 read: " + message);
            }
        });
    }

    /** 玉成 YC 也纳入 10 分钟自动刷新：SDK 已连则直接读，未连则按 MAC 重连后读。 */    private static void syncYucheng(final Context app, final String mac, boolean force) {
        RingDeviceStore store = new RingDeviceStore(app);
        long lastSync = store.lastSyncAt();
        long now = System.currentTimeMillis();
        boolean ycConnected = YCBTClient.connectState() == Constants.BLEState.ReadWriteOK;
        if (!force && ycConnected && lastSync > 0 && now - lastSync < FRESH_MS) {
            Log.i(TAG, "yc skip: fresh & connected ageMs=" + (now - lastSync));
            return;
        }
        if (!force && !ycConnected && lastAttemptMs > 0 && now - lastAttemptMs < MIN_INTERVAL_MS) {
            Log.i(TAG, "yc skip: min interval (disconnected)");
            return;
        }
        if (!ycConnected) {
            Log.i(TAG, "yc connection lost (dataAgeMs=" + (now - lastSync) + "), proactive reconnect");
        }
        running = true;
        lastAttemptMs = now;
        MAIN.removeCallbacks(WATCHDOG);
        MAIN.postDelayed(WATCHDOG, WATCHDOG_MS);
        try {
            if (YCBTClient.connectState() == Constants.BLEState.ReadWriteOK) {
                startYcRead(app, mac);
                return;
            }
            YCBTClient.reconnectDevice(mac, new BleConnectResponse() {
                @Override public void onConnectResponse(int code) {
                    MAIN.post(() -> {
                        if (code == Constants.BLEState.ReadWriteOK) startYcRead(app, mac);
                        else fail("yc connect code=" + code);
                    });
                }
            });
        } catch (Throwable e) {
            fail("yc connect failed: " + e.getMessage());
        }
    }

    private static void startYcRead(final Context app, final String mac) {
        Log.i(TAG, "yc read start mac=" + mac);
        final WearableDriver driver = WearableRegistry.byProfile("yucheng_ring");
        if (driver == null) {
            fail("YC 驱动未注册");
            return;
        }
        driver.read(app, WearableDriver.ReadMode.BACKGROUND, new WearableDriver.Callback() {
            @Override public void onBattery(int percent) {
            }

            @Override public void onStatus(String message) {
                Log.i(TAG, "yc status: " + message);
            }

            @Override public void onMetrics(JSONArray metrics, String summary) {
                WearableSyncPipeline.sync(app, driver, metrics, summary,
                        new WearableSyncPipeline.Callback() {
                    @Override public void onStatus(String message) {
                        Log.i(TAG, "yc sync: " + message);
                    }

                    @Override public void onSynced(String syncSummary) {
                        running = false;
                        MAIN.removeCallbacks(WATCHDOG);
                        consecutiveFailures = 0;
                        nextAttemptAfterMs = 0L;
                        WearableLatest.invalidate();
                        LastKnownStore.invalidateWearable(app);
                        Intent intent = new Intent(ACTION_RING_SYNCED);
                        intent.setPackage(app.getPackageName());
                        app.sendBroadcast(intent);
                        Log.i(TAG, "yc auto sync success: " + summary + " · " + syncSummary);
                    }

                    @Override public void onError(String message) {
                        fail("yc upload: " + message);
                    }
                });
            }

            @Override public void onError(String message) {
                fail("yc read: " + message);
            }
        });
    }

    private static void fail(String message) {
        running = false;
        MAIN.removeCallbacks(WATCHDOG);
        consecutiveFailures++;
        long backoff = consecutiveFailures >= 3 ? BACKOFF_REPEAT_MS : BACKOFF_FIRST_MS;
        nextAttemptAfterMs = System.currentTimeMillis() + backoff;
        Log.w(TAG, "auto sync failed #" + consecutiveFailures + ": " + message
                + " backoffMs=" + backoff
                + " nextAttemptAt=" + nextAttemptAfterMs);
        // 玉成设备由页面自己管理；后台 Veepoo/旧设备同步失败时不得 disconnectBle YC，
        // 否则会把用户刚连上的 YC 状态清成"请先连接"。
        boolean yuchengActive = false;
        try {
            WearableProfile profile = WearableProfiles.current(lastContext);
            yuchengActive = profile != null && "yucheng".equalsIgnoreCase(profile.protocol);
        } catch (Throwable ignored) {
        }
        if (yuchengActive) {
            Log.i(TAG, "skip disconnect: yucheng is active");
            return;
        }
        // task-8：失败后主动断开，保证下一轮走"未连接 → 重新连接"路径，避免假连接死循环。
        try {
            VPOperateManager.getInstance().disconnectWatch(code -> Log.d(TAG, "disconnectWatch response=" + code));
        } catch (Throwable e) {
            Log.w(TAG, "disconnectWatch failed: " + e);
        }
        try {
            YCBTClient.disconnectBle();
        } catch (Throwable e) {
            Log.w(TAG, "YCBTClient.disconnectBle failed: " + e);
        }
        RingConnectionState.setDisconnected(lastContext);
        Log.i(TAG, "disconnect done after failure, backoff=" + backoff + "ms");
    }
}

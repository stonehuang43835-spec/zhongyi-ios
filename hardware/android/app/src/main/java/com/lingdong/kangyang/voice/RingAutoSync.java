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
    /** 2026-12-11：归属校验进行中（异步网络），防止并发堆叠。 */
    private static volatile boolean ownershipChecking = false;
    public static final String ACTION_RING_SYNCED = "com.lingdong.kangyang.voice.RING_SYNCED";
    /**
     * 同步失败广播（2026-12-12）。
     *
     * <p>以往失败只写日志，首页无从得知「已经连续失败很久」，
     * 于是一直显示最后一次成功的时间（事故里是 19:06）。现在首页据此立即刷新过期提示。
     */
    public static final String ACTION_RING_SYNC_FAILED =
            "com.lingdong.kangyang.voice.RING_SYNC_FAILED";
    private static final String TAG = "RingAutoSync";
    /** 两次自动尝试的最小间隔。 */
    private static final long MIN_INTERVAL_MS = 5 * 60 * 1000L;
    /** 数据在这个时间内视为新鲜，不重复连接。 */
    private static final long FRESH_MS = 5 * 60 * 1000L;
    /**
     * 即使 force=true 也必须遵守的硬下限（真机证据 2026-12-12）。
     *
     * <p>首页 `pollTask` 在 onStart 后 **15 秒**就执行第一次，里面调的是 `syncNow()`（force=true）。
     * 实测 16:49:10 刚同步成功、16:49:18 又起了一个完整会话（连接+密码+睡眠三读+origin），
     * 白白多耗 8 秒 BLE 与电量，用户侧看起来就是"一直在同步"。
     * 强制刷新只应突破 5 分钟新鲜度，不应突破"刚刚同步过"。</p>
     */
    private static final long FORCE_FLOOR_MS = 60_000L;
    /** 整体看门狗（连接+密码+读数+上报）。 */
    private static final long WATCHDOG_MS = 180_000L;
        /** 连续失败次数与退避截止时间（task-8：避免"150s 失败 × 每 3 分钟"死循环）。 */
        private static volatile int consecutiveFailures;
        private static volatile long nextAttemptAfterMs;
        /** 连续失败 1 次后的最小退避（≥2 分钟）。 */
        private static final long BACKOFF_FIRST_MS = 2 * 60 * 1000L;
        /** 连续失败 ≥3 次后的退避（≥5 分钟）。 */
        private static final long BACKOFF_REPEAT_MS = 5 * 60 * 1000L;
        /**
         * 前两次失败的"快重试"间隔（2026-12-12 真机证据，WEAR-008）。
         *
         * <p>IZ18 在不清醒时**第一条指令就返回 code=-1**（11–13ms），放上充电器后几秒即恢复。
         * 但旧逻辑第一次失败就退避 2 分钟，且只能等 `HealthMonitorService` 的 60 秒 tick 再试——
         * 等于正好错过设备刚恢复的那几十秒，用户看到的就是"充上电了还得等半天才同步"。
         * 这里前两次主动 8 秒后重试，覆盖"设备刚醒过来"的窗口；仍失败再走正常退避，不会长时间耗电。</p>
         */
        private static final long QUICK_RETRY_MS = 8_000L;
        /** 快重试的最多次数（超过就按正常退避，避免反复唤醒耗电）。 */
        private static final int QUICK_RETRY_MAX = 2;

    private static final Handler MAIN = new Handler(Looper.getMainLooper());
    private static volatile boolean running;
    private static volatile long lastAttemptMs;
    private static volatile boolean ringPageVisible;
    private static volatile long ringPageVisibleSince;
    /**
     * 独占 BLE 进行中的硬件操作（ECG 实时流等）：此期间自动同步必须完全让路。
     *
     * <p>2026-12-12 拆分：原来「智能穿戴设备页可见」也叫 pageVisible 并整体让路，
     * 于是用户在设备页停留超过 5 分钟后，首页/后台都不再同步，用户看到的就是
     * "同步不及时"。真正需要独占 BLE 的只有 ECG 这类实时流；页面可见时应由
     * {@link RingReader} 的单会话守卫（SESSION_ACTIVE）保证不并发，不必整体停摆。</p>
     */
    private static volatile boolean bleExclusiveHold;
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
        boolean changed = ringPageVisible != visible;
        ringPageVisible = visible;
        ringPageVisibleSince = System.currentTimeMillis();
        if (changed) Log.i(TAG, "ringPageVisible=" + visible);
    }

    public static boolean isRingPageVisible() {
        return ringPageVisible;
    }

    /**
     * 独占 BLE 的硬件操作（ECG 实时流）开始/结束。
     *
     * <p>这是唯一能让自动同步完全停摆的闸门；普通页面可见只做并发守卫。</p>
     */
    public static void setBleExclusive(boolean hold) {
        bleExclusiveHold = hold;
        Log.i(TAG, "bleExclusiveHold=" + hold);
    }

    public static boolean isBleExclusive() {
        return bleExclusiveHold;
    }

    /**
     * 设备页可见是否应该让自动同步让路。
     *
     * <p>只在前 90 秒让路（用户刚进页面，正在手动连接/读数），
     * 之后交还给自动同步，避免长时间停留导致数据停更。</p>
     */
    private static boolean shouldYieldToRingPage() {
        if (!ringPageVisible) return false;
        if (ringPageVisibleSince <= 0) return false;
        return System.currentTimeMillis() - ringPageVisibleSince < 90_000L;
    }

    /** App 回到前台时调用：数据陈旧且已配对过智能穿戴设备才尝试。 */
    public static void maybeSync(Context context) {
        syncInternal(context, false);
    }

    /**
     * 带 force 的入口（2026-12-12）。
     *
     * <p>首页「数据过期」横幅点「立即同步」时用 {@code force=true}：
     * 用户已经看到设备失联，此时不能再被 5 分钟新鲜度或失败退避挡掉。
     */
    public static void maybeSync(Context context, boolean force) {
        syncInternal(context, force);
    }

    /** 用户主动触发（如首页下拉/刷新按钮）：忽略新鲜度判断。 */
    public static void syncNow(Context context) {
        syncInternal(context, true);
    }

    /**
     * 清除失败退避，允许立即重连（2026-12-12，WEAR-008）。
     *
     * <p>用于"确定的唤醒时机"：手机开始充电、用户点「立即同步」等。
     * 设备刚放上充电器时会立刻恢复 BLE 响应，此时不该还被 2–5 分钟退避挡着。</p>
     */
    public static void resetBackoffForWake() {
        consecutiveFailures = 0;
        nextAttemptAfterMs = 0L;
        Log.i(TAG, "backoff reset for wake");
    }

    private static synchronized void syncInternal(Context context, boolean force) {
        Log.i(TAG, "syncInternal force=" + force + " running=" + running + " pageVisible=" + ringPageVisible
                + " bleExclusive=" + bleExclusiveHold);
        if (running || bleExclusiveHold || RingBpMonitor.isMeasuring() || context == null) {
            // 明确记录让路原因：并发读数会踩坏 SDK 单例里的睡眠读状态，是"睡眠为空"的候选原因之一。
            Log.i(TAG, "skip: busy running=" + running + " bleExclusive=" + bleExclusiveHold
                    + " bpMeasuring=" + RingBpMonitor.isMeasuring() + " hasContext=" + (context != null));
            return;
        }
        if (shouldYieldToRingPage()) {
            Log.i(TAG, "skip: ring page visible (短时让路) sinceMs="
                    + (System.currentTimeMillis() - ringPageVisibleSince));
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
        String mac = RingConnectionState.lastMac(app);
        if (mac == null || mac.isEmpty()) {
            // 2026-12-13（REC-019）：lastMac 为空不一定"没有设备"。
            // 解绑/清列表/进程被杀后该值会丢，但用户可能仍持有已绑定设备。
            // 这里从本地设备列表恢复 active 设备并写回，让后台重连真正生效，
            // 否则「戴着设备不动」时断连后再也不会自动回来（用户实测的真实痛点）。
            mac = recoverMacFromList(app);
            if (mac != null && !mac.isEmpty()) {
                Log.i(TAG, "recover mac from device list=" + mac);
                RingConnectionState.setConnected(app, mac, RingConnectionState.deviceName());
            }
        }
        if (mac == null || mac.isEmpty()) {
            Log.i(TAG, "skip: no mac");
            return;
        }
        // 2026-12-11 硬规则：后台静默同步也必须过归属校验。
        // 另一台手机（安卓/鸿蒙）即使从云端恢复了同一个绑定，只要不是原手机，
        // binding-status 会返回 bound_to_other_phone，这里必须直接放弃连接。
        if (!RingOwnershipGuard.isRecentlyVerified(app, mac)) {
            if (ownershipChecking) {
                Log.i(TAG, "skip: ownership check already in flight");
                return;
            }
            ownershipChecking = true;
            final boolean forceSync = force;
            final String guardMac = mac;
            Log.i(TAG, "ownership check before silent sync mac=" + mac);
            RingOwnershipGuard.check(app, mac, new RingOwnershipGuard.Callback() {
                @Override public void onAllowed() {
                    ownershipChecking = false;
                    Log.i(TAG, "ownership ok, continue sync mac=" + guardMac);
                    syncInternal(app, forceSync);
                }

                @Override public void onBlocked(String message) {
                    ownershipChecking = false;
                    Log.w(TAG, "ownership blocked, stop silent sync mac=" + guardMac
                            + " reason=" + message);
                    RingSessionGuard.onLogout(app);
                }

                @Override public void onUnavailable(String message) {
                    // 2026-12-12：网络抖动只跳过本轮，**绝不**清绑定/token。
                    // 旧实现走 onBlocked → onLogout，一次断网就把用户设备解绑，用户看到"老是同步不上"。
                    ownershipChecking = false;
                    Log.w(TAG, "ownership check unavailable, skip this round mac=" + guardMac
                            + " reason=" + message);
                }
            });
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
        // 2026-12-12 真机修正：force 只能突破"5 分钟新鲜度"，不能突破"刚刚同步过 60 秒"。
        // 否则首页 15 秒首轮轮询会立刻再跑一次完整会话（实测 16:49:10 成功后 16:49:18 又跑一遍）。
        if (force && connected && lastSync > 0 && now - lastSync < FORCE_FLOOR_MS) {
            Log.i(TAG, "skip: force floor, just synced ageMs=" + (now - lastSync));
            return;
        }
        if (!connected) {
            Log.i(TAG, "connection lost (dataAgeMs=" + (now - lastSync)
                    + "), proactive reconnect");
        }
        // 断连时不得被"5 分钟最小间隔"与退避**同时**挡住。
        //
        // 2026-12-12 修复：原条件是 `now - lastAttemptMs < MIN_INTERVAL_MS && now < nextAttemptAfterMs`，
        // 两个条件用 && 连接 → 只要退避已到期（now >= nextAttemptAfterMs）整句恒为 false，
        // 于是「5 分钟最小间隔」实际从未生效；反过来退避未到期时又要等满 5 分钟才重试，
        // 用户看到的就是"设备明明在身边，却十几分钟不同步"。
        // 正确口径：退避未到期 → 等退避（最多 5 分钟）；退避已到期 → 只受最小间隔约束。
        if (!connected && !force) {
            if (nextAttemptAfterMs > now) {
                Log.i(TAG, "skip: backoff remainingMs=" + (nextAttemptAfterMs - now)
                        + " failures=" + consecutiveFailures);
                return;
            }
            if (lastAttemptMs > 0 && now - lastAttemptMs < MIN_INTERVAL_MS) {
                Log.i(TAG, "skip: disconnected interval, lastAttemptAgeMs=" + (now - lastAttemptMs));
                return;
            }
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
                            Log.i(TAG, "connectState code=" + code + " (" + Code.toString(code) + ")");
                            if (code != Code.REQUEST_SUCCESS) fail("连接智能穿戴设备失败 code=" + code);
                            // 成功后等 notifyState → confirmPassword
                        }
                    }, new INotifyResponse() {
                        @Override public void notifyState(int state) {
                            Log.i(TAG, "notifyState=" + state + " (" + Code.toString(state) + ")");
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
            }, pwdListener, functionListener, socialListener,
                    DevicePwdStore.get(app, mac), true);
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
                        // 同步恢复：清掉「长时间未同步」提醒与失败标记（2026-12-12）
                        try { WearableAlertNotifier.clearSyncLost(app); } catch (Throwable ignored) { }
                        try { WearableAlertNotifier.clearDeviceAsleep(app); } catch (Throwable ignored) { }
                        try { new RingDeviceStore(app).clearSyncFailure(); } catch (Throwable ignored) { }
                        // task-30：设备数据已更新，清掉兜底缓存与页面快照，避免继续展示同步前的旧记录。
                        WearableLatest.invalidate();
                        LastKnownStore.invalidateWearable(app);
                        Intent intent = new Intent(ACTION_RING_SYNCED);
                        intent.setPackage(app.getPackageName());
                        app.sendBroadcast(intent);
                        // 统一刷新总线：下钻页（指标详情/更多指标/健康状态/档案/体质分析）
                        // 与首页共用同一个"数据已变"信号，避免首页新、详情旧。
                        WearableRefreshBus.notifyChanged(app, "sync");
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

    /** 上报指标类型列表（是否含 sleep 是"读到但没上报/被去重"的关键证据）。 */    private static String metricTypes(JSONArray metrics) {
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
                        WearableRefreshBus.notifyChanged(app, "sync");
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
                        WearableRefreshBus.notifyChanged(app, "sync");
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

    /**
     * 这条失败是否像"设备休眠/死机"（而不是离开范围、蓝牙关闭、密码错、账号问题）。
     *
     * <p>真机特征：连上之后首条指令 11–13ms 内返回 {@code code=-1}（`REQUEST_FAILED`），
     * 说明 GATT 通道已失效但连接握手却是成功的 —— 这才是"设备睡死了"。
     * 这种情况用"检查是否没电"的老文案会误导用户；应直接告诉他"放上充电器唤醒"。</p>
     *
     * <p>2026-12-12 订正：`code=-2` 是 {@code REQUEST_CANCELED}（请求被取消），
     * 常见于用户走远/App 被杀/被新一轮连接顶掉，**不是**设备休眠，
     * 绝不能据此弹"请放上充电器"。超距其实会表现为握手超时（`REQUEST_TIMEDOUT=-7`）或直接失败。</p>
     */
    private static boolean isLikelyDeviceAsleep(String message) {
        if (message == null) return false;
        String text = message.toLowerCase(java.util.Locale.ROOT);
        // 只认"已连上但指令写不进去"这一类：write failed / 读数中断。
        // 显式排除"连接失败 code=-2/-7"这类属于范围/取消/超时的场景。
        if (text.contains("连接智能穿戴设备失败") || text.contains("connect")) {
            return false;
        }
        return text.contains("write failed")
                || text.contains("readbattery")
                || text.contains("读数中断");
    }

    private static void fail(String message) {
        running = false;
        MAIN.removeCallbacks(WATCHDOG);
        consecutiveFailures++;
        // 2026-12-12（WEAR-008 真机证据）：设备刚被充电器唤醒时，第一次连不上是常态。
        // 前两次改为 8 秒后快重试，抓住"设备刚恢复"的窗口；之后才走 2min / 5min 退避。
        boolean quickRetry = consecutiveFailures <= QUICK_RETRY_MAX;
        long backoff = quickRetry
                ? QUICK_RETRY_MS
                : (consecutiveFailures >= 3 ? BACKOFF_REPEAT_MS : BACKOFF_FIRST_MS);
        nextAttemptAfterMs = System.currentTimeMillis() + backoff;
        // 2026-12-12：把失败写进本地存储，UI 才能显示「一直在重试但没成功」，
        // 而不是拿 6 小时前的时间冒充当前状态。
        try {
            if (lastContext != null) {
                new RingDeviceStore(lastContext).saveSyncFailure(message);
                Intent failed = new Intent(ACTION_RING_SYNC_FAILED);
                failed.setPackage(lastContext.getPackageName());
                lastContext.sendBroadcast(failed);
            }
        } catch (Throwable ignored) {
        }
        Log.w(TAG, "auto sync failed #" + consecutiveFailures + ": " + message
                + " backoffMs=" + backoff + " quickRetry=" + quickRetry
                + " nextAttemptAt=" + nextAttemptAfterMs);
        // 首次连接失败多半就是"设备休眠/死机"，用专门的文案提示用户去充电唤醒。
        try {
            if (lastContext != null && isLikelyDeviceAsleep(message)) {
                WearableAlertNotifier.notifyDeviceAsleep(lastContext);
            }
        } catch (Throwable ignored) {
        }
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
        // 2026-12-12 真机修正：快重试必须**真正排程**，否则只是把退避时间设成 8 秒、
        // 却仍要等 HealthMonitorService 的 60 秒 tick 才会重试——"快重试"等于没做。
        // 实测 18:31:15 失败后 nextAttemptAt 只差 8 秒，但下一轮 tick 在 60 秒后，
        // 设备早已再次睡下去。这里用 MAIN.postDelayed 在 8 秒后主动重连一次。
        if (quickRetry && lastContext != null) {
            final Context retryCtx = lastContext;
            MAIN.removeCallbacks(QUICK_RETRY_TASK);
            MAIN.postDelayed(QUICK_RETRY_TASK, QUICK_RETRY_MS);
            QUICK_RETRY_TASK_CONTEXT = retryCtx;
            Log.i(TAG, "quick retry scheduled in " + QUICK_RETRY_MS + "ms (attempt #"
                    + (consecutiveFailures + 1) + ")");
        } else {
            Log.i(TAG, "disconnect done after failure, backoff=" + backoff + "ms");
        }
    }

    /** 快重试任务：8 秒后主动重连一次（真机已证明不排程就等于没做）。 */
    private static final Runnable QUICK_RETRY_TASK = new Runnable() {
        @Override public void run() {
            Context ctx = QUICK_RETRY_TASK_CONTEXT;
            if (ctx == null) return;
            Log.i(TAG, "quick retry fire");
            // force=true：允许突破退避（它本来就是为这一轮设的）。
            syncInternal(ctx, true);
        }
    };
    private static volatile Context QUICK_RETRY_TASK_CONTEXT;

    /**
     * 从已绑定设备列表恢复一个可重连的 MAC（REC-019）。
     *
     * <p>优先 active 设备；其次任一已绑定设备。未绑定（无 device_id）的不参与，
     * 避免自动去连一台没绑定过的设备。</p>
     */
    private static String recoverMacFromList(Context app) {
        try {
            String active = WearableDeviceList.activeMac(app);
            org.json.JSONArray list = WearableDeviceList.list(app);
            String fallback = "";
            for (int i = 0; i < list.length(); i++) {
                org.json.JSONObject item = list.optJSONObject(i);
                if (item == null) continue;
                if (!WearableDeviceList.isBound(item)) continue;
                String mac = item.optString("mac", "");
                if (mac == null || mac.isEmpty()) continue;
                if (active != null && !active.isEmpty() && active.equalsIgnoreCase(mac)) {
                    return mac;
                }
                if (fallback.isEmpty()) fallback = mac;
            }
            return fallback;
        } catch (Throwable e) {
            Log.w(TAG, "recoverMacFromList failed: " + e.getMessage());
            return "";
        }
    }

}

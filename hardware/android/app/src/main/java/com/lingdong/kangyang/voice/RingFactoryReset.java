package com.lingdong.kangyang.voice;

import android.content.Context;
import android.util.Log;

/**
 * 设备端「清空数据 / 恢复出厂」指令下发（2026-12-12 新功能 2）。
 *
 * <p>用户要求：支持“解绑并清除历史数据”，清的是**设备里的数据**，不是 App 记录。
 *
 * <p>各平台能力（2026-12-12 用 javap 实测 AAR，见 docs/device-unbind-and-factory-reset-2026-12-12.md）：
 * <ul>
 *   <li>{@code veepoo}（IZ18）/ {@code band}（C16）：{@code VPOperateManager.clearDeviceData(IBleWriteResponse)}
 *       只有写回调，回调成功 ≠ 已清完；设备随后自动关机。</li>
 *   <li>{@code yucheng}（玉成 YC）：{@code YCBTClient.settingRestoreFactory(BleDataResponse)}；
 *       {@code onDataResponse} 的 code 具体成功值**未真机验证**，因此只报“已下发/写失败”，
 *       不把未知 code 当作 cleared。</li>
 *   <li>{@code coolwear}（K6）：{@code sendClearData()} 无回调 → 只能写 failed 或 no_response。</li>
 * </ul>
 *
 * <p>回执口径（与后端 confirm 的 clear_result 一致）：
 * cleared / write_failed / no_response / unsupported。
 * <b>绝不</b>在没收到确认时回报 cleared。
 */
final class RingFactoryReset {

    private static final String TAG = "RingFactoryReset";

    interface Callback {
        /**
         * @param result cleared | write_failed | no_response | unsupported
         * @param detail 便于排查的说明（写进后端审计）
         */
        void onResult(String result, String detail);
    }

    static final String CLEARED = "cleared";
    static final String WRITE_FAILED = "write_failed";
    static final String NO_RESPONSE = "no_response";
    static final String UNSUPPORTED = "unsupported";

    private RingFactoryReset() {
    }

    /**
     * 各平台清除指令的**统一超时**（毫秒）。
     *
     * <p>2026-12-13（REC-016，用户实测「点了清除没反应、设备没移除」）：
     * 厂商 SDK 的清除回调都依赖 BLE 通道；设备已断连/休眠时**回调永远不来**，
     * 于是 `callback.onResult` 永不执行 → 上层 `doUnbindRing` 永不调用 →
     * 整个解绑流程彻底卡死（用户看到的就是「点了没反应」）。
     *
     * <p>这里用一次性超时兜底：超时即按 `no_response` 回报，
     * 让上层照常完成「解绑 + 清本地 + 清后端密码 + 刷新列表」，
     * 不因为设备不可达而把解绑本身也一起卡住。
     */
    private static final long CLEAR_TIMEOUT_MS = 8_000L;

    /** 保证回调只触发一次（超时与真实回执可能竞争）。 */
    private static Callback once(final Callback callback) {
        final java.util.concurrent.atomic.AtomicBoolean done =
                new java.util.concurrent.atomic.AtomicBoolean(false);
        return (result, detail) -> {
            if (done.compareAndSet(false, true)) {
                callback.onResult(result, detail);
            }
        };
    }

    /** 按平台下发清除；不认识的平台直接 unsupported，不做任何猜测性调用。 */
    static void run(Context context, String platform, Callback callback) {
        String key = platform == null ? "" : platform.trim().toLowerCase();
        // 先加超时兜底，再下发；谁先到用谁
        final Callback safe = once(callback);
        final android.os.Handler handler = new android.os.Handler(
                android.os.Looper.getMainLooper());
        handler.postDelayed(() -> {
            Log.w(TAG, "clear timeout platform=" + key + " after " + CLEAR_TIMEOUT_MS + "ms");
            safe.onResult(NO_RESPONSE,
                    "清除指令 " + (CLEAR_TIMEOUT_MS / 1000) + " 秒内无回执（设备可能已断连/休眠）");
        }, CLEAR_TIMEOUT_MS);
        try {
            switch (key) {
                case "veepoo":
                case "band":
                    clearVeepoo(context, safe);
                    return;
                case "yucheng":
                    clearYucheng(safe);
                    return;
                case "coolwear":
                    clearCoolwear(safe);
                    return;
                default:
                    safe.onResult(UNSUPPORTED, "平台 " + platform + " 没有设备端清除能力");
            }
        } catch (Throwable error) {
            // 厂商 SDK 可能在类加载阶段就抛错（AAR 缺失/签名不符），必须兜住而不是崩溃
            Log.w(TAG, "factory reset failed platform=" + platform, error);
            safe.onResult(WRITE_FAILED, "调用 SDK 异常：" + error.getClass().getSimpleName());
        }
    }

    // ------------------------------------------------------------------
    // Veepoo（IZ18 戒指 / C16 手环）
    // ------------------------------------------------------------------

    private static void clearVeepoo(Context context, final Callback callback) {
        try {
            final com.veepoo.protocol.VPOperateManager manager =
                    com.veepoo.protocol.VPOperateManager.getInstance();
            manager.init(context.getApplicationContext());
            manager.clearDeviceData(new com.veepoo.protocol.listener.base.IBleWriteResponse() {
                @Override
                public void onResponse(int code) {
                    // code == Code.REQUEST_SUCCESS(0) 只代表“指令写入成功”，
                    // 设备随后自动关机，SDK 无法确认是否真的清完。
                    if (code == 0) {
                        Log.i(TAG, "veepoo clearDeviceData written ok");
                        callback.onResult(NO_RESPONSE, "Veepoo 写回调 code=0（设备将关机，无法确认结果）");
                    } else {
                        Log.w(TAG, "veepoo clearDeviceData failed code=" + code);
                        callback.onResult(WRITE_FAILED, "Veepoo 写回调 code=" + code);
                    }
                }
            });
        } catch (Throwable error) {
            Log.w(TAG, "veepoo clearDeviceData unavailable", error);
            callback.onResult(WRITE_FAILED, "Veepoo SDK 不可用：" + error.getClass().getSimpleName());
        }
    }

    // ------------------------------------------------------------------
    // 玉成 YC
    // ------------------------------------------------------------------

    private static void clearYucheng(final Callback callback) {
        try {
            com.yucheng.ycbtsdk.YCBTClient.settingRestoreFactory(
                    new com.yucheng.ycbtsdk.response.BleDataResponse() {
                        @Override
                        public void onDataResponse(int code, float ratio, java.util.HashMap result) {
                            // 该 SDK 的成功 code 未真机验证：只有明确 ACK 才报 no_response，
                            // 其余一律按“未确认”处理，不冒充 cleared。
                            Log.i(TAG, "yucheng restoreFactory code=" + code + " ratio=" + ratio);
                            callback.onResult(NO_RESPONSE,
                                    "玉成 restoreFactory 回执 code=" + code + "（成功码未验证）");
                        }
                    });
        } catch (Throwable error) {
            Log.w(TAG, "yucheng settingRestoreFactory unavailable", error);
            callback.onResult(WRITE_FAILED, "玉成 SDK 不可用：" + error.getClass().getSimpleName());
        }
    }

    // ------------------------------------------------------------------
    // CoolWear K6
    // ------------------------------------------------------------------

    private static void clearCoolwear(final Callback callback) {
        try {
            // DATA_TYPE_CLEAN_DATA(207)。官方 README 的入口写法；无返回值、无回调。
            ce.com.cenewbluesdk.proxy.sdkhelper.BluetoothHelper
                    .getInstance().getSendBlueData().sendClearData();
            Log.i(TAG, "coolwear sendClearData written");
            callback.onResult(NO_RESPONSE, "K6 sendClearData 已下发（接口无回调）");
        } catch (Throwable error) {
            Log.w(TAG, "coolwear sendClearData unavailable", error);
            callback.onResult(WRITE_FAILED, "K6 SDK 不可用：" + error.getClass().getSimpleName());
        }
    }
}

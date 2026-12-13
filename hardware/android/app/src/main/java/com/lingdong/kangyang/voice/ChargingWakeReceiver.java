package com.lingdong.kangyang.voice;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.util.Log;

/**
 * 充电唤醒接收器（2026-12-12，WEAR-008）。
 *
 * <p>真实证据：黄磊的 IZ18 会周期性"失联"——第一条 BLE 指令就返回 {@code code=-1}
 * （11–13ms 内失败，GATT 写通道已失效），App 读不到任何数据，用户形容"像死机了"。
 * 但**把戒指放上充电器就立刻恢复**。也就是说设备固件在低电/休眠/看门狗状态下关掉了 BLE 响应，
 * 充电这个动作会把它唤醒。</p>
 *
 * <p>既然"充电"是确定有效的唤醒手段，那就应该把它变成**主动的恢复触发点**：
 * 手机一旦开始充电（用户很可能同时把戒指放到充电座上），立即清掉失败退避并强制重连一次，
 * 而不是干等 2–5 分钟退避或 60 秒巡检。</p>
 *
 * <p>约定：只在"已绑定设备 + 当前确实未连接/刚失败"时才触发，避免每次充电都无谓连一次 BLE。</p>
 */
public final class ChargingWakeReceiver extends BroadcastReceiver {
    private static final String TAG = "ChargingWake";

    @Override
    public void onReceive(Context context, Intent intent) {
        if (context == null || intent == null) return;
        String action = intent.getAction();
        boolean charging;
        if (Intent.ACTION_POWER_CONNECTED.equals(action)) {
            charging = true;
        } else if (Intent.ACTION_POWER_DISCONNECTED.equals(action)) {
            charging = false;
        } else {
            return;
        }
        if (!charging) {
            Log.d(TAG, "power disconnected, ignore");
            return;
        }
        try {
            RingDeviceStore store = new RingDeviceStore(context);
            if (!store.isBound()) {
                Log.d(TAG, "power connected but no bound device, ignore");
                return;
            }
            // 已经连着且数据新鲜时不必打扰（可能只是手机在充电）。
            boolean connected = RingConnectionState.isConnected();
            long lastSync = store.lastSyncAt();
            boolean fresh = lastSync > 0
                    && System.currentTimeMillis() - lastSync < WearableFreshness.FRESH_MS;
            if (connected && fresh) {
                Log.d(TAG, "power connected, device already fresh, skip");
                return;
            }
            Log.i(TAG, "power connected -> wake wearable sync"
                    + " connected=" + connected + " lastSyncAgeMs="
                    + (lastSync <= 0 ? -1 : System.currentTimeMillis() - lastSync));
            // 清掉退避，让 force 重连不被"刚失败过"挡住。
            RingAutoSync.resetBackoffForWake();
            RingAutoSync.maybeSync(context.getApplicationContext(), true);
        } catch (Throwable e) {
            Log.w(TAG, "charging wake failed: " + e.getMessage());
        }
    }
}

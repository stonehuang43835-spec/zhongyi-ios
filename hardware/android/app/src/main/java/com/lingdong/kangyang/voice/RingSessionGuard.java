package com.lingdong.kangyang.voice;

import android.content.Context;
import android.util.Log;

/**
 * 智能穿戴设备会话归属守卫（task-57，P0 安全）。
 *
 * <p>解决两类风险：</p>
 * <ul>
 *   <li>登出/切换账号后本地仍保留旧账号的 deviceId/ingestToken/MAC → 新账号可能接续使用；</li>
 *   <li>后台自动同步使用旧 MAC/旧 token 静默连接（已绑其他账户的）设备。</li>
 * </ul>
 *
 * <p>约定：登出时清除本地绑定并断开 BLE；登录/回前台时校验本地绑定成员与当前登录成员，
 * 不一致立即清除；绑定成员一致时调用 binding-status 复核设备归属。</p>
 */
public final class RingSessionGuard {
    private static final String TAG = "RingGuard";
    private static String lastCheckedMember;

    private RingSessionGuard() {
    }

    /** 登出/切换账号：断开 BLE、清空本地绑定（deviceId/ingestToken/MAC/同步基线）。 */
    public static void onLogout(Context context) {
        if (context == null) return;
        try {
            RingAutoSync.disconnectQuietly(context);
        } catch (Throwable ignored) {
        }
        RingConnectionState.clear(context);
        new RingDeviceStore(context).clearBinding();
        WearableDeviceList.clear(context);
        lastCheckedMember = null;
        Log.i(TAG, "logout: cleared local ring binding + disconnected");
    }

    /**
     * 登录/回到前台时校验：本地绑定成员与当前账号不一致 → 立即清除；
     * 一致 → 调 binding-status 复核设备归属（bound_to_other 则清除并断开）。
     *
     * <p>P0（2026-12-11）：即使本地没有 deviceId 绑定，只要多设备列表/连接状态里
     * 还残留上一账号的设备，也必须按当前成员裁剪，否则别人的 IZ18 会显示成"当前设备"。</p>
     */
    public static void onLogin(Context context) {
        if (context == null) return;
        WearableDeviceList.pruneByMember(context);
        RingDeviceStore store = new RingDeviceStore(context);
        if (!store.isBound()) return;
        String memberId = new SessionStore(context).memberId();
        if (memberId == null) memberId = "";
        if (memberId.equals(lastCheckedMember)) return;
        String boundMember = store.memberId();
        if (boundMember == null) boundMember = "";
        if (!boundMember.isEmpty() && !boundMember.equals(memberId)) {
            Log.w(TAG, "session member mismatch bound=" + boundMember + " current=" + memberId
                    + " -> clear local binding");
            onLogout(context);
            return;
        }
        final String mac = store.mac();
        if (mac == null || mac.isEmpty()) return;
        lastCheckedMember = memberId;
        RingOwnershipGuard.check(context, mac, new RingOwnershipGuard.Callback() {
            @Override public void onAllowed() {
                Log.i(TAG, "ownership verified mac=" + mac);
            }

            @Override public void onBlocked(String message) {
                Log.w(TAG, "ownership blocked mac=" + mac + " reason=" + message);
                onLogout(context);
            }

            @Override public void onUnavailable(String message) {
                // 网络失败不清绑定：下一轮自然重试。
                Log.w(TAG, "ownership check unavailable mac=" + mac + " reason=" + message);
            }
        });
    }

    /**
     * 后台静默自动同步前的同步守卫：本地必须存在与当前账号一致的绑定，
     * 且最近连接 MAC 与已保存绑定 MAC 一致；否则停止自动连接（不碰 BLE）。
     */
    public static boolean canSilentConnect(Context context) {
        if (context == null) return false;
        RingDeviceStore store = new RingDeviceStore(context);
        if (!store.isBound()) {
            String staleMac = RingConnectionState.lastMac(context);
            if (staleMac != null && !staleMac.isEmpty()) {
                Log.i(TAG, "silent connect blocked: no active binding but stale mac exists");
                RingConnectionState.clear(context);
            }
            return false;
        }
        String memberId = new SessionStore(context).memberId();
        if (memberId == null || memberId.isEmpty()) return false;
        String boundMember = store.memberId();
        if (!boundMember.isEmpty() && !boundMember.equals(memberId)) {
            Log.w(TAG, "silent connect blocked: member mismatch, clearing local binding");
            onLogout(context);
            return false;
        }
        String lastMac = RingConnectionState.lastMac(context);
        if (lastMac != null && !lastMac.isEmpty() && !lastMac.equalsIgnoreCase(store.mac())) {
            Log.w(TAG, "silent connect blocked: lastMac != bound mac, clearing connection state");
            RingConnectionState.clear(context);
            return false;
        }
        return true;
    }
}

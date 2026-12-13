package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;

/**
 * 智能穿戴设备（IZ18/Veepoo）连接状态。
 *
 * <p>会话内状态（本次进程是否已连接）用 volatile 静态字段；跨进程记住上次连接过的设备 MAC/名称，
 * 用于「我的」页展示和进入智能穿戴设备页时自动重连。之前连接状态只在智能穿戴设备页状态栏出现，
 * 用户退出页面/重开 App 就完全看不到是否连过，是本轮用户反馈「没发现连接」的直接原因。</p>
 */
public final class RingConnectionState {
    private static final String PREF = "ring_connection";
    private static final String KEY_MAC = "last_mac";
    private static final String KEY_NAME = "last_name";
    private static final String KEY_PAIRED = "paired";

    private static volatile boolean sessionConnected;
    private static volatile String sessionMac;
    private static volatile String sessionName;

    private RingConnectionState() {
    }

    public static synchronized void load(Context context) {
        try {
            SharedPreferences sp = prefs(context);
            sessionMac = sp.getString(KEY_MAC, null);
            sessionName = sp.getString(KEY_NAME, null);
        } catch (Throwable ignored) {
        }
    }

    /** BLE 连接 + 密码校验成功后调用。 */
    /** 退出登录/解绑：清空连接记录，避免新账号沿用旧智能穿戴设备状态。 */
    public static synchronized void clear(Context context) {
        sessionConnected = false;
        sessionMac = null;
        sessionName = null;
        try {
            prefs(context).edit().clear().apply();
        } catch (Throwable ignored) {
        }
    }

    public static synchronized void setConnected(Context context, String mac, String name) {
        sessionConnected = true;
        if (mac != null && !mac.isEmpty()) sessionMac = mac;
        if (name != null && !name.isEmpty()) sessionName = name;
        try {
            prefs(context).edit()
                    .putString(KEY_MAC, sessionMac)
                    .putString(KEY_NAME, sessionName)
                    .putBoolean(KEY_PAIRED, true)
                    .apply();
        } catch (Throwable ignored) {
        }
    }

    /**
     * 记住云端恢复/历史绑定过的设备（未实际连接）。
     *
     * <p>换新手机后 {@link RingDeviceRestore} 从后端恢复绑定：只用 MAC/名称做"曾配对"记录，
     * sessionConnected 保持 false，避免 UI 误显示"已连接"；随后由 RingAutoSync 静默重连。</p>
     */
    public static synchronized void setRemembered(Context context, String mac, String name) {
        sessionConnected = false;
        if (mac != null && !mac.isEmpty()) sessionMac = mac;
        if (name != null && !name.isEmpty()) sessionName = name;
        if (context == null) return;
        try {
            prefs(context).edit()
                    .putString(KEY_MAC, sessionMac)
                    .putString(KEY_NAME, sessionName)
                    .putBoolean(KEY_PAIRED, true)
                    .apply();
        } catch (Throwable ignored) {
        }
    }

    /** 连接失败/断开/超时时调用。保留 lastMac，便于下次自动重连。 */
    public static synchronized void setDisconnected(Context context) {
        sessionConnected = false;
        try {
            if (context != null) {
                prefs(context).edit().putBoolean(KEY_PAIRED, true).apply();
            }
        } catch (Throwable ignored) {
        }
    }

    /** 当前/上次连接设备名（如 IZ18、C16；用于产品展示，不写死型号）。 */
    public static String deviceName() {
        return sessionName == null || sessionName.isEmpty() ? "灵动设备" : sessionName;
    }

    public static boolean isConnected() {
        return sessionConnected;
    }

    /** 曾经成功配对过（含上次会话）。用于跳过「搜索并连接」引导弹框。 */
    public static boolean isPaired(Context context) {
        if (sessionConnected) return true;
        if (sessionMac != null && !sessionMac.isEmpty()) return true;
        try {
            return prefs(context).getBoolean(KEY_PAIRED, false);
        } catch (Throwable ignored) {
            return false;
        }
    }

    public static String lastMac(Context context) {
        if (sessionMac == null) load(context);
        return sessionMac;
    }

    public static String lastName(Context context) {
        if (sessionName == null) load(context);
        return sessionName;
    }

    public static String displayName(Context context) {
        String name = lastName(context);
        return name == null || name.isEmpty() ? "智能穿戴设备" : name;
    }

    private static SharedPreferences prefs(Context context) {
        return context.getSharedPreferences(PREF, Context.MODE_PRIVATE);
    }
}

package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;
import android.util.Log;

/**
 * 穿戴设备身份门面（2026-12-13，REC-029）。
 *
 * <p><b>为什么要有这个类</b>：用户反馈「IZ18 怎么和玉成扯上关系了，每个穿戴设备，
 * 不要彼此混淆」。根因是历史实现把「当前设备」当成全局单值
 * （`RingDeviceStore` / `RingConnectionState` / `connectingMac`），
 * 多台设备（IZ18 / 玉成 YC / CoolWear K6）共用同一槽位，切设备必然互相覆盖。
 *
 * <p><b>硬规则</b>：任何与"设备是谁"相关的信息（名称、画像、平台、绑定 id）
 * <b>必须按 MAC 分槽存放与读取</b>，禁止再从全局单值推断。
 * 全局单值只允许表示"当前选中哪一台"这一指针语义。
 */
public final class DeviceIdentity {
    private static final String TAG = "DeviceIdentity";
    private static final String PREF = "device_identity";

    private DeviceIdentity() {
    }

    private static SharedPreferences prefs(Context context) {
        return context.getApplicationContext()
                .getSharedPreferences(PREF, Context.MODE_PRIVATE);
    }

    private static String key(String mac, String field) {
        String m = mac == null ? "" : mac.trim().toUpperCase();
        return m + "|" + field;
    }

    /** 记录一台设备的身份。平台值：veepoo / yucheng / coolwear / unknown。 */
    public static synchronized void save(Context context, String mac,
                                         String platform, String profileId, String name) {
        if (context == null || mac == null || mac.trim().isEmpty()) return;
        try {
            prefs(context).edit()
                    .putString(key(mac, "platform"), platform == null ? "" : platform)
                    .putString(key(mac, "profile_id"), profileId == null ? "" : profileId)
                    .putString(key(mac, "name"), name == null ? "" : name)
                    .apply();
            Log.i(TAG, "saved identity mac=" + mac + " platform=" + platform
                    + " profile=" + profileId + " name=" + name);
        } catch (Throwable e) {
            Log.w(TAG, "save failed: " + e.getMessage());
        }
    }

    public static String platform(Context context, String mac) {
        return get(context, mac, "platform");
    }

    public static String profileId(Context context, String mac) {
        return get(context, mac, "profile_id");
    }

    public static String name(Context context, String mac) {
        return get(context, mac, "name");
    }

    private static String get(Context context, String mac, String field) {
        if (context == null || mac == null || mac.trim().isEmpty()) return "";
        try {
            String v = prefs(context).getString(key(mac, field), "");
            return v == null ? "" : v;
        } catch (Throwable e) {
            return "";
        }
    }

    /**
     * 这台设备是否需要「设备密码」流程。
     *
     * <p>只有 Veepoo（IZ18/C16）有密码接口；玉成 YC / CoolWear K6 没有，
     * 不能拿它们的"校验失败"当作密码错误（那会把用户永远挡在门外）。</p>
     */
    public static boolean requiresPassword(Context context, String mac) {
        String platform = platform(context, mac);
        if (platform == null || platform.isEmpty()) {
            // 未知平台：按 MAC 前缀做保守判断，其余一律当作需要（走 Veepoo 路径）
            return true;
        }
        return "veepoo".equalsIgnoreCase(platform);
    }

    /** 清理某台设备的身份（解绑后调用）。 */
    public static synchronized void clear(Context context, String mac) {
        if (context == null || mac == null || mac.trim().isEmpty()) return;
        try {
            SharedPreferences.Editor editor = prefs(context).edit();
            for (String field : new String[]{"platform", "profile_id", "name"}) {
                editor.remove(key(mac, field));
            }
            editor.apply();
            Log.i(TAG, "cleared identity mac=" + mac);
        } catch (Throwable e) {
            Log.w(TAG, "clear failed: " + e.getMessage());
        }
    }
}

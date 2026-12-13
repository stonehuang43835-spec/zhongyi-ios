package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;

/**
 * 设备连接密码本地缓存（2026-12-11，P0 安全）。
 *
 * <p>背景：Veepoo 类设备出厂密码固定 0000，任何 App 都能用 0000 连上已绑定设备。
 * 方案：首次绑定后强制用户设置 4 位新密码，由 {@code modifyDevicePwd} 写入设备固件；
 * 本类缓存该密码，供 {@link RingAutoSync} / 连接页使用，后端 {@code device_meta.device_pwd}
 * 作为换机恢复来源。</p>
 *
 * <p>缓存按 MAC 区分：换设备不会串用密码。</p>
 */
public final class DevicePwdStore {
    private static final String PREF = "device_pwd";
    private static final String KEY_PREFIX = "mac:";
    /** 出厂默认密码；未改密码的设备用它连接。 */
    public static final String FACTORY_PWD = "0000";

    private DevicePwdStore() {
    }

    private static SharedPreferences prefs(Context context) {
        return context.getApplicationContext().getSharedPreferences(PREF, Context.MODE_PRIVATE);
    }

    private static String key(String mac) {
        return KEY_PREFIX + (mac == null ? "" : mac.trim().toUpperCase());
    }

    /** 读取该设备密码；未设置过返回出厂密码 0000（保持向后兼容）。 */
    public static String get(Context context, String mac) {
        if (context == null) return FACTORY_PWD;
        String value = prefs(context).getString(key(mac), "");
        return value != null && value.length() == 4 ? value : FACTORY_PWD;
    }

    /** 是否已完成「非出厂密码」设置。 */
    public static boolean isConfigured(Context context, String mac) {
        if (context == null) return false;
        String value = prefs(context).getString(key(mac), "");
        return value != null && value.length() == 4 && !FACTORY_PWD.equals(value);
    }

    public static void save(Context context, String mac, String password) {
        if (context == null || mac == null || mac.trim().isEmpty()) return;
        if (password == null || password.length() != 4 || !password.matches("\\d{4}")) return;
        prefs(context).edit().putString(key(mac), password).apply();
    }

    public static void clear(Context context, String mac) {
        if (context == null || mac == null) return;
        prefs(context).edit().remove(key(mac)).apply();
    }

    /** 校验 4 位纯数字且不能是出厂密码。 */
    public static String validate(String password) {
        if (password == null) return "请输入 4 位数字密码";
        String value = password.trim();
        if (!value.matches("\\d{4}")) return "密码必须是 4 位数字";
        if (FACTORY_PWD.equals(value)) return "不能使用出厂密码 0000，请设置其他 4 位数字";
        return "";
    }

    /**
     * 记录用户**主动跳过**了某台设备的密码设置（2026-12-13，REC-034）。
     *
     * <p>用户跳过是明确意图，必须被记住，否则每次回到前台又弹一次，
     * 形成"跳过→又弹出→再跳过"的死循环，App 完全无法使用。
     * 记录后 7 天内不再自动拉起该设备的设置页；设备密码成功写入时清除。</p>
     */
    public static void markSkipped(Context context, String mac) {
        if (context == null || mac == null || mac.isEmpty()) return;
        try {
            prefs(context).edit()
                    .putLong("skipped_at:" + mac.trim().toUpperCase(),
                            System.currentTimeMillis())
                    .apply();
        } catch (Throwable ignored) {
        }
    }

    /** 该设备的密码引导是否处于"用户已跳过"的有效期（7 天）内。 */
    public static boolean isSkippedRecently(Context context, String mac) {
        if (context == null || mac == null || mac.isEmpty()) return false;
        try {
            long at = prefs(context).getLong("skipped_at:" + mac.trim().toUpperCase(), 0L);
            if (at <= 0) return false;
            return System.currentTimeMillis() - at < 7L * 24 * 60 * 60 * 1000;
        } catch (Throwable e) {
            return false;
        }
    }

    /** 密码写入成功后清除"已跳过"记录，恢复正常的引导。 */
    public static void clearSkipped(Context context, String mac) {
        if (context == null || mac == null || mac.isEmpty()) return;
        try {
            prefs(context).edit()
                    .remove("skipped_at:" + mac.trim().toUpperCase())
                    .apply();
        } catch (Throwable ignored) {
        }
    }

}

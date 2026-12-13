package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;

import java.util.UUID;

/**
 * 手机安装标识（2026-12-11，硬规则）。
 *
 * <p>一台穿戴设备只允许绑定一台手机，与系统无关（安卓/鸿蒙/iOS 一视同仁）。
 * 后端在绑定时记录本机的 install_id；其他手机（即使同一账号）再连接会被拒绝，
 * 必须先在原手机解绑。</p>
 *
 * <p>标识在首次启动生成并持久化；卸载重装会重新生成，属于「换手机」场景，
 * 需要用户在原设备页主动解绑。</p>
 */
public final class InstallId {
    private static final String PREF = "install_identity";
    private static final String KEY = "install_id";
    private static volatile String cached;

    private InstallId() {
    }

    public static String get(Context context) {
        if (cached != null && !cached.isEmpty()) return cached;
        if (context == null) return "";
        SharedPreferences prefs = context.getApplicationContext()
                .getSharedPreferences(PREF, Context.MODE_PRIVATE);
        String value = prefs.getString(KEY, "");
        if (value == null || value.trim().isEmpty()) {
            value = "and-" + UUID.randomUUID().toString().replace("-", "");
            prefs.edit().putString(KEY, value).apply();
        }
        cached = value;
        return value;
    }

    /** 退出登录/换账号不清除：它代表"这台手机"，不是账号。 */
    public static void ensure(Context context) {
        get(context);
    }
}

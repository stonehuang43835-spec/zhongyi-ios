package com.lingdong.kangyang.voice;

import android.content.Context;
import android.net.Uri;

import org.json.JSONObject;

/**
 * 设备密码补设检查（2026-12-11，P0 安全）。
 *
 * <p>出厂密码 0000 是公开值，别的 App 也能连上已绑定设备。绑定后必须让用户设置
 * 4 位新密码并写入固件；本类在登录/回前台时向后端确认是否还有
 * 「已绑定但未设置密码」的设备，有则强制拉起设置页。</p>
 *
 * <p>这样即使设置页被强杀/跳过，下次进入 App 仍会补上，保证规则不被绕过。</p>
 */
public final class DevicePwdGuard {
    private static final String TAG = "DevicePwdGuard";
    private static long lastCheckedMs;
    private static final long MIN_INTERVAL_MS = 60 * 1000L;
    private static boolean checking;

    private DevicePwdGuard() {
    }

    public static void check(Context context) {
        if (context == null || checking) return;
        String memberId = new SessionStore(context).memberId();
        if (memberId == null || memberId.isEmpty()) return;
        // 通用更新提示优先级更高：更新提示显示期间不得抢占前台，否则用户看不到新版本。
        // 等提示关闭后由 retryAfterUpdatePrompt() 重新检查。
        if (UpdateManager.isPromptActive()) {
            android.util.Log.i(TAG, "update prompt active, defer device pwd check");
            return;
        }
        long now = System.currentTimeMillis();
        if (now - lastCheckedMs < MIN_INTERVAL_MS) return;
        lastCheckedMs = now;
        checking = true;
        String url = "/api/v1/devices/password-pending?member_id=" + Uri.encode(memberId);
        final Context app = context.getApplicationContext();
        new ApiClient(context).get(url, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                checking = false;
                if (data == null || !data.optBoolean("pending", false)) return;
                String deviceId = data.optString("device_id", "");
                String mac = data.optString("external_id", "");
                String name = data.optString("name", "");
                // org.json 的 optString 遇到 JSON null 会返回字符串 "null"，必须显式排除，
                // 否则会拿一个假的 MAC 去拉起密码设置页（2026-12-13 修复）。
                if (mac == null || mac.isEmpty() || "null".equalsIgnoreCase(mac)) {
                    android.util.Log.w(TAG, "password-pending returned empty mac, skip");
                    return;
                }
                // 2026-12-13（REC-034）：用户主动跳过过的设备，7 天内不再自动拉起。
                // 否则"跳过→又弹→再跳过"会形成死循环，App 无法使用。
                if (DevicePwdStore.isSkippedRecently(app, mac)) {
                    android.util.Log.i(TAG, "device pwd skipped by user recently, mac=" + mac);
                    return;
                }
                android.util.Log.i(TAG, "device needs password setup mac=" + mac);
                try {
                    app.startActivity(DevicePwdSetupActivity.intent(
                            app, mac, deviceId, name, true)
                            .addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK));
                } catch (Throwable e) {
                    android.util.Log.w(TAG, "cannot open pwd setup: " + e);
                }
            }

            @Override public void onError(String message) {
                checking = false;
                android.util.Log.w(TAG, "password-pending failed: " + message);
            }
        });
    }

    /**
     * 更新提示关闭后重试一次设备密码检查。
     *
     * <p>MainActivity.onResume 每次都调 check()，但 check() 在更新提示显示期间会直接返回；
     * 提示关闭后调用本方法清掉节流时间戳，下一次 check() 立即生效。</p>
     */
    public static void retryAfterUpdatePrompt(Context context) {
        lastCheckedMs = 0;
        check(context);
    }
}

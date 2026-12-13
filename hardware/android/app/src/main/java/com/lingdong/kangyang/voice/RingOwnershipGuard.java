package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;
import android.net.Uri;

import org.json.JSONObject;

/**
 * 智能穿戴设备归属校验（task-57 P0 安全 + 2026-12-11 一设备一手机）。
 *
 * <p>连接前必须确认该 MAC 没有被其他账号绑定；调用
 * {@code GET /api/v1/devices/binding-status?external_id=<MAC>&install_id=<本机>}，
 * 返回 {@code bound_to_other} / {@code bound_to_other_phone} 时阻断 BLE 连接并提示。
 * 网络异常同样阻断（宁可不连，不得误连他人设备）。</p>
 *
 * <p>2026-12-11 硬规则：一台穿戴设备只允许绑定一台手机，与系统无关。
 * 后台静默同步也必须过这道校验，否则另一台手机（安卓/鸿蒙）可用云端恢复的绑定直接连上。</p>
 */
public final class RingOwnershipGuard {
    /** 校验通过的 MAC → 时间戳；避免每次自动同步都打一次网络。 */
    private static final String PREF = "ring_ownership";
    private static final long PASS_TTL_MS = 10 * 60 * 1000L;

    public interface Callback {
        void onAllowed();

        void onBlocked(String message);

        /**
         * 网络/服务端暂时不可用：**既不通过也不判定为被占用**。
         *
         * <p>2026-12-12 事故：原实现把 onError 也走 {@code onBlocked}，
         * 调用方（RingAutoSync）在 onBlocked 里执行 {@link RingSessionGuard#onLogout}，
         * 于是一次网络抖动就把本地绑定/token 全清掉，表现为"老是同步不上、还要重新绑定"。
         * 网络失败只能"本轮跳过"，不能动用户的绑定。</p>
         */
        default void onUnavailable(String message) {
            onBlocked(message);
        }
    }

    private RingOwnershipGuard() {
    }

    /** 同步读取缓存：最近 10 分钟内该 MAC 已校验通过。 */
    public static boolean isRecentlyVerified(Context context, String mac) {
        if (context == null || mac == null || mac.trim().isEmpty()) return false;
        SharedPreferences prefs = context.getApplicationContext()
                .getSharedPreferences(PREF, Context.MODE_PRIVATE);
        String key = mac.trim().toUpperCase();
        long at = prefs.getLong("mac:" + key, 0L);
        if (at <= 0L) return false;
        return System.currentTimeMillis() - at < PASS_TTL_MS;
    }

    private static void remember(Context context, String mac) {
        if (context == null || mac == null || mac.trim().isEmpty()) return;
        context.getApplicationContext()
                .getSharedPreferences(PREF, Context.MODE_PRIVATE)
                .edit()
                .putLong("mac:" + mac.trim().toUpperCase(), System.currentTimeMillis())
                .apply();
    }

    /** 校验失败/阻断时清掉缓存，避免继续复用旧结论。 */
    public static void forget(Context context, String mac) {
        if (context == null || mac == null || mac.trim().isEmpty()) return;
        context.getApplicationContext()
                .getSharedPreferences(PREF, Context.MODE_PRIVATE)
                .edit()
                .remove("mac:" + mac.trim().toUpperCase())
                .apply();
    }

    public static void check(Context context, String mac, Callback callback) {
        if (callback == null) return;
        String normalized = mac == null ? "" : mac.trim().toUpperCase();
        if (normalized.isEmpty()) {
            callback.onBlocked(context.getString(R.string.ring_guard_no_mac));
            return;
        }
        String memberId = new SessionStore(context).memberId();
        String url = "/api/v1/devices/binding-status?external_id=" + Uri.encode(normalized);
        if (memberId != null && !memberId.isEmpty()) {
            url += "&member_id=" + Uri.encode(memberId);
        }
        // 硬规则：一台设备只绑定一台手机；带上本机标识，换手机必须先在原机解绑
        String installId = InstallId.get(context);
        if (installId != null && !installId.isEmpty()) {
            url += "&install_id=" + Uri.encode(installId);
        }
        android.util.Log.i("RingGuard", "binding-status external_id=" + normalized
                + " member=" + memberId);
        new ApiClient(context).get(url, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                String status = data == null ? "" : data.optString("status", "");
                android.util.Log.i("RingGuard", "binding-status result=" + status);
                if ("bound_to_other".equals(status) || "bound_to_other_phone".equals(status)) {
                    forget(context, normalized);
                    String message = data.optString("message", "");
                    callback.onBlocked(message.isEmpty()
                            ? context.getString(R.string.ring_guard_blocked_other)
                            : message);
                } else {
                    remember(context, normalized);
                    callback.onAllowed();
                }
            }

            @Override public void onError(String message) {
                android.util.Log.w("RingGuard", "binding-status failed: " + message);
                // 网络失败不清缓存、不阻断绑定：只表示"这轮无法确认归属"。
                // 真正的安全风险（设备已绑其他账号/其他手机）由服务端返回 bound_to_other* 明确判定。
                callback.onUnavailable(context.getString(R.string.ring_guard_unavailable));
            }
        });
    }
}

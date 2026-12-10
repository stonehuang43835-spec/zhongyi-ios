package com.lingdong.kangyang.voice;

import android.content.Context;
import android.net.Uri;

import org.json.JSONObject;

/**
 * 智能穿戴设备归属校验：连接前必须确认该 MAC 没有被其他账号绑定（task-57 P0 安全）。
 *
 * <p>调用业务接口 `GET /api/v1/devices/binding-status?external_id=<MAC>`：
 * 返回 status=bound_to_other 时阻断 BLE 连接并提示「该智能穿戴设备已绑定其他账户」；
 * 网络异常同样阻断（宁可不连，不得误连他人设备）。</p>
 */
public final class RingOwnershipGuard {
    public interface Callback {
        void onAllowed();

        void onBlocked(String message);
    }

    private RingOwnershipGuard() {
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
        android.util.Log.i("RingGuard", "binding-status external_id=" + normalized
                + " member=" + memberId);
        new ApiClient(context).get(url, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                String status = data == null ? "" : data.optString("status", "");
                android.util.Log.i("RingGuard", "binding-status result=" + status);
                if ("bound_to_other".equals(status)) {
                    String message = data.optString("message", "");
                    callback.onBlocked(message.isEmpty()
                            ? context.getString(R.string.ring_guard_blocked_other)
                            : message);
                } else {
                    callback.onAllowed();
                }
            }

            @Override public void onError(String message) {
                android.util.Log.w("RingGuard", "binding-status failed: " + message);
                callback.onBlocked(context.getString(R.string.ring_guard_unavailable));
            }
        });
    }
}

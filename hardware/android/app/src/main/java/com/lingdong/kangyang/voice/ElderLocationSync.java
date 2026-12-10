package com.lingdong.kangyang.voice;

import android.Manifest;
import android.content.Context;
import android.content.pm.PackageManager;
import android.util.Log;

import androidx.core.content.ContextCompat;

import org.json.JSONObject;

/**
 * 老人外出定位：把服务端设置同步到本机，并在本机登录的就是该老人时开启采样。
 *
 * <p>背景（2026-12-05 用户反馈）：黄磊账户已经开启外出定位，但每日明细里没有
 * 任何移动记录、家人也没收到通知。根因是设置存在服务端/创建者手机上，而采样
 * 服务只在设置页保存的那一刻、且仅当所选成员 == 当前登录成员时才在本机启动；
 * 老人自己的手机即使已被创建者设为开启，也永远不会开始上报。</p>
 *
 * <p>本类在登录/回前台时按服务端设置自愈：服务端 enabled 且本机登录成员一致
 * 就启动采样，关闭就停止。切换账号不会误采另一个人的位置。</p>
 */
public final class ElderLocationSync {
    private static final String TAG = "ElderLocationSync";
    private static final long MIN_INTERVAL_MS = 60_000L;
    private static long lastSyncAt = 0L;

    private ElderLocationSync() {
    }

    public static void refresh(Context context) {
        if (context == null) return;
        long now = System.currentTimeMillis();
        if (now - lastSyncAt < MIN_INTERVAL_MS) return;
        lastSyncAt = now;
        SessionStore store = new SessionStore(context);
        String memberId = store.memberId();
        String token = store.token();
        if (memberId == null || memberId.isEmpty() || token == null || token.trim().isEmpty()) {
            ElderLocationService.ensureScheduled(context);
            return;
        }
        new ApiClient(context).get("/api/v1/locations/members/" + memberId + "/setting",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        apply(context, memberId, data);
                    }

                    @Override public void onError(String message) {
                        // 离线/接口失败时保留本机开关，沿用上一次设置。
                        ElderLocationService.ensureScheduled(context);
                    }
                });
    }

    private static void apply(Context context, String memberId, JSONObject data) {
        boolean enabled = data != null && data.optBoolean("enabled", false);
        boolean eligible = data == null || data.optBoolean("eligible", true);
        boolean wasEnabled = ElderLocationStore.isEnabled(context)
                && memberId.equals(ElderLocationStore.memberId(context));
        String name = data == null ? "" : data.optString("member_name", "");
        ElderLocationStore.save(context, memberId, name, data);
        if (enabled && eligible) {
            if (ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_FINE_LOCATION)
                    != PackageManager.PERMISSION_GRANTED) {
                Log.w(TAG, "location enabled server-side but permission missing");
                return;
            }
            if (wasEnabled) {
                ElderLocationService.ensureScheduled(context);
            } else {
                Log.i(TAG, "server setting enabled -> start sampling for " + name);
                ElderLocationService.enable(context);
            }
            return;
        }
        if (!eligible) {
            Log.i(TAG, "member not eligible for elder location: " + name);
        }
        ElderLocationStore.setEnabled(context, false);
        ElderLocationService.disable(context);
    }
}

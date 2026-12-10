package com.lingdong.kangyang.voice;

import android.Manifest;
import android.app.Activity;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.os.Build;

import androidx.appcompat.app.AlertDialog;
import androidx.core.content.ContextCompat;

import com.yucheng.ycbtsdk.Constants;
import com.yucheng.ycbtsdk.YCBTClient;

import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

/** 主动发现未连接的智能穿戴设备，弹框引导用户去扫描连接。 */
public final class RingConnectPrompt {
    private static final String PREF = "ring_connect_prompt";
    private static final String KEY_SKIP_DAY = "skip_day";
    private static boolean shownThisProcess;

    private RingConnectPrompt() { }

    public static void maybeShow(Activity activity) {
        if (activity == null || activity.isFinishing() || activity.isDestroyed() || shownThisProcess) return;
        if (BaseActivity.isPermissionDialogVisible()) return;
        if (new SessionStore(activity).token().trim().isEmpty()) return;
        // 已经配对/连过智能穿戴设备就不再反复弹「搜索并连接」，用户可从「我的 → 智能穿戴设备」进入查看状态。
        // task-68：已有本地绑定默认一直处于连接态，不再反复弹连接引导。
        RingDeviceStore deviceStore = new RingDeviceStore(activity);
        if (deviceStore.isBound()) return;
        if (RingConnectionState.isConnected() || RingConnectionState.isPaired(activity)) return;
        String today = new SimpleDateFormat("yyyy-MM-dd", Locale.CHINA).format(new Date());
        if (today.equals(prefs(activity).getString(KEY_SKIP_DAY, ""))) return;
        try {
            if (YCBTClient.connectState() == Constants.BLEState.ReadWriteOK) return;
        } catch (Throwable ignored) {
            // SDK 未初始化/设备不支持时仍然允许引导
        }
        shownThisProcess = true;
        new AlertDialog.Builder(activity)
                .setTitle(R.string.ring_connect_title)
                .setMessage(R.string.ring_connect_message)
                .setPositiveButton(R.string.ring_connect_search, (dialog, which) -> {
                    prefs(activity).edit().putString(KEY_SKIP_DAY, today).apply();
                    activity.startActivity(new Intent(activity, YuchengRingActivity.class).putExtra("auto_scan", true));
                })
                .setNegativeButton(R.string.ring_connect_later, (dialog, which) ->
                        prefs(activity).edit().putString(KEY_SKIP_DAY, today).apply())
                .setCancelable(true)
                .show();
    }

    private static SharedPreferences prefs(Activity activity) {
        return activity.getSharedPreferences(PREF, Activity.MODE_PRIVATE);
    }

    private static boolean hasBlePermission(Activity activity) {
        if (Build.VERSION.SDK_INT >= 31) {
            return ContextCompat.checkSelfPermission(activity, Manifest.permission.BLUETOOTH_SCAN)
                    == PackageManager.PERMISSION_GRANTED
                    && ContextCompat.checkSelfPermission(activity, Manifest.permission.BLUETOOTH_CONNECT)
                    == PackageManager.PERMISSION_GRANTED;
        }
        return ContextCompat.checkSelfPermission(activity, Manifest.permission.ACCESS_FINE_LOCATION)
                == PackageManager.PERMISSION_GRANTED;
    }
}

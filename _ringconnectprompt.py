import io

p = r'D:\DSH\zhongyi\hardware\android\app\src\main\java\com\lingdong\kangyang\voice\RingConnectPrompt.java'
io.open(p, 'w', encoding='utf-8', newline='').write('''package com.lingdong.kangyang.voice;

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

/** 主动发现未连接的康养戒指，弹框引导用户去扫描连接。 */
public final class RingConnectPrompt {
    private static final String PREF = "ring_connect_prompt";
    private static final String KEY_SKIP_DAY = "skip_day";
    private static boolean shownThisProcess;

    private RingConnectPrompt() { }

    public static void maybeShow(Activity activity) {
        if (activity == null || activity.isFinishing() || activity.isDestroyed() || shownThisProcess) return;
        if (new SessionStore(activity).token().trim().isEmpty()) return;
        if (!hasBlePermission(activity)) return;
        try {
            if (YCBTClient.connectState() == Constants.BLEState.ReadWriteOK) return;
        } catch (Throwable ignored) {
            // SDK 未初始化/设备不支持时仍然允许引导
        }
        SharedPreferences prefs = activity.getSharedPreferences(PREF, Activity.MODE_PRIVATE);
        String today = new SimpleDateFormat("yyyyMMdd", Locale.US).format(new Date());
        if (today.equals(prefs.getString(KEY_SKIP_DAY, ""))) return;
        shownThisProcess = true;
        new AlertDialog.Builder(activity)
                .setTitle(R.string.ring_connect_title)
                .setMessage(R.string.ring_connect_message)
                .setPositiveButton(R.string.ring_connect_search, (dialog, which) -> {
                    prefs.edit().putString(KEY_SKIP_DAY, today).apply();
                    activity.startActivity(new Intent(activity, YuchengRingActivity.class));
                })
                .setNegativeButton(R.string.ring_connect_later, (dialog, which) ->
                        prefs.edit().putString(KEY_SKIP_DAY, today).apply())
                .setCancelable(true)
                .show();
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
''')

p = r'D:\DSH\zhongyi\hardware\android\app\src\main\java\com\lingdong\kangyang\voice\MainActivity.java'
s = io.open(p, encoding='utf-8').read()
s = s.replace(
    '''    /** 启动时同步账号级语言；其它端切换后，本机自动跟随。 */''',
    '''    @Override
    public void onWindowFocusChanged(boolean hasFocus) {
        super.onWindowFocusChanged(hasFocus);
        if (hasFocus) RingConnectPrompt.maybeShow(this);
    }

    /** 启动时同步账号级语言；其它端切换后，本机自动跟随。 */''',
    1,
)
io.open(p, 'w', encoding='utf-8', newline='').write(s)

# sync new strings into values-in (Android Indonesian legacy folder)
import shutil
shutil.copyfile(
    r'D:\DSH\zhongyi\hardware\android\app\src\main\res\values-id\strings_new.xml',
    r'D:\DSH\zhongyi\hardware\android\app\src\main\res\values-in\strings_new.xml',
)
print('ring connect prompt')

import io

# Manifest camera permission
p = r'D:\DSH\zhongyi\hardware\android\app\src\main\AndroidManifest.xml'
s = io.open(p, encoding='utf-8').read()
if 'android.permission.CAMERA' not in s:
    s = s.replace(
        '    <uses-permission android:name="android.permission.RECORD_AUDIO" />',
        '    <uses-permission android:name="android.permission.RECORD_AUDIO" />\n    <uses-permission android:name="android.permission.CAMERA" />',
        1,
    )
io.open(p, 'w', encoding='utf-8', newline='').write(s)

# BaseActivity permission onboarding
p = r'D:\DSH\zhongyi\hardware\android\app\src\main\java\com\lingdong\kangyang\voice\BaseActivity.java'
s = io.open(p, encoding='utf-8').read()

s = s.replace(
    '''package com.lingdong.kangyang.voice;

import androidx.activity.OnBackPressedCallback;
import androidx.appcompat.app.AlertDialog;
import androidx.appcompat.app.AppCompatActivity;''',
    '''package com.lingdong.kangyang.voice;

import android.Manifest;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.provider.Settings;
import android.widget.Toast;

import androidx.activity.OnBackPressedCallback;
import androidx.annotation.NonNull;
import androidx.appcompat.app.AlertDialog;
import androidx.appcompat.app.AppCompatActivity;
import androidx.core.app.ActivityCompat;
import androidx.core.content.ContextCompat;

import java.util.ArrayList;
import java.util.List;''',
    1,
)

# Add fields after class declaration
s = s.replace(
    'public class BaseActivity extends AppCompatActivity {\n    private boolean exitDialogShowing;',
    '''public class BaseActivity extends AppCompatActivity {
    private static final int REQ_GLOBAL_PERMISSIONS = 9001;
    private static final String PERMISSION_PREF = "global_permission_onboarding_v1";
    private static boolean permissionDialogShownThisProcess;
    private boolean exitDialogShowing;''',
    1,
)

# Call after super.onCreate
s = s.replace(
    '''        getOnBackPressedDispatcher().addCallback(this, new OnBackPressedCallback(true) {
            @Override
            public void handleOnBackPressed() {
                handleBackNavigation();
            }
        });
    }''',
    '''        getOnBackPressedDispatcher().addCallback(this, new OnBackPressedCallback(true) {
            @Override
            public void handleOnBackPressed() {
                handleBackNavigation();
            }
        });
        getWindow().getDecorView().postDelayed(this::maybePromptGlobalPermissions, 500);
    }

    /** 首次安装主动申请麦克风、相机、通知、蓝牙等运行权限。 */
    private void maybePromptGlobalPermissions() {
        if (isFinishing() || isDestroyed() || permissionDialogShownThisProcess) return;
        SharedPreferences prefs = getSharedPreferences("lingdong_permissions", MODE_PRIVATE);
        if (prefs.getBoolean(PERMISSION_PREF, false)) return;
        final List<String> needed = neededGlobalPermissions();
        if (needed.isEmpty()) {
            prefs.edit().putBoolean(PERMISSION_PREF, true).apply();
            return;
        }
        permissionDialogShownThisProcess = true;
        new AlertDialog.Builder(this)
                .setTitle("授权康养功能权限")
                .setMessage("为了正常使用语音问询、语音解读、拍照上传健康档案、消息提醒和康养手环连接，请允许以下权限：\\n\\n"
                        + "· 麦克风：语音问询/语音解读\\n"
                        + "· 相机：拍摄健康档案\\n"
                        + "· 通知：健康提醒与解析结果\\n"
                        + "· 蓝牙：连接康养手环/戒指")
                .setPositiveButton("开始授权", (dialog, which) -> {
                    prefs.edit().putBoolean(PERMISSION_PREF, true).apply();
                    ActivityCompat.requestPermissions(BaseActivity.this,
                            needed.toArray(new String[0]), REQ_GLOBAL_PERMISSIONS);
                })
                .setNegativeButton("稍后", (dialog, which) -> {
                    prefs.edit().putBoolean(PERMISSION_PREF, true).apply();
                    Toast.makeText(this, "可稍后在系统设置中开启权限", Toast.LENGTH_SHORT).show();
                })
                .setCancelable(false)
                .show();
    }

    private List<String> neededGlobalPermissions() {
        List<String> needed = new ArrayList<>();
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO)
                != PackageManager.PERMISSION_GRANTED) {
            needed.add(Manifest.permission.RECORD_AUDIO);
        }
        PackageManager pm = getPackageManager();
        if (pm.hasSystemFeature(PackageManager.FEATURE_CAMERA_ANY)
                && ContextCompat.checkSelfPermission(this, Manifest.permission.CAMERA)
                != PackageManager.PERMISSION_GRANTED) {
            needed.add(Manifest.permission.CAMERA);
        }
        if (Build.VERSION.SDK_INT >= 33
                && ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS)
                != PackageManager.PERMISSION_GRANTED) {
            needed.add(Manifest.permission.POST_NOTIFICATIONS);
        }
        if (pm.hasSystemFeature(PackageManager.FEATURE_BLUETOOTH_LE)) {
            if (Build.VERSION.SDK_INT >= 31) {
                if (ContextCompat.checkSelfPermission(this, Manifest.permission.BLUETOOTH_SCAN)
                        != PackageManager.PERMISSION_GRANTED) {
                    needed.add(Manifest.permission.BLUETOOTH_SCAN);
                }
                if (ContextCompat.checkSelfPermission(this, Manifest.permission.BLUETOOTH_CONNECT)
                        != PackageManager.PERMISSION_GRANTED) {
                    needed.add(Manifest.permission.BLUETOOTH_CONNECT);
                }
            } else if (Build.VERSION.SDK_INT >= 23
                    && ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION)
                    != PackageManager.PERMISSION_GRANTED) {
                needed.add(Manifest.permission.ACCESS_FINE_LOCATION);
            }
        }
        return needed;
    }

    @Override
    public void onRequestPermissionsResult(int requestCode, @NonNull String[] permissions,
                                           @NonNull int[] grantResults) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults);
        if (requestCode != REQ_GLOBAL_PERMISSIONS) return;
        List<String> denied = new ArrayList<>();
        for (int i = 0; i < permissions.length && i < grantResults.length; i++) {
            if (grantResults[i] != PackageManager.PERMISSION_GRANTED) denied.add(permissions[i]);
        }
        if (denied.isEmpty()) {
            Toast.makeText(this, "权限已开启", Toast.LENGTH_SHORT).show();
            return;
        }
        new AlertDialog.Builder(this)
                .setTitle("部分权限未开启")
                .setMessage("语音问询、拍照上传、通知或手环连接可能无法使用。可以到系统设置中随时开启。")
                .setPositiveButton("去设置", (dialog, which) -> {
                    Intent intent = new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            Uri.parse("package:" + getPackageName()));
                    startActivity(intent);
                })
                .setNegativeButton("暂不", null)
                .show();
    }''',
    1,
)

io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('permission onboarding')

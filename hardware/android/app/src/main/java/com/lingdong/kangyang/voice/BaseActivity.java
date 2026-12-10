package com.lingdong.kangyang.voice;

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
import java.util.List;

/**
 * 统一系统返回键：
 * - 主页面：非首页先回首页，首页再按返回弹退出确认
 * - 子页面：正常返回上一页
 * - 任务根页面（登录/引导等）：弹退出确认，确定后才退出
 */
public class BaseActivity extends AppCompatActivity {

    @Override
    protected void attachBaseContext(android.content.Context newBase) {
        super.attachBaseContext(ElderMode.apply(newBase));
    }

    private static final int REQ_GLOBAL_PERMISSIONS = 9001;
    private static final String PERMISSION_PREF = "global_permission_onboarding_v1";
    private static boolean permissionDialogShownThisProcess;
    private static boolean permissionDialogVisible;

    public static boolean isPermissionDialogVisible() { return permissionDialogVisible; }
    private boolean exitDialogShowing;

    @Override
    protected void onResume() {
        super.onResume();
        VoiceProgressHud.attach(this);
        if (ElderMode.isEnabled(this)) {
            getWindow().getDecorView().postDelayed(() -> ElderMode.tune(this), 350);
        }
        getWindow().getDecorView().postDelayed(() -> {
            if (!isFinishing() && !isDestroyed() && !(this instanceof YuchengRingActivity)
                    && !(this instanceof LoginActivity) && !(this instanceof RegisterActivity)) {
                RingConnectPrompt.maybeShow(this);
            }
        }, 900);
    }

    @Override
    protected void onCreate(@androidx.annotation.Nullable android.os.Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        getOnBackPressedDispatcher().addCallback(this, new OnBackPressedCallback(true) {
            @Override
            public void handleOnBackPressed() {
                handleBackNavigation();
            }
        });
        getWindow().getDecorView().postDelayed(this::maybePromptGlobalPermissions, 500);
    }

    @Override
    protected void onDestroy() {
        VoiceProgressHud.detach(this);
        super.onDestroy();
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
        permissionDialogVisible = true;
        new AlertDialog.Builder(this)
                .setTitle(R.string.permission_title)
                .setMessage(R.string.permission_message)
                .setPositiveButton(R.string.permission_allow, (dialog, which) -> {
                    permissionDialogVisible = false;
                    prefs.edit().putBoolean(PERMISSION_PREF, true).apply();
                    ActivityCompat.requestPermissions(BaseActivity.this,
                            needed.toArray(new String[0]), REQ_GLOBAL_PERMISSIONS);
                })
                .setNegativeButton(R.string.permission_later, (dialog, which) -> {
                    permissionDialogVisible = false;
                    prefs.edit().putBoolean(PERMISSION_PREF, true).apply();
                    Toast.makeText(this, R.string.permission_later_toast, Toast.LENGTH_SHORT).show();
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
        // 2026-11-30：久坐监测依赖手机计步（手环步数为主通道，手机传感器为兜底）。
        if (Build.VERSION.SDK_INT >= 29
                && ContextCompat.checkSelfPermission(this, Manifest.permission.ACTIVITY_RECOGNITION)
                != PackageManager.PERMISSION_GRANTED) {
            needed.add(Manifest.permission.ACTIVITY_RECOGNITION);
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
        permissionDialogVisible = false;
        getWindow().getDecorView().postDelayed(() -> {
            if (!isFinishing() && !isDestroyed()) RingConnectPrompt.maybeShow(this);
        }, 800);
        List<String> denied = new ArrayList<>();
        for (int i = 0; i < permissions.length && i < grantResults.length; i++) {
            if (grantResults[i] != PackageManager.PERMISSION_GRANTED) denied.add(permissions[i]);
        }
        if (denied.isEmpty()) {
            Toast.makeText(this, R.string.permission_enabled, Toast.LENGTH_SHORT).show();
            return;
        }
        new AlertDialog.Builder(this)
                .setTitle(R.string.permission_denied_title)
                .setMessage(R.string.permission_denied_message)
                .setPositiveButton(R.string.permission_settings, (dialog, which) -> {
                    Intent intent = new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            Uri.parse("package:" + getPackageName()));
                    startActivity(intent);
                })
                .setNegativeButton(R.string.permission_not_now, null)
                .show();
    }

    protected void handleBackNavigation() {
        if (this instanceof MainActivity) {
            ((MainActivity) this).handleMainBack();
            return;
        }
        if (isTaskRoot()) {
            showExitDialog();
        } else {
            finish();
        }
    }

    protected void showExitDialog() {
        if (exitDialogShowing || isFinishing()) return;
        exitDialogShowing = true;
        new AlertDialog.Builder(this)
                .setTitle(R.string.ujx_a3d5fec336e0)
                .setMessage(R.string.ujx_5f4d870f7832)
                .setNegativeButton(R.string.ujx_4d0b4688c787, (dialog, which) -> exitDialogShowing = false)
                .setPositiveButton(R.string.ujx_4f1820ecc80e, (dialog, which) -> {
                    exitDialogShowing = false;
                    finishAffinity();
                })
                .setOnCancelListener(dialog -> exitDialogShowing = false)
                .show();
    }
}

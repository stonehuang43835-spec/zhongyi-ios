package com.lingdong.kangyang.voice;

import android.Manifest;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Build;
import android.provider.Settings;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.annotation.NonNull;
import androidx.annotation.Nullable;
import androidx.appcompat.app.AppCompatActivity;
import androidx.core.app.ActivityCompat;
import androidx.core.content.ContextCompat;

import java.util.ArrayList;
import java.util.List;

/**
 * 首次启动权限引导页（2026-12-11，全局强制）。
 *
 * <p>新安装（或首次启动）后立即展示，一次列出麦克风/相机/位置/通知/蓝牙/
 * 身体传感器等全部必需权限，逐项申请并显示当前状态。</p>
 *
 * <p>2026-12-12 增强：用户点「不再询问」后系统不再弹窗，只能去系统设置里开。
 * 因此每一项都可点击 → 直达该应用的系统权限详情页；
 * 另有「打开系统设置」按钮直达通知/定位各自的系统页。</p>
 */
public class PermissionSetupActivity extends AppCompatActivity {
    private static final String PREF = "permission_setup";
    private static final String KEY_DONE = "done";
    public static final String EXTRA_FIRST_LAUNCH = "first_launch";

    private static final int REQ_CODE = 5101;

    private LinearLayout listHost;
    private TextView summary;
    private boolean firstLaunch;

    private static String[] requiredPermissions() {
        List<String> perms = new ArrayList<>();
        perms.add(Manifest.permission.RECORD_AUDIO);
        perms.add(Manifest.permission.CAMERA);
        perms.add(Manifest.permission.ACCESS_FINE_LOCATION);
        perms.add(Manifest.permission.ACCESS_COARSE_LOCATION);
        if (Build.VERSION.SDK_INT >= 33) {
            perms.add(Manifest.permission.POST_NOTIFICATIONS);
        }
        if (Build.VERSION.SDK_INT >= 31) {
            perms.add(Manifest.permission.BLUETOOTH_SCAN);
            perms.add(Manifest.permission.BLUETOOTH_CONNECT);
        }
        if (Build.VERSION.SDK_INT >= 29) {
            perms.add(Manifest.permission.ACTIVITY_RECOGNITION);
        }
        perms.add(Manifest.permission.READ_PHONE_STATE);
        perms.add("android.permission.BODY_SENSORS");
        return perms.toArray(new String[0]);
    }

    private static String labelOf(String permission) {
        switch (permission) {
            case Manifest.permission.RECORD_AUDIO: return "麦克风：语音唤醒与问询";
            case Manifest.permission.CAMERA: return "相机：拍摄舌象与上传检查报告";
            case Manifest.permission.ACCESS_FINE_LOCATION: return "精确位置：老人外出定位与到家提醒";
            case Manifest.permission.ACCESS_COARSE_LOCATION: return "大致位置：天气与就近服务";
            case Manifest.permission.POST_NOTIFICATIONS: return "通知：健康预警、提醒与后台常驻";
            case Manifest.permission.BLUETOOTH_SCAN: return "蓝牙扫描：连接康养戒指/手环";
            case Manifest.permission.BLUETOOTH_CONNECT: return "蓝牙连接：读取穿戴健康数据";
            case Manifest.permission.ACTIVITY_RECOGNITION: return "运动识别：步数与活动统计";
            case Manifest.permission.READ_PHONE_STATE: return "设备识别：保障账号与设备安全";
            case "android.permission.BODY_SENSORS": return "身体传感器：心率等穿戴数据";
            default: return permission;
        }
    }

    public static boolean needsSetup(Context context) {
        if (context == null) return false;
        SharedPreferences prefs = context.getApplicationContext()
                .getSharedPreferences(PREF, Context.MODE_PRIVATE);
        return !prefs.getBoolean(KEY_DONE, false);
    }

    public static void markDone(Context context) {
        if (context == null) return;
        context.getApplicationContext()
                .getSharedPreferences(PREF, Context.MODE_PRIVATE)
                .edit().putBoolean(KEY_DONE, true).apply();
    }

    public static Intent intent(Context context, boolean firstLaunch) {
        Intent intent = new Intent(context, PermissionSetupActivity.class);
        intent.putExtra(EXTRA_FIRST_LAUNCH, firstLaunch);
        return intent;
    }

    @Override
    protected void onCreate(@Nullable android.os.Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        firstLaunch = getIntent().getBooleanExtra(EXTRA_FIRST_LAUNCH, false);
        buildUi();
    }

    @Override
    protected void onResume() {
        super.onResume();
        // 从系统设置返回后刷新状态
        renderState();
    }

    private void buildUi() {
        android.widget.ScrollView scroll = new android.widget.ScrollView(this);
        scroll.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        LinearLayout root = NativeUi.column(this);
        root.setPadding(dp(20), dp(20), dp(20), dp(24));
        scroll.addView(root);

        root.addView(NativeUi.eyebrow(this, "SETUP"));
        TextView title = NativeUi.title(this, firstLaunch ? "先把权限配齐" : "权限检查");
        root.addView(title);

        TextView intro = NativeUi.body(this,
                "为了让语音唤醒、舌象拍摄、老人外出定位和穿戴同步正常工作，"
                        + "请允许以下权限。每一项都有明确用途，不会用于其它目的。");
        intro.setPadding(0, dp(8), 0, 0);
        root.addView(intro);

        TextView tip = NativeUi.text(this,
                "提示：如果某项显示「未开启」且点「一键开启」没有弹窗，"
                        + "说明已被系统记住「不再询问」，点该项可直接跳到系统设置里手动开启。",
                10, NativeUi.color(this, R.color.care_muted), false);
        tip.setPadding(0, dp(8), 0, 0);
        tip.setLineSpacing(dp(2), 1f);
        root.addView(tip);

        listHost = NativeUi.column(this);
        listHost.setPadding(0, dp(10), 0, 0);
        root.addView(listHost);

        summary = NativeUi.text(this, "", 11,
                NativeUi.color(this, R.color.care_muted), false);
        summary.setPadding(0, dp(12), 0, 0);
        root.addView(summary);

        com.google.android.material.button.MaterialButton grant =
                NativeUi.primaryButton(this, "一键开启必需权限");
        LinearLayout.LayoutParams grantLp = new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT);
        grantLp.topMargin = dp(14);
        grant.setLayoutParams(grantLp);
        grant.setOnClickListener(v -> requestAll());
        root.addView(grant);

        // 直达系统设置（应用级权限详情页）
        com.google.android.material.button.MaterialButton appSettings =
                NativeUi.ghostButton(this, "打开本应用系统权限设置");
        LinearLayout.LayoutParams sl1 = new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT);
        sl1.topMargin = dp(10);
        appSettings.setLayoutParams(sl1);
        appSettings.setOnClickListener(v -> openAppSettings());
        root.addView(appSettings);

        // 通知 / 定位 各自的系统页（部分机型应用详情页里找不到）
        com.google.android.material.button.MaterialButton notifySettings =
                NativeUi.ghostButton(this, "打开系统通知设置");
        LinearLayout.LayoutParams sl2 = new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT);
        sl2.topMargin = dp(8);
        notifySettings.setLayoutParams(sl2);
        notifySettings.setOnClickListener(v -> openNotificationSettings());
        root.addView(notifySettings);

        com.google.android.material.button.MaterialButton done =
                NativeUi.ghostButton(this, "完成，进入应用");
        LinearLayout.LayoutParams doneLp = new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT);
        doneLp.topMargin = dp(10);
        done.setLayoutParams(doneLp);
        done.setOnClickListener(v -> finishToMain());
        root.addView(done);

        setContentView(scroll);
        renderState();
    }

    private void renderState() {
        if (listHost == null) return;
        listHost.removeAllViews();
        int granted = 0;
        int total = 0;
        final String[] permissions = requiredPermissions();
        for (final String permission : permissions) {
            total++;
            final boolean ok = ContextCompat.checkSelfPermission(this, permission)
                    == PackageManager.PERMISSION_GRANTED;
            if (ok) granted++;
            LinearLayout row = NativeUi.row(this);
            row.setGravity(android.view.Gravity.CENTER_VERTICAL);
            row.setPadding(0, dp(7), 0, dp(7));
            TextView name = NativeUi.text(this, labelOf(permission), 11,
                    NativeUi.color(this, R.color.care_ink), false);
            row.addView(name, new LinearLayout.LayoutParams(
                    0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f));
            TextView state = NativeUi.text(this, ok ? "已开启" : "未开启 ›", 11,
                    NativeUi.color(this, ok ? R.color.care_green : R.color.care_hermes_orange),
                    true);
            row.addView(state);
            // 未开启的项可点击 → 直达系统设置
            if (!ok) {
                row.setClickable(true);
                row.setFocusable(true);
                row.setOnClickListener(v -> openAppSettings());
            }
            listHost.addView(row);
        }
        summary.setText("已开启 " + granted + " / " + total
                + "。未开启的权限会导致对应功能不可用，点未开启项可直达系统设置。");
    }

    private void requestAll() {
        List<String> need = new ArrayList<>();
        for (String permission : requiredPermissions()) {
            if (ContextCompat.checkSelfPermission(this, permission)
                    != PackageManager.PERMISSION_GRANTED) {
                need.add(permission);
            }
        }
        if (need.isEmpty()) {
            renderState();
            NativeUi.toast(this, "所有必需权限已开启");
            return;
        }
        // 已「不再询问」的权限系统不会再弹窗，直接引导去设置
        List<String> permanentlyDenied = new ArrayList<>();
        for (String permission : need) {
            if (!ActivityCompat.shouldShowRequestPermissionRationale(this, permission)
                    && !isFirstAsk(permission)) {
                permanentlyDenied.add(permission);
            }
        }
        if (!permanentlyDenied.isEmpty() && permanentlyDenied.size() == need.size()) {
            NativeUi.toast(this, "这些权限已被系统记住「不再询问」，请到系统设置开启");
            openAppSettings();
            return;
        }
        ActivityCompat.requestPermissions(this, need.toArray(new String[0]), REQ_CODE);
    }

    /** 首次询问时 shouldShowRationale 也是 false，用本地标记区分。 */
    private boolean isFirstAsk(String permission) {
        SharedPreferences prefs = getSharedPreferences(PREF, MODE_PRIVATE);
        return !prefs.getBoolean("asked:" + permission, false);
    }

    private void markAsked(String[] permissions) {
        SharedPreferences.Editor editor = getSharedPreferences(PREF, MODE_PRIVATE).edit();
        for (String permission : permissions) {
            editor.putBoolean("asked:" + permission, true);
        }
        editor.apply();
    }

    @Override
    public void onRequestPermissionsResult(int requestCode, @NonNull String[] permissions,
                                           @NonNull int[] grantResults) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults);
        if (requestCode == REQ_CODE) {
            markAsked(permissions);
            renderState();
        }
    }

    /** 直达本应用的系统权限详情页（可逐项手动开启）。 */
    private void openAppSettings() {
        try {
            Intent intent = new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS);
            intent.setData(Uri.fromParts("package", getPackageName(), null));
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            startActivity(intent);
            NativeUi.toast(this, "请在系统设置里把权限改为「允许」");
        } catch (Throwable e) {
            openFallbackSettings();
        }
    }

    /** 系统通知设置页。 */
    private void openNotificationSettings() {
        try {
            Intent intent;
            if (Build.VERSION.SDK_INT >= 26) {
                intent = new Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS);
                intent.putExtra(Settings.EXTRA_APP_PACKAGE, getPackageName());
            } else {
                intent = new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS);
                intent.setData(Uri.fromParts("package", getPackageName(), null));
            }
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            startActivity(intent);
        } catch (Throwable e) {
            openAppSettings();
        }
    }

    private void openFallbackSettings() {
        try {
            startActivity(new Intent(Settings.ACTION_SETTINGS)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
        } catch (Throwable ignored) {
        }
    }

    private void finishToMain() {
        markDone(this);
        Intent intent = new Intent(this, MainActivity.class);
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TOP);
        startActivity(intent);
        finish();
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }
}

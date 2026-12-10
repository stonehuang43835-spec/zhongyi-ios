package com.lingdong.kangyang.voice;

import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;
import android.os.PowerManager;
import android.provider.Settings;
import android.view.View;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.google.android.material.button.MaterialButton;

/** 后台常驻与自启动引导：Android 没有"静默开启自启动"的公开能力，只能引导用户去系统设置。 */
public class BackgroundSettingsActivity extends Activity {
    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(dp(20), dp(28), dp(20), dp(32));
        root.addView(NativeUi.eyebrow(this, "BACKGROUND & AUTO START"));
        root.addView(NativeUi.title(this, "后台监测与自启动"));
        root.addView(NativeUi.body(this,
                "本 App 需要后台常驻才能实时同步智能穿戴设备数据并推送异常提醒。"
                        + "Android 不允许 App 静默替用户打开自启动/后台权限，请按下面步骤允许一次（只需设置一次）。"));

        com.google.android.material.card.MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(16), dp(14), dp(16), dp(16));
        card.addView(body);

        body.addView(statusLine("通知权限：", notificationsEnabled() ? "已允许" : "未允许（必须允许，否则收不到提醒）"));
        body.addView(statusLine("电池优化：", batteryIgnoring() ? "已设为不优化" : "仍受系统优化限制"));
        body.addView(statusLine("后台监测服务：", HealthMonitorService.isRunning() ? "运行中" : "未运行（打开 App 会自动启动）"));

        body.addView(NativeUi.body(this, "久坐提醒：08:00–21:30 连续无活动 60 分钟，通知 + 语音提醒起身走动。"));
        addSedentarySwitch(body, "久坐监测提醒", SedentaryReminder.enabled(this),
                value -> SedentaryReminder.setEnabled(this, value));
        addSedentarySwitch(body, "久坐语音播报", SedentaryReminder.voiceEnabled(this),
                value -> SedentaryReminder.setVoiceEnabled(this, value));

        body.addView(NativeUi.body(this, "1）通知与全屏提醒：允许通知，并打开「全屏通知/横幅」。"));

        MaterialButton notifyBtn = NativeUi.primaryButton(this, "打开通知设置");
        notifyBtn.setOnClickListener(v -> openNotificationSettings());
        body.addView(notifyBtn, topLp(8));

        body.addView(NativeUi.body(this, "2）电池不优化（关键，否则后台会被系统限制）。"));

        MaterialButton batteryBtn = NativeUi.primaryButton(this, "设为不限制电池");
        batteryBtn.setOnClickListener(v -> requestIgnoreBattery());
        body.addView(batteryBtn, topLp(8));

        body.addView(NativeUi.body(this, "3）自启动/后台弹出界面（国产 ROM 需要；三星无单独自启动开关，设置「电池→不受限制」即可）。"));

        MaterialButton autoStartBtn = NativeUi.primaryButton(this, "打开系统自启动/应用设置");
        autoStartBtn.setOnClickListener(v -> openVendorAutoStart());
        body.addView(autoStartBtn, topLp(8));

        MaterialButton appDetails = NativeUi.ghostButton(this, "打开应用详情设置");
        appDetails.setOnClickListener(v -> openAppDetails());
        body.addView(appDetails, topLp(8));

        TextView tips = NativeUi.body(this,
                "三星 One UI 路径：设置 → 应用 → 灵动康养云 → 电池 → 「不受限制」；"
                        + "再进入 设置 → 电池和设备维护 → 电池 → 后台使用限制，确认本应用不在「休眠应用」列表中。");
        LinearLayout.LayoutParams tipsLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        tipsLp.topMargin = dp(12);
        body.addView(tips, tipsLp);

        LinearLayout.LayoutParams cardLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        cardLp.topMargin = dp(16);
        root.addView(card, cardLp);
        setContentView(NativeUi.scroll(this, root));
    }

    private void addSedentarySwitch(LinearLayout parent, String label, boolean checked,
                                    java.util.function.Consumer<Boolean> onChange) {
        android.widget.Switch sw = new android.widget.Switch(this);
        sw.setText(label);
        sw.setTextSize(14);
        sw.setTextColor(NativeUi.color(this, R.color.care_ink));
        sw.setChecked(checked);
        sw.setPadding(0, dp(6), 0, dp(6));
        sw.setOnCheckedChangeListener((buttonView, isChecked) -> {
            if (!buttonView.isPressed()) return;
            onChange.accept(isChecked);
            if (!isChecked && "久坐监测提醒".contentEquals(label)) {
                buttonView.setText(label);
            }
        });
        parent.addView(sw, topLp(2));
    }

    private View statusLine(String label, String value) {
        TextView view = NativeUi.body(this, label + value);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(4);
        view.setLayoutParams(lp);
        return view;
    }

    private LinearLayout.LayoutParams topLp(int value) {
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(value);
        return lp;
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }

    private boolean notificationsEnabled() {
        try {
            return androidx.core.app.NotificationManagerCompat.from(this).areNotificationsEnabled();
        } catch (Throwable e) {
            return false;
        }
    }

    private boolean batteryIgnoring() {
        try {
            PowerManager pm = (PowerManager) getSystemService(Context.POWER_SERVICE);
            return pm != null && pm.isIgnoringBatteryOptimizations(getPackageName());
        } catch (Throwable e) {
            return false;
        }
    }

    private void openNotificationSettings() {
        try {
            Intent intent = new Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS);
            intent.putExtra(Settings.EXTRA_APP_PACKAGE, getPackageName());
            startActivity(intent);
        } catch (Throwable e) {
            openAppDetails();
        }
    }

    private void requestIgnoreBattery() {
        try {
            Intent intent = new Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS);
            intent.setData(Uri.parse("package:" + getPackageName()));
            startActivity(intent);
        } catch (Throwable e) {
            try {
                startActivity(new Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS));
            } catch (Throwable ignored) {
                openAppDetails();
            }
        }
    }

    private void openVendorAutoStart() {
        String[][] candidates = {
                {"com.samsung.android.lool", "com.samsung.android.sm.ui.battery.BatteryActivity"},
                {"com.miui.securitycenter", "com.miui.permcenter.autostart.AutoStartManagementActivity"},
                {"com.huawei.systemmanager", "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity"},
                {"com.coloros.safecenter", "com.coloros.safecenter.permission.startup.StartupAppListActivity"},
                {"com.vivo.permissionmanager", "com.vivo.permissionmanager.activity.BgStartUpManagerActivity"},
        };
        for (String[] item : candidates) {
            try {
                Intent intent = new Intent();
                intent.setComponent(new android.content.ComponentName(item[0], item[1]));
                startActivity(intent);
                return;
            } catch (Throwable ignored) {
            }
        }
        openAppDetails();
    }

    private void openAppDetails() {
        try {
            Intent intent = new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS);
            intent.setData(Uri.parse("package:" + getPackageName()));
            startActivity(intent);
        } catch (Throwable ignored) {
        }
    }
}

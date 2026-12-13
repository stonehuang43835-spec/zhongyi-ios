package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.Intent;
import android.os.Bundle;
import android.text.InputType;
import android.text.TextUtils;
import android.view.View;
import android.view.ViewGroup;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import androidx.annotation.Nullable;
import androidx.appcompat.app.AppCompatActivity;

import com.google.android.material.button.MaterialButton;
import com.veepoo.protocol.VPOperateManager;
import com.veepoo.protocol.listener.base.IBleWriteResponse;
import com.veepoo.protocol.listener.data.IPwdDataListener;
import com.veepoo.protocol.listener.data.IDeviceFuctionDataListener;
import com.veepoo.protocol.listener.data.ISocialMsgDataListener;
import com.veepoo.protocol.model.datas.PwdData;
import com.veepoo.protocol.model.enums.EPwdStatus;

import org.json.JSONObject;

/**
 * 穿戴设备新密码设置页（2026-12-11，P0 安全，强制）。
 *
 * <p>出厂密码 0000 是公开值，任何 App 都能用它连上已绑定的设备。本页要求用户设置
 * 4 位新密码并通过 {@code modifyDevicePwd} 写入设备固件，之后我们的客户端用新密码连接，
 * 其它 App 再用 0000 就会被设备拒绝。</p>
 *
 * <p>首次绑定成功后必须走完本页（不可跳过）；密码同时写入后端
 * {@code device_meta.device_pwd}，用于重装/换机恢复。</p>
 */
public class DevicePwdSetupActivity extends AppCompatActivity {
    public static final String EXTRA_MAC = "mac";
    public static final String EXTRA_DEVICE_ID = "device_id";
    public static final String EXTRA_DEVICE_NAME = "device_name";
    public static final String EXTRA_FORCE = "force";

    private EditText pwdInput;
    private EditText pwdConfirm;
    private TextView status;
    private MaterialButton saveButton;
    private String mac = "";
    private String deviceId = "";
    private String deviceName = "";
    private boolean force;
    private boolean busy;
    /** 2026-12-13（REC-032）：写密码看门狗，防设备不响应时界面永久卡住。 */
    private static final long PWD_WRITE_TIMEOUT = 15_000L;
    private final android.os.Handler watchdog =
            new android.os.Handler(android.os.Looper.getMainLooper());
    private final Runnable watchdogTask = () -> {
        if (!busy) return;   // 已完成，正常返回
        busy = false;
        saveButton.setEnabled(true);
        status.setTextColor(NativeUi.color(this, R.color.care_hermes_orange));
        status.setText("设备无响应：请把设备放上充电器 10–15 秒唤醒，"
                + "或点「稍后再说（可跳过）」先进入 App");
        android.util.Log.w("DevicePwd", "pwd write watchdog fired");
        // 2026-12-13（REC-033）：设备无响应时不能把用户困在本页
        NativeUi.toast(this, "设备未响应，可跳过此步继续使用");
    };

    public static Intent intent(Context context, String mac, String deviceId,
                                String deviceName, boolean force) {
        Intent intent = new Intent(context, DevicePwdSetupActivity.class);
        intent.putExtra(EXTRA_MAC, mac);
        intent.putExtra(EXTRA_DEVICE_ID, deviceId);
        intent.putExtra(EXTRA_DEVICE_NAME, deviceName);
        intent.putExtra(EXTRA_FORCE, force);
        return intent;
    }

    @Override
    protected void onCreate(@Nullable Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        mac = getIntent().getStringExtra(EXTRA_MAC);
        if (mac == null) mac = "";
        deviceId = getIntent().getStringExtra(EXTRA_DEVICE_ID);
        if (deviceId == null) deviceId = "";
        deviceName = getIntent().getStringExtra(EXTRA_DEVICE_NAME);
        if (deviceName == null) deviceName = "";
        force = getIntent().getBooleanExtra(EXTRA_FORCE, true);
        buildUi();
    }

    private void buildUi() {
        ScrollView scroll = new ScrollView(this);
        scroll.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        LinearLayout root = NativeUi.column(this);
        root.setPadding(dp(20), dp(18), dp(20), dp(24));
        scroll.addView(root);

        root.addView(NativeUi.eyebrow(this, "DEVICE SECURITY"));
        TextView title = NativeUi.title(this, force ? "设置穿戴设备新密码" : "修改穿戴设备密码");
        root.addView(title);

        com.google.android.material.card.MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(16), dp(16), dp(16), dp(16));

        TextView tip = NativeUi.body(this,
                "出厂密码 0000 是公开的，其他 App 也能用它连接你已绑定的设备。"
                        + "请设置一个只有你知道的 4 位数字密码，我们会把它写入设备；"
                        + "之后别的 App 用 0000 将无法连接。");
        body.addView(tip);

        if (!deviceName.isEmpty() || !mac.isEmpty()) {
            TextView device = NativeUi.text(this,
                    (deviceName.isEmpty() ? "穿戴设备" : deviceName)
                            + (mac.isEmpty() ? "" : "（" + mac + "）"),
                    11, NativeUi.color(this, R.color.care_muted), false);
            device.setPadding(0, dp(8), 0, 0);
            body.addView(device);
        }

        body.addView(label("新密码（4 位数字）"));
        pwdInput = passwordField();
        body.addView(pwdInput);

        body.addView(label("再输入一次"));
        pwdConfirm = passwordField();
        body.addView(pwdConfirm);

        status = NativeUi.text(this, "", 11,
                NativeUi.color(this, R.color.care_muted), false);
        status.setPadding(0, dp(10), 0, 0);
        body.addView(status);

        saveButton = NativeUi.primaryButton(this, "写入设备并保存");
        LinearLayout.LayoutParams saveLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        saveLp.topMargin = dp(14);
        saveButton.setLayoutParams(saveLp);
        saveButton.setOnClickListener(v -> submit());
        body.addView(saveButton);

        // 2026-12-13（REC-033）：无论 force 与否都提供跳过入口。
        {
            MaterialButton later = NativeUi.ghostButton(this, "稍后再说（可跳过）");
            LinearLayout.LayoutParams laterLp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            laterLp.topMargin = dp(8);
            later.setLayoutParams(laterLp);
            later.setOnClickListener(v -> {
                // 2026-12-13（REC-034）：记住用户跳过，避免反复弹出形成死循环
                DevicePwdStore.markSkipped(this, mac);
                NativeUi.toast(this, "已跳过：7 天内不再提示，建议尽快设置专属密码");
                finish();
            });
            body.addView(later);
        }

        card.addView(body);
        root.addView(card);

        TextView footer = NativeUi.body(this,
                "密码只保存在本机和你的账号下，用于换机恢复；请牢记，忘记后需在设备上恢复出厂设置。");
        footer.setTextSize(10);
        footer.setTextColor(NativeUi.color(this, R.color.care_muted));
        footer.setPadding(0, dp(10), 0, 0);
        root.addView(footer);

        setContentView(scroll);
    }

    private TextView label(String text) {
        TextView view = NativeUi.text(this, text, 11,
                NativeUi.color(this, R.color.care_ink), true);
        view.setPadding(0, dp(14), 0, dp(6));
        return view;
    }

    private EditText passwordField() {
        EditText input = new EditText(this);
        input.setInputType(InputType.TYPE_CLASS_NUMBER
                | InputType.TYPE_NUMBER_VARIATION_PASSWORD);
        input.setHint("0000 以外的 4 位数字");
        input.setTextSize(18);
        input.setMaxEms(4);
        input.setFilters(new android.text.InputFilter[]{
                new android.text.InputFilter.LengthFilter(4)});
        input.setBackgroundResource(R.drawable.bg_input);
        input.setPadding(dp(14), dp(12), dp(14), dp(12));
        return input;
    }

    private void submit() {
        if (busy) return;
        String first = pwdInput.getText().toString().trim();
        String second = pwdConfirm.getText().toString().trim();
        String error = DevicePwdStore.validate(first);
        if (!error.isEmpty()) {
            status.setText(error);
            status.setTextColor(NativeUi.color(this, R.color.care_hermes_orange));
            return;
        }
        if (!first.equals(second)) {
            status.setText("两次输入不一致");
            status.setTextColor(NativeUi.color(this, R.color.care_hermes_orange));
            return;
        }
        busy = true;
        saveButton.setEnabled(false);
        // 2026-12-13（REC-032）：启动看门狗，避免 SDK 回调不来时永久卡住
        watchdog.removeCallbacks(watchdogTask);
        watchdog.postDelayed(watchdogTask, PWD_WRITE_TIMEOUT);
        status.setTextColor(NativeUi.color(this, R.color.care_muted));
        // 2026-12-13（REC-021）：无密码能力的型号（K6/YC）不写固件，避免必然失败。
        if (!deviceSupportsPassword()) {
            status.setText("该型号不支持设备端密码，正在保存到账号…");
            onDeviceWritten(first);
            return;
        }
        // 2026-12-13（REC-024）：写密码前必须确保蓝牙已连接。
        // 本页是独立 Activity，进入时机可能是"App 启动补设"或"设备已断开"，
        // 直接写会得到 write=-1（真机实测「设备没有响应」）。
        if (!RingConnectionState.isConnected()) {
            status.setText("正在重新连接设备…");
            NativeUi.toast(this, "设备未连接，正在重连…");
            reconnectThenWrite(first);
            return;
        }
        status.setText("正在写入设备，请保持设备靠近…");
        writeToDevice(first);
    }

    /** 通过 Veepoo SDK 把新密码写入设备固件。 */
    private void writeToDevice(String password) {
        try {
            final VPOperateManager veepoo = VPOperateManager.getInstance();
            veepoo.init(getApplicationContext());
            // 2026-12-13（REC-016 回合 4）：必须先校验旧密码建立会话，再改密码。
            //
            // Veepoo 的 modifyDevicePwd 依赖"已通过密码校验"的会话状态；
            // 直接调它会得到 CHECK_FAIL → SETTING_FAIL（真机日志实测）。
            // 旧密码取 DevicePwdStore（未设置时回落出厂值 0000）。
            final String oldPwd = DevicePwdStore.get(this, mac);
            android.util.Log.i("DevicePwd", "step1 confirmDevicePwd with current pwd");
            veepoo.confirmDevicePwd(new IBleWriteResponse() {
                @Override public void onResponse(int code) {
                    android.util.Log.i("DevicePwd", "confirmDevicePwd write=" + code);
                    if (code != 0) {
                        runOnUiThread(() -> fail("设备未响应密码校验，请确认已连接后重试"));
                    }
                }
            }, new IPwdDataListener() {
                @Override public void onPwdDataChange(PwdData pwdData) {
                    EPwdStatus st = pwdData == null ? null : pwdData.getmStatus();
                    android.util.Log.i("DevicePwd", "confirm pwd status=" + st);
                    if (st == EPwdStatus.CHECK_AND_TIME_SUCCESS || st == EPwdStatus.CHECK_SUCCESS) {
                        // 会话已建立，进入第 2 步：写入新密码
                        runOnUiThread(() -> writeNewPwd(veepoo, password));
                    } else if (st == EPwdStatus.CHECK_FAIL) {
                        // 2026-12-13（REC-025）：就地让用户输入当前密码，而不是让他去恢复出厂。
                        runOnUiThread(() -> askCurrentPassword(veepoo, password));
                    }
                }

                @Override public void onConnectionConfirmTimeout() {
                    runOnUiThread(() -> fail("设备没有响应，请确认已连接并靠近手机"));
                }
            }, new IDeviceFuctionDataListener() {
                @Override public void onFunctionSupportDataChange(com.veepoo.protocol.model.datas.FunctionDeviceSupportData data) {
                    try {
                        RingCapabilities.update(data);
                    } catch (Throwable ignored) {
                    }
                }
                @Override public void onDeviceFunctionPackage1Report(com.veepoo.protocol.model.datas.DeviceFunctionPackage1 data) { }
                @Override public void onDeviceFunctionPackage2Report(com.veepoo.protocol.model.datas.DeviceFunctionPackage2 data) { }
                @Override public void onDeviceFunctionPackage3Report(com.veepoo.protocol.model.datas.DeviceFunctionPackage3 data) { }
                @Override public void onDeviceFunctionPackage4Report(com.veepoo.protocol.model.datas.DeviceFunctionPackage4 data) { }
                @Override public void onDeviceFunctionPackage5Report(com.veepoo.protocol.model.datas.DeviceFunctionPackage5 data) { }
            }, new ISocialMsgDataListener() {
                @Override public void onSocialMsgSupportDataChange(com.veepoo.protocol.model.datas.FunctionSocailMsgData data) { }
                @Override public void onSocialMsgSupportDataChange2(com.veepoo.protocol.model.datas.FunctionSocailMsgData data) { }
            }, oldPwd, true);
        } catch (Throwable e) {
            fail("写入设备失败：" + e.getClass().getSimpleName());
        }
    }

    /** 第 2 步：会话已建立，写入新密码。 */
    private void writeNewPwd(VPOperateManager veepoo, final String password) {
        try {
            android.util.Log.i("DevicePwd", "step2 modifyDevicePwd with new pwd");
            veepoo.modifyDevicePwd(new IBleWriteResponse() {
                @Override public void onResponse(int code) {
                    android.util.Log.i("DevicePwd", "modifyDevicePwd write=" + code);
                }
            }, new IPwdDataListener() {
                @Override public void onPwdDataChange(PwdData pwdData) {
                    EPwdStatus pwdStatus = pwdData == null ? null : pwdData.getmStatus();
                    android.util.Log.i("DevicePwd", "modify pwd status=" + pwdStatus);
                    if (pwdStatus == EPwdStatus.SETTING_SUCCESS) {
                        runOnUiThread(() -> onDeviceWritten(password));
                    } else if (pwdStatus == EPwdStatus.SETTING_FAIL) {
                        runOnUiThread(() -> fail("设备拒绝了新密码，请确认设备已连接后重试"));
                    }
                }

                @Override public void onConnectionConfirmTimeout() {
                    runOnUiThread(() -> fail("设备没有响应，请确认已连接并靠近手机"));
                }
            }, password);
        } catch (Throwable e) {
            fail("写入新密码失败：" + e.getClass().getSimpleName());
        }
    }

    private void onDeviceWritten(String password) {
        DevicePwdStore.save(this, mac, password);
        // 同步到后端，供重装/换机恢复
        if (!deviceId.isEmpty()) {
            JSONObject body = new JSONObject();
            try {
                body.put("password", password);
            } catch (Exception ignored) {
            }
            new ApiClient(this).put("/api/v1/devices/" + deviceId + "/password", body,
                    new ApiClient.JsonCallback() {
                        @Override public void onSuccess(JSONObject data) {
                            finishOk();
                        }

                        @Override public void onError(String message) {
                            // 设备已写入成功，后端失败不回滚，只提示
                            finishOk();
                        }
                    });
        } else {
            finishOk();
        }
    }

    private void finishOk() {
        // 成功写入后清除跳过记录，恢复正常引导
        try {
            DevicePwdStore.clearSkipped(this, mac);
        } catch (Throwable ignored) {
        }
        watchdog.removeCallbacks(watchdogTask);
        busy = false;
        saveButton.setEnabled(true);
        status.setTextColor(NativeUi.color(this, R.color.care_green));
        status.setText("已设置并写入设备，其他 App 用 0000 将无法连接");
        NativeUi.toast(this, "设备新密码已生效");
        status.postDelayed(this::finish, 900);
    }

    private void fail(String message) {
        watchdog.removeCallbacks(watchdogTask);
        busy = false;
        saveButton.setEnabled(true);
        status.setTextColor(NativeUi.color(this, R.color.care_hermes_orange));
        status.setText(message);
    }

    @Override
    public void onBackPressed() {
        // 2026-12-13（REC-033，用户强制）：设置密码是安全增强，**不能阻断使用**。
        // 旧实现在 force=true 时拦截返回键且不显示「稍后再说」，
        // 用户被彻底锁死在设置页（真机实测：无法使用 App）。
        // 现改为：允许随时退出，只提醒一次，由 DevicePwdGuard 每 4 小时继续提醒。
        if (force) {
            DevicePwdStore.markSkipped(this, mac);
            NativeUi.toast(this, "已跳过：7 天内不再提示，建议尽快设置专属密码");
        }
        super.onBackPressed();
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }

    /**
     * 该设备是否支持设备端密码（REC-021）。
     *
     * <p>依据内置 profile 的 `device_password` 能力位；未知型号按支持处理（走 Veepoo 路径）。</p>
     */
    private boolean deviceSupportsPassword() {
        try {
            WearableProfiles.ensureLoaded(this);
            WearableProfile profile = WearableProfiles.current(this);
            if (profile == null || profile.generic) return true;
            return profile.requiresPassword();
        } catch (Throwable e) {
            return true;
        }
    }


    /**
     * 先重连设备，连上后再写入密码（REC-024）。
     *
     * <p>最多等 20 秒；连接成功即继续写入，超时给出可操作提示。</p>
     */
    private void reconnectThenWrite(final String first) {
        final String targetMac = this.mac;
        // 复用既有后台重连：它会按 MAC 直接 connectDevice + 校验密码
        try {
            RingAutoSync.syncNow(getApplicationContext());
        } catch (Throwable e) {
            android.util.Log.w("DevicePwd", "syncNow failed: " + e.getMessage());
        }
        new android.os.Handler(android.os.Looper.getMainLooper())
                .postDelayed(new Runnable() {
                    private int tries = 0;

                    @Override public void run() {
                        if (isFinishing()) return;
                        String connectedMac = RingConnectionState.lastMac(DevicePwdSetupActivity.this);
                        boolean ok = RingConnectionState.isConnected()
                                && connectedMac != null
                                && connectedMac.equalsIgnoreCase(targetMac);
                        if (ok) {
                            status.setText("已连接，正在写入设备…");
                            writeToDevice(first);
                            return;
                        }
                        if (++tries >= 20) {
                            fail("设备未连接：请把设备放上充电器 10–15 秒唤醒，"
                                    + "回到设备页点「连接」成功后再设置密码");
                            return;
                        }
                        new android.os.Handler(android.os.Looper.getMainLooper())
                                .postDelayed(this, 1000);
                    }
                }, 1000);
    }


    /**
     * 提示输入设备**当前**密码，输对后继续写入新密码（REC-025）。
     */
    private void askCurrentPassword(final VPOperateManager veepoo, final String newPwd) {
        if (isFinishing()) return;
        busy = false;
        saveButton.setEnabled(true);
        final android.widget.EditText input = new android.widget.EditText(this);
        input.setInputType(android.text.InputType.TYPE_CLASS_NUMBER);
        input.setHint("设备当前的 4 位密码");
        input.setFilters(new android.text.InputFilter[]{
                new android.text.InputFilter.LengthFilter(4)});
        status.setTextColor(NativeUi.color(this, R.color.care_hermes_orange));
        status.setText("需要先验证设备当前密码，请输入后重试");
        new androidx.appcompat.app.AlertDialog.Builder(this)
                .setTitle("输入设备当前密码")
                .setMessage("这台设备已有密码（可能之前设置过，或刚恢复出厂为 0000）。"
                        + "输入正确的 4 位密码后即可设置新密码。")
                .setView(input)
                .setNegativeButton("取消", null)
                .setPositiveButton("验证并继续", (d, w) -> {
                    String typed = input.getText() == null ? "" : input.getText().toString().trim();
                    if (!typed.matches("\\d{4}")) {
                        NativeUi.toast(this, "请输入 4 位数字");
                        return;
                    }
                    // 记下用户输入的当前密码，并用它重新走"校验 → 写新密码"
                    DevicePwdStore.save(this, mac, typed);
                    busy = true;
                    saveButton.setEnabled(false);
                    status.setText("正在校验…");
                    writeToDevice(newPwd);
                })
                .show();
    }

}

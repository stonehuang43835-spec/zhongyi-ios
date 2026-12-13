package com.lingdong.kangyang.voice;

import android.Manifest;
import android.content.BroadcastReceiver;
import android.content.IntentFilter;
import androidx.core.content.ContextCompat;
import android.bluetooth.BluetoothAdapter;
import android.bluetooth.BluetoothManager;
import android.bluetooth.le.BluetoothLeScanner;
import android.bluetooth.le.ScanCallback;
import android.bluetooth.le.ScanResult;
import android.bluetooth.le.ScanSettings;
import android.content.Context;
import android.content.Intent;
import android.os.Handler;
import android.os.Looper;
import android.content.pm.PackageManager;
import android.graphics.Color;
import android.os.Build;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.util.Log;
import android.widget.Button;
import android.widget.FrameLayout;
import android.widget.ScrollView;
import android.widget.EditText;
import android.text.InputType;
import android.widget.LinearLayout;
import android.widget.ProgressBar;
import android.widget.TextView;
import android.widget.Toast;

import androidx.core.app.ActivityCompat;
import androidx.core.content.ContextCompat;
import androidx.core.widget.NestedScrollView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import com.inuker.bluetooth.library.Code;
import com.inuker.bluetooth.library.model.BleGattProfile;
import com.inuker.bluetooth.library.search.SearchResult;
import com.inuker.bluetooth.library.search.response.SearchResponse;
import com.veepoo.protocol.VPOperateManager;
import com.veepoo.protocol.listener.base.IBleWriteResponse;
import com.veepoo.protocol.listener.base.IConnectResponse;
import com.veepoo.protocol.listener.base.INotifyResponse;
import com.veepoo.protocol.listener.data.IDeviceFuctionDataListener;
import com.veepoo.protocol.listener.data.IPwdDataListener;
import com.veepoo.protocol.listener.data.ISocialMsgDataListener;
import com.veepoo.protocol.listener.data.IBPDetectDataListener;
import com.veepoo.protocol.listener.data.ITemptureDetectDataListener;
import com.veepoo.protocol.model.datas.BpData;
import com.veepoo.protocol.model.datas.TemptureDetectData;
import com.veepoo.protocol.model.enums.EBPDetectModel;
import com.veepoo.protocol.model.enums.EBPDetectStatus;
import com.veepoo.protocol.model.datas.DeviceFunctionPackage1;
import com.veepoo.protocol.model.datas.DeviceFunctionPackage2;
import com.veepoo.protocol.model.datas.DeviceFunctionPackage3;
import com.veepoo.protocol.model.datas.DeviceFunctionPackage4;
import com.veepoo.protocol.model.datas.DeviceFunctionPackage5;
import com.veepoo.protocol.model.datas.FunctionDeviceSupportData;
import com.veepoo.protocol.model.datas.FunctionSocailMsgData;
import com.veepoo.protocol.model.datas.PwdData;

import com.yucheng.ycbtsdk.Constants;
import com.yucheng.ycbtsdk.YCBTClient;
import com.yucheng.ycbtsdk.bean.ScanDeviceBean;
import com.yucheng.ycbtsdk.response.BleConnectResponse;
import com.yucheng.ycbtsdk.response.BleScanResponse;

import java.util.HashSet;
import java.util.Set;

import org.json.JSONArray;
import org.json.JSONObject;

/** 灵动 SDK 智能穿戴设备：扫描、连接、断开。 */
@android.annotation.SuppressLint("MissingPermission")
public class YuchengRingActivity extends BaseActivity {
    public static String pendingAction;

    private MaterialButton womenButton;
    private MaterialButton ecgButton;
    private LinearLayout deviceList;
    private LinearLayout savedDevicesBox;
    private View savedDevicesTitle;
    private TextView status;
    private MaterialButton scanButton;
    private boolean measuring;
    /** 测量中的状态提示（真实设备进度；无真实进度时用动态百分比兜底）。 */
    private AnalysisProgress measureProgress;
    /** 测量中的真实设备进度条（文字与进度条统一爱马仕橙）。 */
    private ProgressBar measureBar;
    private BroadcastReceiver ringSyncReceiver;

    @Override
    protected void onStart() {
        super.onStart();
        ringSyncReceiver = new BroadcastReceiver() {
            @Override public void onReceive(android.content.Context context, android.content.Intent intent) {
                // 后台静默同步完成：数据已写入，直接更新状态，不要再触发连接/校验。
                if (status != null) status.setText(getString(R.string.yc_connected) + "（Veepoo）");
                if (syncStatus != null) {
                    syncStatus.setText("后台同步完成 · " + WearableFreshness.updatedLabel(System.currentTimeMillis()));
                }
                // 同步结束后继续自动扫描，保证新到的 YC/其他 SDK 设备能被发现并弹框。
                scheduleAutoScan();
            }
        };
        ContextCompat.registerReceiver(this, ringSyncReceiver,
                new IntentFilter(RingAutoSync.ACTION_RING_SYNCED), ContextCompat.RECEIVER_NOT_EXPORTED);
        // YC SDK 可能在我们注册回调之前就已自动重连（或从其他页面连接成功），
        // 单靠 BleConnectResponse 会漏掉状态，必须主动查询当前连接状态。
        scanHandler.postDelayed(this::checkYuchengConnectionState, 400);
    }

    /** 旧版本把 YC 后端 profile 存成 generic；按已连接 SDK/MAC 识别，避免误走 Veepoo 守卫。 */
    private boolean looksLikeYucheng(String mac) {
        if (mac == null || mac.isEmpty()) return false;
        try {
            if (YCBTClient.connectState() == Constants.BLEState.ReadWriteOK) {
                String bound = YCBTClient.getBindDeviceMac();
                if (bound != null && bound.equalsIgnoreCase(mac)) return true;
            }
        } catch (Throwable ignored) {
        }
        try {
            RingDeviceStore store = new RingDeviceStore(getApplicationContext());
            String profileId = store.profileId();
            if ("yucheng_ring".equalsIgnoreCase(profileId)) return true;
            // 旧版本后端回填 generic_wearable，但本地最近上报的 source 仍是 yucheng；
            // 用它迁移旧绑定，避免 App 重启后误走 Veepoo 归属校验。
            String metrics = store.lastMetricsJson();
            if (metrics != null && metrics.contains("\"source\":\"yucheng\"")) return true;
        } catch (Throwable ignored) {
        }
        // 本页的"上次设备"不可能是任意标准 BLE；YC 的 MAC 前缀不在 Veepoo 已知设备内，
        // 旧版本 profile 丢失时按排除法回退到 YC，绝不能再交给 Veepoo 归属校验。
        String upper = mac.toUpperCase(java.util.Locale.ROOT);
        return !upper.equals("41:42:1D:C0:9C:BA") && !upper.equals("EA:53:FE:52:50:28");
    }

    private void checkYuchengConnectionState() {
        if (isFinishing() || ycStateHandled) return;
        try {
            if (YCBTClient.connectState() != Constants.BLEState.ReadWriteOK) return;
            String mac = YCBTClient.getBindDeviceMac();
            if (mac == null || mac.isEmpty()) mac = RingConnectionState.lastMac(this);
            if (mac == null || mac.isEmpty()) return;
            ycStateHandled = true;
            connectingMac = mac;
            connectingYc = false;
            onYuchengConnected();
        } catch (Throwable ignored) {
        }
    }

    @Override
    protected void onStop() {
        if (ringSyncReceiver != null) {
            try {
                unregisterReceiver(ringSyncReceiver);
            } catch (Throwable ignored) {
            }
            ringSyncReceiver = null;
        }
        super.onStop();
    }

    private final Set<String> seen = new HashSet<>();
    private final Handler scanHandler = new Handler(Looper.getMainLooper());
    private BluetoothLeScanner standardScanner;
    private ScanCallback standardCallback;
    private boolean autoScan;
    /** 为空=扫描全部内置设备；否则只展示该型号（智能穿戴设备总页按型号进入）。 */
    private String targetProfileId = "";
    /** 从总页「立即读取并同步」进入时，加载完成后自动触发一次读取。 */
    private boolean autoSync;
    private MaterialButton syncButton;

    private String targetLabel() {
        switch (targetProfileId) {
            case "veepoo_iz18": return "IZ18 智能戒指";
            case "veepoo_c16": return "C16 智能手环";
            case "yucheng_ring": return "玉成智能戒指";
            default: return "智能穿戴设备";
        }
    }

    private boolean targetIs(String profileId) {
        return profileId != null && profileId.equalsIgnoreCase(targetProfileId);
    }
    private final Set<String> veepooMacs = new HashSet<>();
    /** 已确认是 IZ18/LZ18/Veepoo 智能穿戴设备的设备；只有这些才允许走 connectVeepoo，避免点到无名设备连错。 */
    private final Set<String> ringMacs = new HashSet<>();
    private VPOperateManager veepoo;
    private boolean veepooScanning;
    private String connectingMac;
    /** 本次会话是否已弹过设备密码设置页，避免重复弹。 */
    private boolean devicePwdPrompted;
    /** 2026-12-13（REC-022）：本次是否刚完成绑定（强制走设置新密码）。 */
    private boolean bindJustCompleted = false;
    /** 2026-12-13（REC-026）：设置密码页已启动，避免重复拉起。 */
    private boolean launchingPwdSetup = false;
    /** 2026-12-13（REC-030）：设置密码引导互斥，避免两台设备同时弹窗互相顶掉。 */
    private boolean pwdGuideInFlight = false;
    private String pendingPwdGuideMac = "";
    private String pendingPwdGuideName = "";
    private boolean connectingYc;
    private boolean autoScanPending;
    private boolean autoConnectPrompted;
    private boolean ycStateHandled;
    private boolean boundConflictShown;
    private final java.util.LinkedHashMap<String, String> autoCandidates = new java.util.LinkedHashMap<>();
    private boolean autoChooserScheduled;
    private final java.util.Map<String, String> deviceNames = new java.util.HashMap<>();
    /** YC SDK 连接需要 BluetoothDevice（新版 SDK 移除了 connectBle(String)）。 */
    private final java.util.Map<String, android.bluetooth.BluetoothDevice> ycDevices = new java.util.HashMap<>();
    private TextView syncStatus;
    private TextView statusHint;
    private View k6Fallback;
    private TextView k6FallbackSub;
    private K6Session k6Session;
    private boolean k6AutoSyncScheduled;

    private final BleConnectResponse connectResponse = code -> runOnUiThread(() -> {
        if (code == Constants.BLEState.ReadWriteOK) {
            status.setText(R.string.yc_connected);
            if (connectingYc) {
                connectingYc = false;
                onYuchengConnected();
            }
        } else if (code == Constants.BLEState.Connecting) {
            status.setText(UiTranslator.tr(YuchengRingActivity.this, "正在连接玉成设备…"));
        } else if (code == Constants.BLEState.Connected
                || code == Constants.BLEState.ServicesDiscovered
                || code == Constants.BLEState.CharacteristicDiscovered
                || code == Constants.BLEState.CharacteristicNotification) {
            status.setText(UiTranslator.tr(YuchengRingActivity.this, "设备已连接，正在初始化…"));
        } else if (code == Constants.BLEState.Disconnect) {
            status.setText(R.string.yc_disconnected);
            connectingYc = false;
            ycStateHandled = false;
        } else if (code == Constants.BLEState.TimeOut || code == Constants.BLEState.NotOpen) {
            connectingYc = false;
            status.setText(UiTranslator.tr(YuchengRingActivity.this, "玉成连接超时/蓝牙未打开，请重试或检查设备电量"));
        } else {
            status.setText(getString(R.string.yc_connect_failed) + " (" + code + ")");
        }
    });

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        targetProfileId = getIntent() == null ? "" : getIntent().getStringExtra("profile_id");
        if (targetProfileId == null) targetProfileId = "";
        autoSync = getIntent() != null && getIntent().getBooleanExtra("auto_sync", false);
        NativeUi.statusBar(this, true);
        LinearLayout root = NativeUi.column(this);
        root.setPadding(dp(20), dp(12), dp(20), dp(28));
        root.setBackgroundColor(ContextCompat.getColor(this, R.color.care_bg));

        // ---- 顶部标题（与全站页面一致：圆形返回 + eyebrow + 大标题）----
        LinearLayout header = NativeUi.row(this);
        FrameLayout backBox = new FrameLayout(this);
        backBox.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_surface), 21));
        backBox.addView(NativeUi.icon(this, R.drawable.ic_back, R.color.care_ink),
                new FrameLayout.LayoutParams(dp(18), dp(18), Gravity.CENTER));
        backBox.setOnClickListener(v -> finish());
        header.addView(backBox, new LinearLayout.LayoutParams(dp(42), dp(42)));
        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(dp(14), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "SMART WEARABLE"));
        titles.addView(NativeUi.title(this,
                targetProfileId.isEmpty() ? "智能穿戴设备" : targetLabel()));
        header.addView(titles, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        root.addView(header);

        // ---- 连接状态卡 ----
        MaterialCardView statusCard = NativeUi.card(this);
        LinearLayout statusBody = NativeUi.row(this);
        statusBody.setPadding(dp(16), dp(16), dp(16), dp(16));
        statusBody.addView(NativeUi.iconCircle(this, R.drawable.ic_watch,
                R.color.care_purple, R.color.care_lavender));
        LinearLayout statusTexts = NativeUi.column(this);
        statusTexts.setPadding(dp(12), 0, 0, 0);
        status = NativeUi.text(this, "正在准备…", 13,
                NativeUi.color(this, R.color.care_ink), true);
        status.setText(getString(R.string.yc_scan_hint));
        statusTexts.addView(status);
        measureBar = new ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal);
        measureBar.setMax(100);
        measureBar.setVisibility(android.view.View.GONE);
        AnalysisProgress.tint(measureBar);
        LinearLayout.LayoutParams measureBarLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, dp(4));
        measureBarLp.topMargin = dp(6);
        statusTexts.addView(measureBar, measureBarLp);
        LinearLayout.LayoutParams statusHintLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        statusHintLp.topMargin = dp(4);
        statusHint = NativeUi.body(this,
                "若列表中无目标设备：请先关闭厂商 App/断开其连接，或让智能穿戴设备离开充电盒重新广播。");
        statusTexts.addView(statusHint, statusHintLp);
        statusBody.addView(statusTexts, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        statusCard.addView(statusBody);
        root.addView(statusCard, cardLp());

        // ---- 连接操作卡 ----
        MaterialCardView actionCard = NativeUi.card(this);
        LinearLayout actionBody = NativeUi.column(this);
        actionBody.setPadding(dp(16), dp(16), dp(16), dp(16));
        actionBody.addView(NativeUi.text(this,
                targetProfileId.isEmpty() ? "连接智能穿戴设备" : "连接 " + targetLabel(), 15,
                NativeUi.color(this, R.color.care_ink), true));
        LinearLayout.LayoutParams actionDescLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        actionDescLp.topMargin = dp(4);
        actionBody.addView(NativeUi.body(this,
                "通过智能穿戴设备 SDK 直接扫描连接，不要在系统蓝牙里配对；密码校验（默认 0000）完成后才会读取数据。"), actionDescLp);

        scanButton = NativeUi.primaryButton(this, getString(R.string.yc_scan));
        scanButton.setOnClickListener(v -> startScan());
        LinearLayout.LayoutParams scanLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        scanLp.topMargin = dp(14);
        actionBody.addView(scanButton, scanLp);

        actionBody.addView(NativeUi.divider(this));
        actionBody.addView(NativeUi.text(this, "手动连接", 13,
                NativeUi.color(this, R.color.care_ink), true));
        final EditText macInput = NativeUi.input(this, "输入设备 MAC，例如 E1:21:8C:AF:A4:5E", false);
        macInput.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS);
        actionBody.addView(macInput);
        MaterialButton manualConnect = NativeUi.ghostButton(this, "按 MAC 连接设备");
        manualConnect.setOnClickListener(v -> {
            String mac = macInput.getText().toString().trim().toUpperCase();
            if (mac.isEmpty()) {
                status.setText(UiTranslator.tr(YuchengRingActivity.this, "请先输入设备的 MAC"));
                return;
            }
            stopStandardScan();
            status.setText("正在按 MAC 连接 " + mac + "…");
            if (veepoo == null) {
                try {
                    veepoo = VPOperateManager.getInstance();
                    veepoo.init(getApplicationContext());
                } catch (Throwable e) {
                    Log.e("YuchengRing", "Veepoo init failed", e);
                }
            }
            if (veepoo != null) {
                try {
                    connectVeepoo(mac);
                } catch (Throwable e) {
                    Log.e("YuchengRing", "manual connect failed", e);
                    status.setText("连接异常：" + e.getClass().getSimpleName() + " " + e.getMessage());
                }
            } else {
                status.setText(UiTranslator.tr(YuchengRingActivity.this, "Veepoo SDK 初始化失败，请查看日志"));
            }
        });
        LinearLayout.LayoutParams manualLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        manualLp.topMargin = dp(10);
        actionBody.addView(manualConnect, manualLp);

        MaterialButton manualYc = NativeUi.ghostButton(this, "按 MAC 连接玉成设备");
        manualYc.setOnClickListener(v -> {
            String mac = macInput.getText().toString().trim().toUpperCase();
            if (mac.isEmpty()) {
                status.setText(UiTranslator.tr(YuchengRingActivity.this, "请先输入设备的 MAC"));
                return;
            }
            connectDeviceByMac(mac);
        });
        actionBody.addView(manualYc, manualLp);
        if (!targetProfileId.isEmpty() && !"yucheng_ring".equalsIgnoreCase(targetProfileId)) {
            manualYc.setVisibility(View.GONE);
        }

        actionBody.addView(NativeUi.divider(this));
        MaterialButton disconnect = NativeUi.ghostButton(this, getString(R.string.yc_disconnect));
        disconnect.setTextColor(NativeUi.color(this, R.color.care_sos));
        disconnect.setOnClickListener(v -> {
            try {
                if (veepoo != null) {
                    veepoo.disconnectWatch(new IBleWriteResponse() {
                        @Override public void onResponse(int code) {
                            Log.i("YuchengRing", "Veepoo disconnectWatch response=" + code);
                        }
                    });
                }
            } catch (Throwable e) {
                Log.e("YuchengRing", "Veepoo disconnect failed", e);
            }
            try {
                YCBTClient.disconnectBle();
            } catch (Throwable ignored) {
            }
            RingConnectionState.setDisconnected(this);
            status.setText(R.string.yc_disconnected);
            if (syncStatus != null) syncStatus.setText(UiTranslator.tr(YuchengRingActivity.this, "已断开连接"));
        });
        actionBody.addView(disconnect, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        MaterialButton unbind = NativeUi.ghostButton(this, "解绑智能穿戴设备（释放给其他账户）");
        unbind.setTextColor(NativeUi.color(this, R.color.care_sos));
        unbind.setOnClickListener(v -> confirmUnbindRing());
        LinearLayout.LayoutParams unbindLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        unbindLp.topMargin = dp(8);
        actionBody.addView(unbind, unbindLp);

        actionCard.addView(actionBody);
        root.addView(actionCard, cardLp());

        // ---- 健康数据卡 ----
        MaterialCardView dataCard = NativeUi.card(this);
        LinearLayout dataBody = NativeUi.column(this);
        dataBody.setPadding(dp(16), dp(16), dp(16), dp(16));
        dataBody.addView(NativeUi.text(this, "健康数据", 15,
                NativeUi.color(this, R.color.care_ink), true));
        LinearLayout.LayoutParams dataDescLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        dataDescLp.topMargin = dp(4);
        WearableCapabilities caps = WearableCapabilities.current(this);
        StringBuilder desc = new StringBuilder("读取电量、步数、睡眠、心率、血氧");
        if (caps.supports("blood_pressure")) desc.append("、血压");
        if (caps.supports("hrv")) desc.append("、HRV");
        if (caps.supports("stress")) desc.append("、压力");
        if (caps.supports("temperature")) desc.append("、体温");
        desc.append("，并同步到当前成员的健康档案。");
        dataBody.addView(NativeUi.body(this, desc.toString()), dataDescLp);
        RingDeviceStore previewStore = new RingDeviceStore(getApplicationContext());
        String lastSync = previewStore.lastSyncText();
        if (!targetProfileId.isEmpty() && !boundDeviceMatchesTarget()) lastSync = "";
        syncStatus = NativeUi.text(this, lastSync.isEmpty()
                ? "尚未读取数据" : "上次同步：" + lastSync + " · " + WearableFreshness.updatedLabel(previewStore.lastSyncAt()), 11,
                NativeUi.color(this, R.color.care_sub), false);
        LinearLayout.LayoutParams syncLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        syncLp.topMargin = dp(10);
        dataBody.addView(syncStatus, syncLp);
        syncButton = NativeUi.primaryButton(this, "立即读取并同步");
        syncButton.setOnClickListener(v -> readAndSync());
        LinearLayout.LayoutParams syncBtnLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        syncBtnLp.topMargin = dp(12);
        dataBody.addView(syncButton, syncBtnLp);

        // 静息实时测量：设备历史里的血压/体温是周期估算值，想拿"此刻"的值走手动测量。
        LinearLayout measureRow = NativeUi.row(this);
        LinearLayout.LayoutParams measureLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        measureLp.topMargin = dp(10);
        MaterialButton bpButton = NativeUi.ghostButton(this, "静息测一次血压");
        bpButton.setOnClickListener(v -> measureBp());
        measureRow.addView(bpButton, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        MaterialButton tempButton = NativeUi.ghostButton(this, "测一次体温");
        tempButton.setOnClickListener(v -> measureTemperature());
        LinearLayout.LayoutParams tempBtnLp = new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        tempBtnLp.leftMargin = dp(8);
        measureRow.addView(tempButton, tempBtnLp);
        dataBody.addView(measureRow, measureLp);

        // 能力位驱动：新 SDK 只要在 profile 里声明能力，按钮自动显隐。
        if (!caps.supports("blood_pressure")) bpButton.setVisibility(View.GONE);
        if (!caps.supports("temperature")) tempButton.setVisibility(View.GONE);
        MaterialButton capabilitiesButton = NativeUi.ghostButton(this, "设备能力 / 更多查看");
        capabilitiesButton.setOnClickListener(v -> startActivity(new Intent(this, DeviceCapabilitiesActivity.class)));
        LinearLayout.LayoutParams capLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        capLp.topMargin = dp(8);
        dataBody.addView(capabilitiesButton, capLp);

        LinearLayout careRow = NativeUi.row(this);
        LinearLayout.LayoutParams careLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        careLp.topMargin = dp(8);
        womenButton = NativeUi.ghostButton(this, "生理期 / 排卵期");
        womenButton.setOnClickListener(v -> startActivity(new Intent(this, WomenHealthActivity.class)));
        ecgButton = NativeUi.ghostButton(this, "测一次心电图");
        ecgButton.setOnClickListener(v -> startActivity(new Intent(this, EcgMeasureActivity.class)));
        // 2026-12-12 规则修正：不得用 ecgNativeAvailable（native 库是否加载）决定入口显隐。
        // IZ18 的 ECG 已在前后端 profile 恢复为 true；native 加载失败应由 EcgMeasureActivity 明确报错，
        // 而不是把「测一次心电图」按钮藏掉（隐藏能力违反 P0「硬件能力禁止屏蔽」）。
        boolean ecgSupported = caps.supports("ecg");
        android.util.Log.i("RingCaps", "ecg button build: known=" + RingCapabilities.known
                + " fn=" + RingCapabilities.hasFunction("ecg")
                + " native=" + RingCapabilities.ecgNativeAvailable(this)
                + " profile=" + caps.profileId()
                + " supported=" + ecgSupported);
        if (!ecgSupported) ecgButton.setVisibility(View.GONE);
        if (!caps.supports("women_health")) womenButton.setVisibility(View.GONE);
        LinearLayout.LayoutParams careBtnLp = new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        careBtnLp.rightMargin = dp(6);
        careRow.addView(womenButton, careBtnLp);
        careRow.addView(ecgButton, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        dataBody.addView(careRow, careLp);
        dataCard.addView(dataBody);
        root.addView(dataCard, cardLp());

        // ---- 我的设备（多设备列表 + active 切换） ----
        savedDevicesTitle = NativeUi.sectionTitle(this, "我的设备");
        root.addView(savedDevicesTitle);
        savedDevicesBox = NativeUi.column(this);
        LinearLayout.LayoutParams savedLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        savedLp.topMargin = dp(6);
        root.addView(savedDevicesBox, savedLp);

        // ---- 附近设备 ----
        root.addView(NativeUi.sectionTitle(this, "附近设备"));
        root.addView(NativeUi.body(this,
                "点击设备卡连接；IZ18 · Veepoo 会在扫描结束后自动置顶。"));
        deviceList = NativeUi.column(this);
        LinearLayout.LayoutParams listLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        listLp.topMargin = dp(8);
        root.addView(deviceList, listLp);
        k6Fallback = buildK6FallbackCard();
        root.addView(k6Fallback, cardLp());

        NestedScrollView scroll = NativeUi.scroll(this, root);
        setContentView(scroll);
        setupK6Session();
        if (autoSync) {
            syncButton.postDelayed(() -> {
                if (!isFinishing() && syncButton.isEnabled()) syncButton.performClick();
            }, 1200);
        }
        YCBTClient.registerBleStateChange(connectResponse);
        WearableProfiles.ensureLoaded(this);
        // 所有内置 SDK 设备优先：进入设备页默认自动扫描；调用方显式 auto_scan=false 可关闭。
        autoScan = getIntent() == null || getIntent().getBooleanExtra("auto_scan", true);
        try {
            veepoo = VPOperateManager.getInstance();
            veepoo.init(getApplicationContext());
        } catch (Throwable ignored) {
            veepoo = null;
        }
        requestBlePermissions();
        RingConnectionState.load(this);
        autoScanPending = autoScan;
        // 进入页面时优先恢复上次连接：用户退出页面/重开 App 后不应该“看不出连接状态”。
        String lastMac = RingConnectionState.lastMac(this);
        if (RingAutoSync.isRunning()) {
            // 启动后后台自动同步正在进行：进入页面不要再发起一次连接/密码校验，等同步完成广播。
            status.setText(UiTranslator.tr(YuchengRingActivity.this, "正在自动同步智能穿戴设备数据…"));
        } else if (RingConnectionState.isConnected() && boundDeviceMatchesTarget()) {
            String name = new RingDeviceStore(getApplicationContext()).displayName();
            // 2026-12-12：电量统一走可信度判定，不再直接读 store.battery() 拼文案。
            // 旧实现在档位误读/旧值时会显示「已连接 · 电量 80%」，而设备其实早已失联或没电。
            WearableBattery.Verdict verdict = WearableBattery.evaluate(this);
            String nameText = name.isEmpty() ? getString(R.string.wearable_connected_generic) : name;
            if (verdict.level == WearableBattery.Level.UNKNOWN) {
                status.setText(getString(R.string.wearable_connected_battery_unknown, nameText));
            } else {
                status.setText(getString(R.string.wearable_connected_battery, nameText, verdict.percent)
                        + (verdict.current ? "" : " · ")
                        + (verdict.current ? "" : batteryLevelHint(verdict)));
            }
            // 已连接：进入页面自动读一次并同步（去重由后端保证）。
            scanHandler.postDelayed(this::readAndSync, 800);
        } else if (RingConnectionState.isConnected()) {
            // 从 C16/IZ18/YC 专属入口进来时，不能把当前连接的另一台设备当成目标设备。
            status.setText("当前连接的不是 " + targetLabel() + "；本页只扫描 " + targetLabel());
            scanHandler.postDelayed(this::startScan, 400);
        } else if (lastMac != null && !lastMac.isEmpty() && boundDeviceMatchesTarget()) {
            WearableProfile lastProfile = WearableProfiles.current(this);
            if ((lastProfile != null && "yucheng".equalsIgnoreCase(lastProfile.protocol))
                    || looksLikeYucheng(lastMac)) {
                status.setText("正在重新连接上次玉成戒指 " + lastMac + "…");
                scanHandler.postDelayed(() -> connectYuchengLast(lastMac), 600);
            } else {
                status.setText("正在自动连接上次设备 " + lastMac + "…");
                scanHandler.postDelayed(() -> connectVeepoo(lastMac), 600);
            }
        } else if (hasBlePermission() && autoScan) {
            scanHandler.postDelayed(this::startScan, 400);
        }
        // 已有上次设备也继续扫一轮；若后台同步正在跑，等同步完成广播后再扫，避免抢 BLE。
        if (autoScan) scheduleAutoScan();
        scanHandler.postDelayed(this::checkYuchengConnectionState, 700);
    }

    private void scheduleAutoScan() {
        if (!autoScan) return;
        scanHandler.postDelayed(() -> {
            if (isFinishing() || !autoScan) return;
            if (RingAutoSync.isRunning()) {
                scheduleAutoScan();
                return;
            }
            startScan();
        }, 1500);
    }

    /** 电量非新鲜时的补充说明（旧值/不可靠），避免把旧值当成当前电量。 */
    private String batteryLevelHint(WearableBattery.Verdict verdict) {
        if (verdict == null) return "";
        switch (verdict.level) {
            case AGING:
                return getString(R.string.wearable_battery_aging_suffix).replace(" · ", "");
            case STALE:
                return getString(R.string.wearable_battery_stale);
            case SUSPECT:
                return getString(R.string.wearable_battery_verify);
            default:
                return "";
        }
    }

    private LinearLayout.LayoutParams cardLp() {
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(12);
        return lp;
    }

    /** K6 兜底：不跳独立页，直接触发统一扫描。 */
    private View buildK6FallbackCard() {        MaterialCardView card = NativeUi.card(this);
        LinearLayout row = NativeUi.row(this);
        row.setGravity(Gravity.CENTER_VERTICAL);
        row.addView(NativeUi.iconCircle(this, R.drawable.ic_watch,
                R.color.care_purple, R.color.care_lavender));
        LinearLayout texts = NativeUi.column(this);
        texts.setPadding(dp(12), 0, 0, 0);
        texts.addView(NativeUi.text(this, "CoolWear K6 手环", 13,
                NativeUi.color(this, R.color.care_ink), true));
        k6FallbackSub = NativeUi.text(this, "统一扫描/连接，不再单独进入 K6 页面", 9,
                NativeUi.color(this, R.color.care_sub), false);
        texts.addView(k6FallbackSub);
        row.addView(texts, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        row.addView(NativeUi.text(this, "扫描附近设备 ›", 11,
                NativeUi.color(this, R.color.care_purple_deep), true));
        row.setOnClickListener(v -> startScan());
        card.addView(row);
        return card;
    }

    private boolean isK6Connected() {
        try {
            return getSharedPreferences("k6_connection", MODE_PRIVATE)
                    .getBoolean("connected", false);
        } catch (Throwable ignored) {
            return false;
        }
    }

    private void updateK6Fallback() {
        if (k6FallbackSub == null) return;
        k6FallbackSub.setText(isK6Connected()
                ? "已连接 · 点击查看实时数据（不写健康档案）"
                : "未检测到广播 · 点击扫描，统一页直接连接");
    }

    /** 多设备列表：显示已保存设备，点非当前设备切换 active。 */
    private void renderSavedDevices() {
        if (savedDevicesBox == null) return;
        savedDevicesBox.removeAllViews();
        // P0（2026-12-11）：先按当前登录成员裁剪，避免换账号后把上一账号的 IZ18 显示成「当前设备」。
        WearableDeviceList.pruneByMember(this);
        JSONArray devices = WearableDeviceList.list(this);
        String active = WearableDeviceList.activeMac(this);
        if (active == null || active.isEmpty()) {
            try {
                active = new RingDeviceStore(this).mac();
            } catch (Throwable ignored) {
            }
        }
        final String currentMember = new SessionStore(this).memberId();
        if (devices.length() == 0) {
            if (savedDevicesTitle != null) savedDevicesTitle.setVisibility(View.GONE);
            savedDevicesBox.setVisibility(View.GONE);
            return;
        }
        if (savedDevicesTitle != null) savedDevicesTitle.setVisibility(View.VISIBLE);
        savedDevicesBox.setVisibility(View.VISIBLE);
        for (int i = 0; i < devices.length(); i++) {
            JSONObject record = devices.optJSONObject(i);
            if (record == null) continue;
            // 2026-12-13（REC-014）：只有**已绑定到云端**的设备才进「我的设备」。
            // 旧实现把仅蓝牙连过、还没绑定的设备（device_id 为空，如刚连上的 K6/QW800）
            // 也列在这里并标「未绑定」，与下方「附近设备」重复且语义错误。
            if (!WearableDeviceList.isBound(record)) continue;
            String mac = record.optString("mac", "");
            String profile = record.optString("profile_id", "");
            String name = record.optString("display_name", "");
            if (name == null || name.trim().isEmpty()) name = savedProfileLabel(profile);
            final boolean isActive = mac != null && mac.equalsIgnoreCase(active);
            String deviceId = record.optString("device_id", "");
            String sub = savedProfileLabel(profile)
                    + (isActive ? " · 当前设备" : (deviceId.isEmpty() ? " · 未绑定" : " · 已绑定"));
            MaterialCardView card = NativeUi.card(this);
            LinearLayout row = NativeUi.row(this);
            row.setGravity(Gravity.CENTER_VERTICAL);
            row.setPadding(dp(14), dp(10), dp(14), dp(10));
            row.addView(NativeUi.iconCircle(this, R.drawable.ic_watch,
                    R.color.care_purple, R.color.care_lavender));
            LinearLayout texts = NativeUi.column(this);
            texts.setPadding(dp(12), 0, 0, 0);
            texts.addView(NativeUi.text(this, name, 13,
                    NativeUi.color(this, R.color.care_ink), true));
            texts.addView(NativeUi.text(this, sub + (mac.isEmpty() ? "" : " · " + mac), 9,
                    NativeUi.color(this, isActive ? R.color.care_purple_deep : R.color.care_sub), false));
            row.addView(texts, new LinearLayout.LayoutParams(
                    0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
            row.addView(NativeUi.text(this, isActive ? "当前" : "切换", 11,
                    NativeUi.color(this, R.color.care_purple_deep), true));
            final String targetMac = mac;
            final String targetProfile = profile;
            final String targetName = name;
            row.setOnClickListener(v -> switchToSavedDevice(targetMac, targetProfile, targetName));
            card.addView(row);
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.topMargin = dp(6);
            savedDevicesBox.addView(card, lp);
        }
    }

    private String savedProfileLabel(String profile) {
        if (profile == null) return "智能穿戴设备";
        switch (profile) {
            case "veepoo_iz18": return "IZ18 智能戒指";
            case "veepoo_c16": return "C16 智能手环";
            case "yucheng_ring": return "玉成智能戒指";
            case "coolwear_k6": return "CoolWear K6 手环";
            default: return "智能穿戴设备";
        }
    }

    private void switchToSavedDevice(String mac, String profile, String name) {
        if (mac == null || mac.isEmpty()) return;
        String active = WearableDeviceList.activeMac(this);
        if (mac.equalsIgnoreCase(active)) {
            NativeUi.toast(this, "当前已是该设备");
            return;
        }
        // 先断开当前 SDK，避免两台设备同时占用连接。
        try {
            if (veepoo != null) veepoo.disconnectWatch(code -> { });
        } catch (Throwable ignored) {
        }
        try {
            YCBTClient.disconnectBle();
        } catch (Throwable ignored) {
        }
        try {
            ce.com.cenewbluesdk.proxy.sdkhelper.BluetoothHelper.getInstance().disConnect();
        } catch (Throwable ignored) {
        }
        RingConnectionState.setDisconnected(this);
        if (!WearableDeviceList.activate(this, mac)) {
            NativeUi.toast(this, "切换失败：设备记录不完整");
            return;
        }
        RingConnectionState.setRemembered(this, mac, name);
        if ("coolwear_k6".equalsIgnoreCase(profile)) {
            autoScan = true;
            status.setText(UiTranslator.tr(YuchengRingActivity.this, "已切换设备，正在连接 K6…"));
            connectK6(mac, name);
            return;
        }
        autoScan = true;
        status.setText("已切换设备，正在扫描 " + savedProfileLabel(profile) + "…");
        startScan();
    }

    private void startScan() {
        autoScan = true;
        ycStateHandled = false;
        // 页面可能已通过 SDK 自动重连成功；不要再用扫描结果把“已连接”状态覆盖成“发现设备”。
        try {
            if (YCBTClient.connectState() == Constants.BLEState.ReadWriteOK) {
                checkYuchengConnectionState();
                return;
            }
        } catch (Throwable ignored) {
        }
        if (!hasBlePermission()) {
            requestBlePermissions();
            return;
        }
        // 先停掉上一轮扫描与待执行的 stop 回调，否则每点一次「扫描」就会多一个
        // ScanCallback 泄漏在后台，连接成功后还会继续 addDevice 把状态栏覆盖回「发现设备」。
        scanHandler.removeCallbacksAndMessages(null);
        stopStandardScan();
        try {
            YCBTClient.stopScanBle();
        } catch (Throwable ignored) {
        }
        seen.clear();
        autoConnectPrompted = false;
        autoCandidates.clear();
        autoChooserScheduled = false;
        boundConflictShown = false;
        deviceList.removeAllViews();
        if (k6Fallback != null) k6Fallback.setVisibility(View.VISIBLE);
        status.setText(getString(R.string.yc_scanning) + " · " + getString(R.string.yc_scan_hint_mac));
        if (statusHint != null) statusHint.setText(UiTranslator.tr(YuchengRingActivity.this, "若列表中无目标设备：请先关闭厂商 App/断开其连接，或让智能穿戴设备离开充电盒重新广播。"));
        if (!targetProfileId.isEmpty() && statusHint != null) {
            statusHint.setText("只显示 " + targetLabel() + "；若未出现，请让设备离开充电盒、靠近手机并关闭厂商 App。");
        }
        Log.i("YuchengRing", "startScan");
        // 标准 BLE 扫描是主扫描：与 DevicesActivity 已验证的扫描方式一致。
        // 灵动/Veepoo SDK 不再同时抢占 scanner，避免 IZ18 被漏扫。
        startStandardScan();
    }

    private void addDevice(ScanDeviceBean bean) {
        String name = bean.getDeviceName();
        final String mac = bean.getDeviceMac();
        WearableProfile matched = WearableProfiles.matchScan(this, name, mac);
        // 本页只展示内置 SDK 能识别的穿戴设备；几十个通用 BLE 设备会淹没 YC/IZ18/C16。
        if (matched.generic) return;
        if (!targetProfileId.isEmpty() && !targetProfileId.equalsIgnoreCase(matched.id)) return;
        status.setText(R.string.yc_device_found);
        String displayName = (name == null || name.isEmpty())
                ? matched.displayName : name;
        if (matched.generic) displayName = (name == null || name.isEmpty())
                ? getString(R.string.yc_not_named) : name;
        final boolean k6 = "coolwear_k6".equalsIgnoreCase(matched.id);
        final String cardDisplayName = displayName;
        if (k6) {
            WearableDeviceList.ensure(this, mac, "coolwear_k6",
                    displayName == null || displayName.isEmpty() ? "CoolWear K6 手环" : displayName);
            renderSavedDevices();
        }
        if (k6 && k6Fallback != null) k6Fallback.setVisibility(View.GONE);

        // 设备卡：与「设备与数据同步」页的卡片式列表保持一致，不再用原生灰按钮。
        MaterialCardView card = NativeUi.card(this);
        LinearLayout row = NativeUi.row(this);
        row.setPadding(dp(14), dp(12), dp(14), dp(12));
        row.addView(NativeUi.iconCircle(this, R.drawable.ic_watch,
                R.color.care_purple, R.color.care_lavender));
        LinearLayout texts = NativeUi.column(this);
        texts.setPadding(dp(12), 0, 0, 0);
        texts.addView(NativeUi.text(this, displayName, 13,
                NativeUi.color(this, R.color.care_ink), true));
        TextView sub = NativeUi.text(this,
                (mac == null ? "" : mac) + " · " + bean.getDeviceRssi() + " dBm", 10,
                NativeUi.color(this, R.color.care_sub), false);
        LinearLayout.LayoutParams subLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        subLp.topMargin = dp(3);
        texts.addView(sub, subLp);
        row.addView(texts, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        TextView action = NativeUi.text(this, "连接", 11,
                NativeUi.color(this, R.color.care_purple_deep), true);
        action.setBackground(NativeUi.rounded(this,
                NativeUi.color(this, R.color.care_lavender), 12));
        action.setPadding(dp(12), dp(6), dp(12), dp(6));
        row.addView(action);
        card.addView(row);
        card.setContentDescription(displayName + " " + (mac == null ? "" : mac));

        card.setOnClickListener(v -> {
            if (k6) {
                connectK6(mac, cardDisplayName);
            } else {
                connectDeviceByMac(mac);
            }
        });
        if (mac != null && !mac.isEmpty()) {
            deviceNames.put(mac, displayName);
            if (bean.device != null) ycDevices.put(mac, bean.device);
        }
        // 扫描进行中只做追加，不做重排序：边扫边插会让列表行位置不断跳动，
        // 用户/自动化点到的行可能已经换成别的设备（实测点 IZ18 结果连到了别的 MAC）。
        // IZ18 置顶在扫描结束后由 prioritizeRingButtons() 一次性完成。
        Log.i("YuchengRing", "addDevice " + mac + " name=" + name);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(8);
        deviceList.addView(card, lp);
        // 所有内置 SDK 的已识别设备：先收集，扫描一段时间后一次性弹框（多设备时让用户选），
        // 不再“谁先广播谁独占弹框”，避免新到的 YC 被旁边的 C16/IZ18 抢先弹走。
        if (k6) return; // K6 走自己的 SDK 页面，不参与 Veepoo/YC 自动连接弹框
        if (autoScan && !hasBoundWearable() && !RingConnectionState.isConnected()
                && mac != null && !mac.isEmpty()) {
            autoCandidates.put(mac, displayName);
            scheduleAutoChooser();
        }
    }

    /** 统一按 MAC 连接：Veepoo/IZ18/C16 走原协议，其余走玉成 SDK（需要标准扫描对象）。 */
    private void connectDeviceByMac(String mac) {
        YCBTClient.stopScanBle();
        stopStandardScan();
        status.setText(R.string.yc_connecting);
        if (ringMacs.contains(mac)) {
            connectVeepoo(mac);
        } else if (veepooMacs.contains(mac)) {
            status.setText(getString(R.string.ring_guard_unknown_device));
        } else {
            android.bluetooth.BluetoothDevice ycDevice = ycDevices.get(mac);
            if (ycDevice == null) {
                // 未出现在标准扫描列表时，玉成 SDK 仍可按 MAC 重连。
                connectingMac = mac;
                connectingYc = true;
                try {
                    YCBTClient.reconnectDevice(mac, connectResponse);
                    status.setText(UiTranslator.tr(YuchengRingActivity.this, "正在按 MAC 连接玉成设备…"));
                } catch (Throwable e) {
                    connectingYc = false;
                    status.setText("玉成按 MAC 连接失败：" + e.getClass().getSimpleName());
                }
                return;
            }
            connectingMac = mac;
            connectingYc = true;
            boolean started = YCBTClient.connectBleDevice(ycDevice, connectResponse);
            if (!started) {
                connectingYc = false;
                status.setText(UiTranslator.tr(YuchengRingActivity.this, "玉成 SDK 发起连接失败，请重试或重新扫描"));
            }
        }
    }

    /** 本地/会话已有任何绑定设备时，不允许自动弹框绑定新设备。 */
    private boolean hasBoundWearable() {
        if (!targetProfileId.isEmpty() && !boundDeviceMatchesTarget()) return false;
        try {
            RingDeviceStore store = new RingDeviceStore(getApplicationContext());
            if (store.isBound()) return true;
            String mac = store.mac();
            if (mac != null && !mac.isEmpty()) return true;
        } catch (Throwable ignored) {
        }
        return false;
    }

    /** 当前绑定设备是否就是本页指定的型号；空 target=全部，直接放行。 */
    private boolean boundDeviceMatchesTarget() {
        if (targetProfileId.isEmpty()) return true;
        try {
            String profile = new RingDeviceStore(getApplicationContext()).profileId();
            return targetProfileId.equalsIgnoreCase(profile == null ? "" : profile);
        } catch (Throwable ignored) {
            return false;
        }
    }

    private void scheduleAutoChooser() {
        if (autoChooserScheduled || !autoScan || hasBoundWearable()) return;
        autoChooserScheduled = true;
        scanHandler.postDelayed(this::showAutoChooser, 8000);
    }

    /** 扫描 8 秒后一次性弹框；单设备直接确认，多设备列出来让用户选，避免绑错。 */
    private void showAutoChooser() {
        autoChooserScheduled = false;
        if (isFinishing() || connectingYc || RingConnectionState.isConnected()
                || hasBoundWearable() || autoCandidates.isEmpty()) return;
        autoConnectPrompted = true;
        final java.util.ArrayList<String> macs = new java.util.ArrayList<>(autoCandidates.keySet());
        if (macs.size() == 1) {
            final String mac = macs.get(0);
            final String name = autoCandidates.get(mac);
            new androidx.appcompat.app.AlertDialog.Builder(this)
                    .setTitle("发现智能穿戴设备")
                    .setMessage(name + "\n" + mac + "\n\n是否优先自动连接？")
                    .setPositiveButton("连接", (d, w) -> connectDeviceByMac(mac))
                    .setNegativeButton("稍后", null)
                    .show();
            return;
        }
        String[] labels = new String[macs.size()];
        for (int i = 0; i < macs.size(); i++) {
            String m = macs.get(i);
            labels[i] = autoCandidates.get(m) + "\n" + m;
        }
        new androidx.appcompat.app.AlertDialog.Builder(this)
                .setTitle("选择要绑定的智能穿戴设备")
                .setItems(labels, (d, which) -> connectDeviceByMac(macs.get(which)))
                .setNegativeButton("稍后", null)
                .show();
    }

    /**
     * 扫描结束后一次性把 IZ18/LZ18/Veepoo 设备移到列表最前面。
     *
     * <p>标准 BLE 一轮扫描能收几十台设备，IZ18 广播较慢经常出现在列表末尾，用户要滑很多屏；
     * 但排序必须等扫描停止后再做，否则每来一台设备都会引起列表跳动、点击错行。</p>
     */
    private void prioritizeRingButtons() {
        if (deviceList.getChildCount() < 2) return;
        java.util.List<android.view.View> priority = new java.util.ArrayList<>();
        java.util.List<android.view.View> rest = new java.util.ArrayList<>();
        for (int i = 0; i < deviceList.getChildCount(); i++) {
            android.view.View child = deviceList.getChildAt(i);
            CharSequence content = child.getContentDescription();
            String t = content == null ? "" : content.toString().toUpperCase();
            boolean isPriority = t.contains("IZ18") || t.contains("LZ18") || t.contains("VEEPOO");
            (isPriority ? priority : rest).add(child);
        }
        if (priority.isEmpty()) return;
        deviceList.removeAllViews();
        for (android.view.View v : priority) deviceList.addView(v);
        for (android.view.View v : rest) deviceList.addView(v);
        Log.i("YuchengRing", "prioritizeRingButtons moved " + priority.size() + " ring candidate(s) to top");
    }

    /** 威波（HBand/Veepoo）扫描：IZ18 使用该协议，成功连接后走密码校验。 */
    private void startVeepooScan() {
        if (veepoo == null) return;
        veepooScanning = true;
        try {
            veepoo.startScanDevice(8, new SearchResponse() {
                @Override public void onSearchStarted() { }
                @Override public void onDeviceFounded(SearchResult result) {
                    if (result == null || result.getAddress() == null) return;
                    String mac = result.getAddress();
                    veepooMacs.add(mac);
                    ringMacs.add(mac);
                    if (!seen.add(mac)) return;
                    ScanDeviceBean bean = new ScanDeviceBean();
                    bean.setDeviceMac(mac);
                    bean.setDeviceName((result.getName() == null || result.getName().isEmpty()
                            ? getString(R.string.yc_not_named) : result.getName()) + " · Veepoo");
                    bean.setDeviceRssi(result.rssi);
                    bean.device = result.device;
                    runOnUiThread(() -> addDevice(bean));
                }
                @Override public void onSearchStopped() { veepooScanning = false; }
                @Override public void onSearchCanceled() { veepooScanning = false; }
            });
        } catch (Throwable e) {
            status.setText(getString(R.string.yc_scan_failed) + e.getMessage());
        }
    }

    private void confirmUnbindRing() {
        RingDeviceStore store = new RingDeviceStore(getApplicationContext());
        String mac = store.mac();
        if (mac == null || mac.isEmpty()) mac = RingConnectionState.lastMac(this);
        if (mac == null || mac.isEmpty()) {
            NativeUi.toast(this, "当前没有已记录的智能穿戴设备，无需解绑");
            return;
        }
        final String targetMac = mac;
        // 2026-12-12 新功能 2：合并「设备与数据同步」后，解绑在这里同时提供两个动作。
        new androidx.appcompat.app.AlertDialog.Builder(this)
                .setTitle("解绑智能穿戴设备")
                .setMessage("解绑后本机将清除该设备的绑定信息，其他账户才能绑定使用。\n\n"
                        + "「解绑并清除历史数据」会同时清空设备里保存的健康历史（恢复出厂），"
                        + "设备会自动关机；清除的是设备里的数据，不是 App 记录。")
                .setNeutralButton("解绑并清除", (d, w) -> confirmClearDeviceData(targetMac))
                .setNegativeButton("取消", null)
                .setPositiveButton("仅解绑", (d, w) -> doUnbindRing(targetMac, false, "", "not_attempted"))
                .show();
    }

    /** 「解绑并清除」二次确认：不可恢复，必须写清后果。 */
    private void confirmClearDeviceData(final String mac) {
        new androidx.appcompat.app.AlertDialog.Builder(this)
                .setTitle("确认清除设备数据？")
                .setMessage("将清空设备（" + mac + "）里保存的健康历史并恢复出厂，设备会自动关机并断开。\n\n"
                        + "此操作不可撤销；App 里的历史记录会保留。")
                .setNegativeButton("取消", null)
                .setPositiveButton("确认清除", (d, w) -> startClearDeviceData(mac))
                .show();
    }

    /** 第 1 步：向服务端申请清除令牌并拿到能力判定，再按平台下发 SDK 指令。 */
    private void startClearDeviceData(final String mac) {
        JSONObject body = new JSONObject();
        String deviceId = "";
        try {
            deviceId = new RingDeviceStore(getApplicationContext()).deviceId();
        } catch (Throwable ignored) {
        }
        if (deviceId == null || deviceId.isEmpty()) {
            NativeUi.toast(this, "这台设备还没有完成云端绑定，无法记录清除动作；请先在设备页完成绑定");
            return;
        }
        try {
            body.put("device_id", deviceId);
            body.put("clear_device_data", true);
            body.put("ios", false);
        } catch (Exception ignored) {
        }
        new ApiClient(this).post("/api/v1/devices/unbind/prepare", body, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                if (!data.optBoolean("ok", false)) {
                    NativeUi.toast(YuchengRingActivity.this,
                            data.optString("message", "无法发起清除，请稍后再试"));
                    return;
                }
                boolean supported = data.optBoolean("clear_supported", false);
                final String token = data.optString("clear_token", "");
                JSONObject device = data.optJSONObject("device");
                String platform = device == null ? "unknown" : device.optString("platform", "unknown");
                if (!supported || token.isEmpty()) {
                    NativeUi.toast(YuchengRingActivity.this,
                            "这个型号无法从 App 清除设备数据，已为你解绑；可在设备菜单里恢复出厂");
                    doUnbindRing(mac, true, "", "unsupported");
                    return;
                }
                // 2026-12-13（REC-016）：清除指令依赖 BLE，设备断连时回执不会来。
                // RingFactoryReset 内部已有 8 秒超时兜底（回 no_response），
                // 这里同时给出界面反馈，避免用户以为点了没反应而反复点。
                if (status != null) status.setText("正在向设备下发清除指令，请保持设备靠近…");
                NativeUi.toast(YuchengRingActivity.this, "正在清除设备数据，请稍候（最长 8 秒）");
                RingFactoryReset.run(YuchengRingActivity.this, platform,
                        (result, detail) -> doUnbindRing(mac, true, token, result));
            }

            @Override public void onError(String message) {
                NativeUi.toast(YuchengRingActivity.this, "无法发起清除：" + NativeUi.prettyError(message));
            }
        });
    }

    /** 第 2 步：确认解绑（带清除回执），成功后断连并清本地绑定。 */
    private void doUnbindRing(final String mac, final boolean clearRequested,
                              final String clearToken, final String clearResult) {
        String deviceId = "";
        try {
            deviceId = new RingDeviceStore(getApplicationContext()).deviceId();
        } catch (Throwable ignored) {
        }
        final boolean viaPrepare = clearRequested && deviceId != null && !deviceId.isEmpty();
        JSONObject body = new JSONObject();
        try {
            if (viaPrepare) {
                // 走两段式确认：服务端校验一次性令牌并落审计
                body.put("device_id", deviceId);
                body.put("clear_token", clearToken == null ? "" : clearToken);
                body.put("clear_result", clearResult == null ? "not_attempted" : clearResult);
                body.put("clear_detail", "");
            } else {
                // 仅解绑：保持原来的 MAC 解绑接口
                body.put("external_id", mac);
                body.put("member_id", new SessionStore(this).memberId());
            }
        } catch (Exception ignored) {
        }
        String path = viaPrepare ? "/api/v1/devices/unbind/confirm" : "/api/v1/devices/unbind-external";
        new ApiClient(this).post(path, body, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                try {
                    if (veepoo != null) {
                        veepoo.disconnectWatch(new IBleWriteResponse() {
                            @Override public void onResponse(int code) { }
                        });
                    }
                } catch (Throwable ignored) {
                }
                try {
                    YCBTClient.disconnectBle();
                } catch (Throwable ignored) {
                }
                RingConnectionState.clear(YuchengRingActivity.this);
                new RingDeviceStore(YuchengRingActivity.this).clearBinding();
                // 2026-12-13（REC-016，真机教训）：本地密码清理必须**按清除结果分情况**。
                //
                // 上一版"解绑就清密码"是错的：设备实际没恢复出厂时（no_response / write_failed），
                // 固件里仍是旧密码，此时清掉本地缓存 → App 用出厂值 0000 去连 → 全程 CHECK_FAIL，
                // 用户看到"设备连不上、改密码也失败"（真机实测就是这个现象）。
                //
                // 规则：只有设备**确认已恢复出厂**（cleared）才清；其余保留旧密码。
                try {
                    if ("cleared".equals(clearResult)) {
                        DevicePwdStore.clear(YuchengRingActivity.this, mac);
                    } else {
                        android.util.Log.i("YuchengRing",
                                "保留设备密码缓存（clearResult=" + clearResult
                                        + "，设备未确认恢复出厂）");
                    }
                } catch (Throwable ignored) {
                }
                // 2026-12-13（REC-014）：按 MAC **精确移除**这台设备。
                // 之前用 clear() 会连其他已绑定设备一起清掉，属于过度删除；
                // 而只清 RingDeviceStore 又会让这台已解绑设备继续留在「我的设备」里。
                try {
                    WearableDeviceList.remove(YuchengRingActivity.this, mac);
                } catch (Throwable ignored) {
                }
                try {
                    DeviceIdentity.clear(YuchengRingActivity.this, mac);
                } catch (Throwable ignored) {
                }
                renderSavedDevices();
                if (status != null) status.setText(R.string.yc_disconnected);
                String msg = "cleared".equals(clearResult)
                        ? "已解绑，设备数据已清除，设备已关机"
                        : "no_response".equals(clearResult)
                        ? "已解绑；清除指令已下发（系统无法确认结果）"
                        : "write_failed".equals(clearResult)
                        ? "已解绑；设备数据未能清除，请重试或在设备菜单恢复出厂"
                        : "智能穿戴设备已解绑，其他账户现在可以绑定使用";
                NativeUi.toast(YuchengRingActivity.this, msg);
            }

            @Override public void onError(String message) {
                NativeUi.toast(YuchengRingActivity.this,
                        "解绑失败：" + NativeUi.prettyError(message));
            }
        });
    }

    private void connectVeepoo(final String mac) {
        if (status != null) status.setText(getString(R.string.ring_guard_checking));
        RingOwnershipGuard.check(this, mac, new RingOwnershipGuard.Callback() {
            @Override public void onAllowed() {
                runOnUiThread(() -> doConnectVeepoo(mac));
            }

            @Override public void onBlocked(String message) {
                runOnUiThread(() -> {
                    if (status != null) status.setText(getString(R.string.ring_guard_blocked_title));
                    new androidx.appcompat.app.AlertDialog.Builder(YuchengRingActivity.this)
                            .setTitle(getString(R.string.ring_guard_blocked_title))
                            .setMessage(message == null || message.isEmpty()
                                    ? getString(R.string.ring_guard_blocked_other)
                                    : message)
                            .setPositiveButton("知道了", null)
                            .show();
                });
            }
        });
    }

    private void doConnectVeepoo(String mac) {
        if (veepoo == null) {
            status.setText(UiTranslator.tr(YuchengRingActivity.this, "Veepoo SDK 未初始化"));
            Log.e("YuchengRing", "connectVeepoo but sdk is null");
            return;
        }
        Log.i("YuchengRing", "Veepoo connect " + mac);
        connectingMac = mac;
        status.setText(R.string.yc_connecting);
        // 连接期间必须彻底停掉扫描：残留的 ScanCallback 会继续往列表/状态栏写数据，
        // 把「已连接/正在校验密码」覆盖成「发现设备」。
        scanHandler.removeCallbacksAndMessages(null);
        stopStandardScan();
        try {
            veepoo.stopScanDevice();
        } catch (Throwable e) {
            Log.e("YuchengRing", "Veepoo stopScan failed", e);
        }
        // 2026-12-13（REC-019）：连接超时兜底。
        // 设备休眠/关机时 SDK 不返回任何 connectState，界面会永远停在「正在连接…」。
        final Runnable connectTimeout = () -> {
            if (mac.equals(connectingMac) && !isConnectedTo(mac)) {
                Log.w("YuchengRing", "connect timeout, no callback mac=" + mac);
                RingConnectionState.setDisconnected(YuchengRingActivity.this);
                runOnUiThread(() -> {
                    status.setText("设备无响应：请把设备放上充电器 10–15 秒唤醒后重试");
                    Toast.makeText(YuchengRingActivity.this,
                            "连接超时，设备可能已休眠", Toast.LENGTH_LONG).show();
                });
            }
        };
        scanHandler.postDelayed(connectTimeout, 20_000);
        try {
        veepoo.connectDevice(mac, "IZ18", new IConnectResponse() {
            @Override public void connectState(int code, BleGattProfile profile, boolean isOadModel) {
                Log.i("YuchengRing", "Veepoo connectState code=" + code + " oad=" + isOadModel);
                if (code == Code.REQUEST_SUCCESS) {
                    scanHandler.removeCallbacks(connectTimeout);
                    runOnUiThread(() -> status.setText(UiTranslator.tr(YuchengRingActivity.this, "已连接，正在校验密码…")));
                } else {
                    RingConnectionState.setDisconnected(YuchengRingActivity.this);
                    boolean rescan = autoScanPending;
                    autoScanPending = false;
                    runOnUiThread(() -> {
                        status.setText("连接失败（Veepoo " + code + "）" + (rescan ? "，正在重新扫描…" : ""));
                        if (rescan) startScan();
                    });
                }
            }
        }, new INotifyResponse() {
            @Override public void notifyState(int state) {
                Log.i("YuchengRing", "Veepoo notifyState=" + state);
                if (state == Code.REQUEST_SUCCESS) {
                    confirmVeepooPassword();
                } else {
                    RingConnectionState.setDisconnected(YuchengRingActivity.this);
                    runOnUiThread(() -> status.setText(UiTranslator.tr(YuchengRingActivity.this, "通知开启失败，无法校验密码")));
                }
            }
        });
        } catch (Throwable e) {
            Log.e("YuchengRing", "Veepoo connect failed", e);
            status.setText("连接异常：" + e.getClass().getSimpleName() + " " + e.getMessage());
        }
    }

    /** 密码校验尝试序列（2026-12-13，REC-023）：先 0000，再本地缓存。 */
    private void confirmVeepooPassword() {
        confirmVeepooPasswordWith(FACTORY_PWD_STR);
    }

    private static final String FACTORY_PWD_STR = "0000";

    /**
     * 用指定密码校验。失败时按序列回退：0000 → 本地缓存 → 邀请用户输入。
     */
    private void confirmVeepooPasswordWith(final String pwdToTry) {
        // 2026-12-13（REC-029）：先确认这台设备**确实是 Veepoo**，再走密码流程。
        // 玉成 YC / CoolWear K6 没有 Veepoo 密码接口，对它们调 confirmDevicePwd
        // 只会得到莫名其妙的失败，并把两家的状态搅在一起（用户反馈"扯上关系"）。
        boolean needsPwd = true;
        try {
            String knownPlatform = DeviceIdentity.platform(this, connectingMac);
            if (!knownPlatform.isEmpty()) {
                needsPwd = DeviceIdentity.requiresPassword(this, connectingMac);
            }
        } catch (Throwable ignored) {
        }
        if (!needsPwd) {
            Log.i("YuchengRing", "skip veepoo pwd flow, platform="
                    + DeviceIdentity.platform(this, connectingMac));
            // 非 Veepoo 设备：不校验 Veepoo 密码，直接视为已连接
            onVeepooPwdVerifiedWithoutPwd();
            return;
        }
        if (veepoo == null) return;
        final IPwdDataListener pwdListener = new IPwdDataListener() {
            @Override public void onPwdDataChange(PwdData pwdData) {
                Log.i("YuchengRing", "Veepoo pwd verified (onPwdDataChange): " + pwdData);
                // 2026-12-13（REC-018，用户指定流程）：必须按密码校验结果分支，
                // 不能"收到回调就当连上"。旧实现忽略 getmStatus()，导致设备密码不是 0000 时
                // 仍进入「已连接 + 弹设置新密码」，后续改密必然 SETTING_FAIL。
                com.veepoo.protocol.model.enums.EPwdStatus pwdStatus =
                        pwdData == null ? null : pwdData.getmStatus();
                boolean pwdOk = pwdStatus == com.veepoo.protocol.model.enums.EPwdStatus.CHECK_AND_TIME_SUCCESS
                        || pwdStatus == com.veepoo.protocol.model.enums.EPwdStatus.CHECK_SUCCESS;
                if (!pwdOk) {
                    RingConnectionState.setDisconnected(YuchengRingActivity.this);
                    if (pwdStatus == com.veepoo.protocol.model.enums.EPwdStatus.CHECK_FAIL) {
                        // REC-023 回退序列：0000 失败 → 试本地缓存；再失败 → 邀请用户输入
                        final String cached = DevicePwdStore.get(YuchengRingActivity.this, connectingMac);
                        if (FACTORY_PWD_STR.equals(pwdToTry) && !FACTORY_PWD_STR.equals(cached)) {
                            Log.i("YuchengRing", "0000 rejected, retry with cached pwd");
                            runOnUiThread(() -> {
                                status.setText(UiTranslator.tr(YuchengRingActivity.this,
                                        "正在用已记录的密码重试…"));
                                confirmVeepooPasswordWith(cached);
                            });
                        } else {
                            Log.i("YuchengRing", "pwd check failed, ask user");
                            runOnUiThread(() -> {
                                status.setText(UiTranslator.tr(YuchengRingActivity.this,
                                        "设备密码不正确，请输入绑定密码"));
                                showEnterPasswordDialog(connectingMac);
                            });
                        }
                    } else {
                        runOnUiThread(() -> status.setText(
                                UiTranslator.tr(YuchengRingActivity.this, "密码校验失败，请重试")));
                    }
                    return;
                }
                Log.i("YuchengRing", "pwd status ok=" + pwdStatus);
                // 2026-11-30：连接名不能用写死的 IZ18（C16 等同协议设备会被错误标记为 IZ18）。
                String connectedName = deviceNames.get(connectingMac);
                if (connectedName == null || connectedName.trim().isEmpty()) {
                    connectedName = new RingDeviceStore(getApplicationContext()).displayName();
                }
                if (connectedName == null || connectedName.trim().isEmpty()) {
                    connectedName = "Veepoo";
                }
                RingConnectionState.setConnected(YuchengRingActivity.this, connectingMac, connectedName);
                // 2026-12-13（REC-020）：把「当前设备」切到刚连上的这台。
                // 否则 RingDeviceStore 的 profileId 会残留上一台（如 coolwear_k6），
                // 导致读数按错误驱动执行 → 「读数失败：K6 未连接」（真机实测）。
                try {
                    // 注意：这里不动 deviceId/ingestToken（属于绑定流程），只纠正"当前设备画像"，
                    // 让后续读数用对驱动，避免残留 coolwear_k6 导致「K6 未连接」。
                    RingDeviceStore current = new RingDeviceStore(YuchengRingActivity.this);
                    current.saveProfileId(veepooProfileId(connectingMac));
                    // 2026-12-13（REC-029）：身份按 MAC 分槽记录，避免跨厂商混淆。
                    DeviceIdentity.save(YuchengRingActivity.this, connectingMac, "veepoo",
                            veepooProfileId(connectingMac), connectedName);
                    if (connectedName != null && !connectedName.trim().isEmpty()) {
                        current.saveDisplayName(connectedName);
                    }
                    WearableDeviceList.activate(YuchengRingActivity.this, connectingMac);
                } catch (Throwable ignored) {
                }
        RingDeviceStore deviceStore = new RingDeviceStore(getApplicationContext());
        String scannedName = deviceNames.get(connectingMac);
        // 已有后端/恢复的显示名（如「C16 智能手环」/「IZ18 智能戒指」）优先保留，不被扫描名覆盖。
        String existingDisplay = deviceStore.displayName();
        if (existingDisplay == null || existingDisplay.isEmpty()) {
            deviceStore.saveDisplayName(scannedName == null || scannedName.trim().isEmpty()
                    ? "Veepoo" : scannedName);
        }
                autoScanPending = false;
                // 2026-12-13（REC-027，用户强调两次）：**只要成功连上就必须走设置新密码**。
                // 之前只在"用 0000 校验通过"时置 true，导致用绑定密码连上时
                // promptDevicePasswordOnce() 被 isConfigured() 短路 → 不弹框（用户实测）。
                bindJustCompleted = true;
                final String verifiedMac = connectingMac;
                final boolean usedFactoryPwd = FACTORY_PWD_STR.equals(pwdToTry);
                runOnUiThread(() -> {
                    status.setText(getString(R.string.yc_connected) + "（Veepoo）");
                    Toast.makeText(YuchengRingActivity.this,
                            usedFactoryPwd ? "出厂密码已确认，设备已连接" : "密码验证通过，设备已连接",
                            Toast.LENGTH_SHORT).show();
                    // 无论用哪种密码连上，都要设置专属密码：
                    // 出厂 0000 是公开值，其他 App 也能连；用户自有密码则按要求换成新密码。
                    promptDevicePasswordOnce(verifiedMac, null);
                });
                // 厂商要求：密码校验/初始化完成后才读数据，且串行读取。
                // 设备日期错一天会把今天午睡记成昨天，手动连接也先校时。
                RingAutoSync.syncDeviceTime(veepoo);
                scanHandler.postDelayed(YuchengRingActivity.this::readAndSync, 500);
            }
            @Override public void onConnectionConfirmTimeout() {
                Log.e("YuchengRing", "Veepoo pwd confirm timeout");
                RingConnectionState.setDisconnected(YuchengRingActivity.this);
                runOnUiThread(() -> status.setText(UiTranslator.tr(YuchengRingActivity.this, "密码校验超时，请重试")));
            }
        };
        final IDeviceFuctionDataListener functionListener = new IDeviceFuctionDataListener() {
            @Override public void onFunctionSupportDataChange(FunctionDeviceSupportData data) {
                Log.i("YuchengRing", "Veepoo onFunctionSupportDataChange received");
                RingCapabilities.update(data);
            WearableProfiles.applyAuthoritative(YuchengRingActivity.this);
        new RingDeviceStore(YuchengRingActivity.this).saveCapabilities(RingCapabilities.capabilitiesJson());
        runOnUiThread(YuchengRingActivity.this::refreshCareButtons);
            }
            @Override public void onDeviceFunctionPackage1Report(DeviceFunctionPackage1 data) { }
            @Override public void onDeviceFunctionPackage2Report(DeviceFunctionPackage2 data) { }
            @Override public void onDeviceFunctionPackage3Report(DeviceFunctionPackage3 data) { }
            @Override public void onDeviceFunctionPackage4Report(DeviceFunctionPackage4 data) { }
            @Override public void onDeviceFunctionPackage5Report(DeviceFunctionPackage5 data) { }
        };
        final ISocialMsgDataListener socialListener = new ISocialMsgDataListener() {
            @Override public void onSocialMsgSupportDataChange(FunctionSocailMsgData data) { }
            @Override public void onSocialMsgSupportDataChange2(FunctionSocailMsgData data) { }
        };
        final IBleWriteResponse writeResponse = new IBleWriteResponse() {
            @Override public void onResponse(int code) {
                Log.i("YuchengRing", "Veepoo confirmDevicePwd write response=" + code);
            }
        };
        try {
            Log.i("YuchengRing", "Veepoo confirmDevicePwd try pwd=" + pwdToTry
                    + " (factory=" + FACTORY_PWD_STR.equals(pwdToTry) + ")");
        veepoo.confirmDevicePwd(writeResponse, pwdListener, functionListener, socialListener,
                pwdToTry, true);
            status.setText(UiTranslator.tr(YuchengRingActivity.this, "正在校验设备密码…"));
        } catch (Throwable e) {
            Log.e("YuchengRing", "Veepoo confirmDevicePwd failed", e);
            status.setText("密码校验失败：" + e.getMessage());
        }
    }



    /**
     * 推断这台 Veepoo 设备的 profile（REC-020）。
     * C16 手环 → veepoo_c16；其余（IZ18 戒指等）→ veepoo_iz18。
     */
    private String veepooProfileId(String mac) {
        try {
            String name = deviceNames.get(mac);
            if (name != null) {
                String lower = name.toLowerCase();
                // 手环类（C16 / Smart band / V80 等）统一走 c16 画像
                if (lower.contains("c16") || lower.contains("band")
                        || lower.contains("手环") || lower.startsWith("v80")) {
                    return "veepoo_c16";
                }
                // 戒指类
                if (lower.contains("iz18") || lower.contains("ring")
                        || lower.contains("戒指")) {
                    return "veepoo_iz18";
                }
            }
        } catch (Throwable ignored) {
        }
        return "veepoo_iz18";
    }

    /** 是否已与该 MAC 建立连接（超时兜底判断用）。 */
    private boolean isConnectedTo(String mac) {
        try {
            String last = RingConnectionState.lastMac(this);
            return last != null && last.equalsIgnoreCase(mac)
                    && RingConnectionState.isConnected();
        } catch (Throwable e) {
            return false;
        }
    }

    /** 密码校验完成后读取真实数据并上报后端（绑定/上报见 RingSyncManager）。 */


    /**
     * 邀请用户输入设备**绑定密码**（REC-018）。
     *
     * <p>触发条件：设备返回 {@code CHECK_FAIL}，说明固件里的密码与本地记录不一致
     * （设备曾用别的手机改过密码，或已恢复出厂变成 0000）。
     * 用户输入正确密码后保存到本地，并用它重新走一次校验；
     * 校验通过即进入「已连接 → 若尚未设置自定义密码则弹设置页」。</p>
     */
    private void showEnterPasswordDialog(final String mac) {
        if (isFinishing()) return;
        final android.widget.EditText input = new android.widget.EditText(this);
        input.setInputType(android.text.InputType.TYPE_CLASS_NUMBER);
        input.setHint("4 位数字密码（出厂为 0000）");
        input.setFilters(new android.text.InputFilter[]{new android.text.InputFilter.LengthFilter(4)});
        new androidx.appcompat.app.AlertDialog.Builder(this)
                .setTitle("输入设备绑定密码")
                .setMessage("这台设备已有密码，请输入当初设置的 4 位数字密码。\n"
                        + "如果忘记了，可在设备菜单里恢复出厂后再连接（密码会变回 0000）。")
                .setView(input)
                .setNegativeButton("取消", (d, w) -> status.setText(
                        UiTranslator.tr(YuchengRingActivity.this, "已取消连接")))
                .setPositiveButton("确定", (d, w) -> {
                    String typed = input.getText() == null ? "" : input.getText().toString().trim();
                    if (!typed.matches("\\d{4}")) {
                        NativeUi.toast(this, "请输入 4 位数字密码");
                        return;
                    }
                    // 2026-12-13（REC-031）：**不要重连**。
                    // 密码校验走的是已建立的 GATT 连接，重连反而会因为设备
                    // 尚未释放上一连接而超时（真机实测 connect timeout）。
                    // 只有连接确实已断时才重连，否则直接在本连接上重试校验。
                    DevicePwdStore.save(this, mac, typed);
                    NativeUi.toast(this, "正在用该密码重新校验…");
                    boolean stillConnected = false;
                    try {
                        String last = RingConnectionState.lastMac(this);
                        stillConnected = last != null && last.equalsIgnoreCase(mac);
                    } catch (Throwable ignored) {
                    }
                    if (stillConnected) {
                        Log.i("YuchengRing", "retry pwd on existing connection");
                        confirmVeepooPasswordWith(typed);
                    } else {
                        Log.i("YuchengRing", "connection lost, reconnect then verify");
                        doConnectVeepoo(mac);
                    }
                })
                .show();
    }


    /**
     * 无密码机型（玉成 YC / CoolWear K6）连上后的统一收尾（REC-029）。
     *
     * <p>不调用 Veepoo 的 confirmDevicePwd，避免拿别家设备的密码语义去套。
     * 仍然走"已连接 → 读数据 → 按能力引导设密"的统一流程。</p>
     */
    private void onVeepooPwdVerifiedWithoutPwd() {
        final String mac = connectingMac;
        RingConnectionState.setConnected(this, mac, RingConnectionState.deviceName());
        bindJustCompleted = true;
        runOnUiThread(() -> {
            status.setText(getString(R.string.yc_connected));
            Toast.makeText(this, "设备已连接", Toast.LENGTH_SHORT).show();
            promptDevicePasswordOnce(mac, null);
        });
        if (veepoo != null) {
            scanHandler.postDelayed(this::readAndSync, 500);
        }
    }

    /** 首次绑定后强制设置设备新密码（2026-12-11 P0 安全）。 */
    private void promptDevicePasswordOnce() {
        promptDevicePasswordOnce(connectingMac, null);
    }

    /**
     * 弹出「设置穿戴设备新密码」（REC-021：任何穿戴设备统一走这个流程）。
     *
     * @param rawMac      目标设备 MAC
     * @param explicitName 设备名（K6 等非 Veepoo 设备由调用方给出）
     */
    private void promptDevicePasswordOnce(String rawMac, String explicitName) {
        final String targetMac = rawMac == null ? "" : rawMac.trim().toUpperCase();
        if (targetMac.isEmpty()) return;
        // 2026-12-13（REC-022）：**用户主动点连接完成绑定**时，必须走完"设置新密码"，
        // 不能被本地缓存里的旧密码短路（用户实测：直接绑定成功、没让设密码）。
        // 只有 App 启动补设巡检（bindJustCompleted=false）才允许跳过已配置设备。
        if (!bindJustCompleted && DevicePwdStore.isConfigured(this, targetMac)) return;
        if (devicePwdPrompted) return;
        // 2026-12-13（REC-030）：同一时刻只允许一个设置密码页。
        // 已被占用则排队，等当前页关闭后串行处理，避免两个 Activity 互相顶掉
        // （真机现象：IZ18 与 K6 同时引导 → 页面自己关闭 → 表现为"写入失败/弹两次"）。
        if (pwdGuideInFlight) {
            pendingPwdGuideMac = targetMac;
            pendingPwdGuideName = explicitName == null ? "" : explicitName;
            android.util.Log.i("YuchengRing",
                    "pwd guide busy, queue mac=" + targetMac);
            return;
        }
        pwdGuideInFlight = true;
        devicePwdPrompted = true;
        String storeDeviceId = "";
        try {
            storeDeviceId = new RingDeviceStore(getApplicationContext()).deviceId();
        } catch (Throwable ignored) {
        }
        final String deviceId = storeDeviceId == null ? "" : storeDeviceId;
        String name = explicitName;
        if (name == null || name.trim().isEmpty()) {
            name = deviceNames.get(targetMac);
        }
        if (name == null || name.trim().isEmpty()) name = "穿戴设备";
        final String deviceName = name;
        status.postDelayed(() -> {
            try {
                // 2026-12-13（REC-026）：**不要在弹窗前复位标记**。
                // 之前在这里写 devicePwdPrompted=false，导致从设置页返回后又会再弹一次
                // （用户实测：设好一次后又跳出输入新密码，两次才成功）。
                // 标记改由 onResume 里根据"是否已配置"决定是否复位。
                launchingPwdSetup = true;
                startActivity(DevicePwdSetupActivity.intent(
                        YuchengRingActivity.this, targetMac, deviceId, deviceName, true));
            } catch (Throwable ignored) {
            }
        }, 600);
    }

    /** 能力回调后再校正入口显示：未上报支持的能力不展示。 */
    private void refreshCareButtons() {
        if (womenButton != null && RingCapabilities.known && !RingCapabilities.hasFunction("women")) {
            womenButton.setVisibility(View.GONE);
        }
        android.util.Log.i("RingCaps", "refreshCareButtons known=" + RingCapabilities.known
                + " fn=" + RingCapabilities.hasFunction("ecg")
                + " native=" + RingCapabilities.ecgNativeAvailable(this));
        // 2026-12-12：ECG 入口只看 profile 能力位，不看 native 是否加载（隐藏能力违反 P0）。
        if (ecgButton != null && !isYuchengProfile() && !WearableProfiles.supports(this, "ecg")) {
            ecgButton.setVisibility(View.GONE);
        }
    }

    /**
     * 新版 YC SDK 连接成功：保存设备身份/协议，走玉成读数链路。
     * 说明：旧版 Veepoo 设备不会进入这里；它们仍走 connectVeepoo + RingReader。
     */
    /** 重开 App 后按 MAC 重连上次玉成戒指（新 SDK reconnectDevice；不经过 Veepoo）。 */
    private void connectYuchengLast(String mac) {
        connectingMac = mac;
        connectingYc = true;
        if (status != null) status.setText(UiTranslator.tr(YuchengRingActivity.this, "正在重新连接玉成戒指…"));
        try {
            YCBTClient.reconnectDevice(mac, connectResponse);
        } catch (Throwable e) {
            connectingYc = false;
            status.setText("玉成戒指重连失败：" + e.getClass().getSimpleName());
        }
    }

    private void onYuchengConnected() {
        String mac = connectingMac;
        if (mac == null || mac.isEmpty()) {
            try {
                mac = YCBTClient.getBindDeviceMac();
            } catch (Throwable ignored) {
            }
        }
        if (mac == null || mac.isEmpty()) mac = RingConnectionState.lastMac(this);
        if (mac == null || mac.isEmpty()) {
            status.setText(UiTranslator.tr(YuchengRingActivity.this, "已连接，但未取得设备 MAC，请重新扫描连接"));
            return;
        }
        connectingMac = mac;
        String name = deviceNames.get(mac);
        if (name == null || name.trim().isEmpty()) {
            try {
                name = YCBTClient.getBindDeviceName();
            } catch (Throwable ignored) {
            }
        }
        if (name == null || name.trim().isEmpty()) name = "玉成智能戒指";
        name = name.replace(" · Veepoo", "").trim();
        try {
            Log.i("YuchengCaps", "sleep=" + YCBTClient.isSupportFunction(Constants.FunctionConstant.ISHASSLEEP)
                    + " step=" + YCBTClient.isSupportFunction(Constants.FunctionConstant.ISHASSTEPCOUNT)
                    + " heart=" + YCBTClient.isSupportFunction(Constants.FunctionConstant.ISHASHEARTRATE)
                    + " bp=" + YCBTClient.isSupportFunction(Constants.FunctionConstant.ISHASBLOOD)
                    + " spo2=" + YCBTClient.isSupportFunction(Constants.FunctionConstant.ISHASBLOODOXYGEN)
                    + " hrv=" + YCBTClient.isSupportFunction(Constants.FunctionConstant.ISHASHRV)
                    + " hrvMeasure=" + YCBTClient.isSupportFunction(Constants.FunctionConstant.IS_HAS_HRV_MEASUREMENT)
                    + " mfHrv=" + YCBTClient.isSupportFunction(Constants.FunctionConstant.IS_HAS_MF_HRV)
                    + " pressure=" + YCBTClient.isSupportFunction(Constants.FunctionConstant.IS_HAS_PRESSURE)
                    + " pressureMeasure=" + YCBTClient.isSupportFunction(Constants.FunctionConstant.IS_HAS_PRESSURE_MEASUREMENT)
                    + " emotionPressure=" + YCBTClient.isSupportFunction(Constants.FunctionConstant.IS_HAS_HENGAI_EMOTION_PRESSURE)
                    + " mfHeart=" + YCBTClient.isSupportFunction(Constants.FunctionConstant.IS_HAS_MF_HEART_RATE)
                    + " mfSpo2=" + YCBTClient.isSupportFunction(Constants.FunctionConstant.IS_HAS_MF_BLOOD_OXYGEN)
                    + " mfTemp=" + YCBTClient.isSupportFunction(Constants.FunctionConstant.IS_HAS_MF_TEMPERATURE)
                    + " mfBp=" + YCBTClient.isSupportFunction(Constants.FunctionConstant.IS_HAS_MF_BLOOD_PRESSURE)
                    + " temp=" + YCBTClient.isSupportFunction(Constants.FunctionConstant.ISHASTEMP)
                    + " ecg=" + YCBTClient.isSupportFunction(Constants.FunctionConstant.ISHASECGREALUPLOAD)
                    + " ecgDiag=" + YCBTClient.isSupportFunction(Constants.FunctionConstant.ISHASECGDIAGNOSIS));
            try {
                YCBTClient.getMeasurementFunction((code, id, map) ->
                        Log.i("YuchengCaps", "measurementFunction code=" + code + " map=" + map));
            } catch (Throwable e) {
                Log.w("YuchengCaps", "measurementFunction failed: " + e.getMessage());
            }
        } catch (Throwable e) {
            Log.w("YuchengCaps", "caps read failed: " + e.getMessage());
        }
        RingDeviceStore store = new RingDeviceStore(getApplicationContext());
        try {
            org.json.JSONObject caps = new org.json.JSONObject();
            caps.put("hrv", YCBTClient.isSupportFunction(Constants.FunctionConstant.ISHASHRV));
            caps.put("hrvMeasurement", YCBTClient.isSupportFunction(Constants.FunctionConstant.IS_HAS_HRV_MEASUREMENT));
            caps.put("mfHrv", YCBTClient.isSupportFunction(Constants.FunctionConstant.IS_HAS_MF_HRV));
            caps.put("stress", YCBTClient.isSupportFunction(Constants.FunctionConstant.IS_HAS_PRESSURE));
            caps.put("pressureMeasurement", YCBTClient.isSupportFunction(Constants.FunctionConstant.IS_HAS_PRESSURE_MEASUREMENT));
            caps.put("emotionPressure", YCBTClient.isSupportFunction(Constants.FunctionConstant.IS_HAS_HENGAI_EMOTION_PRESSURE));
            store.saveCapabilities(caps.toString());
        } catch (Throwable ignored) {
        }
        String boundMac = store.mac();
        if (store.isBound() && boundMac != null && !boundMac.isEmpty()
                && !boundMac.equalsIgnoreCase(mac)) {
            status.setText(UiTranslator.tr(YuchengRingActivity.this, "已连接新设备，但当前账号已绑定其他设备"));
            if (syncStatus != null) syncStatus.setText(UiTranslator.tr(YuchengRingActivity.this, "请先解绑当前设备，再绑定新设备（避免步数/睡眠混算）"));
            if (!isFinishing() && !boundConflictShown) {
                boundConflictShown = true;
                final String oldMac = boundMac;
                new androidx.appcompat.app.AlertDialog.Builder(this)
                        .setTitle("已绑定其他智能设备")
                        .setMessage("当前已绑定 " + (boundMac.isEmpty() ? "另一台设备" : boundMac)
                                + "。请先解绑旧设备，再绑定 " + mac + "，否则步数/睡眠会混算。")
                        .setPositiveButton("解绑旧设备", (d, w) -> doUnbindRing(oldMac, false, "", "not_attempted"))
                        .setNegativeButton("取消", null)
                        .show();
            }
            connectingYc = false;
            ycStateHandled = true;
            return;
        }
        store.saveDisplayName(name);
        store.saveProfileId("yucheng_ring");
        RingConnectionState.setConnected(this, mac, name);
        RingConnectionState.setRemembered(this, mac, name);
        status.setText("已连接：" + name + "（玉成 SDK）");
        if (statusHint != null) statusHint.setText(UiTranslator.tr(YuchengRingActivity.this, "设备已连接，正在读取健康数据…"));
        if (syncStatus != null) syncStatus.setText(UiTranslator.tr(YuchengRingActivity.this, "正在读取玉成戒指数据…"));
        Log.i("YuchengRing", "YC connected mac=" + mac + " name=" + name);
        // 已经连上：立即取消自动扫描/等待任务，避免 startScan 把状态覆盖成“发现设备”。
        autoScan = false;
        scanHandler.removeCallbacksAndMessages(null);
        scanHandler.postDelayed(this::readAndSync, 500);
    }

    private boolean isYuchengProfile() {
        try {
            WearableProfile profile = WearableProfiles.current(this);
            return profile != null && "yucheng".equalsIgnoreCase(profile.protocol);
        } catch (Throwable ignored) {
            return false;
        }
    }

    /** 玉成戒指读数与上报（新版 SDK）。 */
    private void readAndSyncYucheng(final String mac) {
        if (syncStatus != null) syncStatus.setText(UiTranslator.tr(YuchengRingActivity.this, "正在读取玉成戒指数据…"));
        final WearableDriver driver = WearableRegistry.byProfile("yucheng_ring");
        if (driver == null) {
            if (syncStatus != null) syncStatus.setText(UiTranslator.tr(YuchengRingActivity.this, "YC 驱动未注册"));
            return;
        }
        driver.read(this, WearableDriver.ReadMode.MANUAL, new WearableDriver.Callback() {
            @Override public void onBattery(int percent) {
                // 手动读数走同一条可信度链路：percentMode 由驱动层 SDK 决定，
                // 未知时按百分比处理（YC SDK getDeviceBatteryValue 就是百分比）。
                if (percent > 0 && percent <= 100) {
                    new RingDeviceStore(getApplicationContext()).saveBattery(percent, true, -1, false);
                }
            }

            @Override public void onStatus(String message) {
                if (syncStatus != null) syncStatus.setText(message);
            }

            @Override public void onMetrics(JSONArray metrics, String summary) {
                if (syncStatus != null) syncStatus.setText(summary + " · 正在上报…");
                WearableSyncPipeline.sync(YuchengRingActivity.this, driver, mac, metrics, summary,
                        new WearableSyncPipeline.Callback() {
                    @Override public void onStatus(String message) {
                        if (syncStatus != null) syncStatus.setText(summary + " · " + message);
                    }

                    @Override public void onSynced(String syncSummary) {
                        if (syncStatus != null) {
                            syncStatus.setText(summary + " · " + syncSummary
                                    + " · " + WearableFreshness.updatedLabel(System.currentTimeMillis()));
                        }
                        Toast.makeText(YuchengRingActivity.this, "玉成戒指数据已同步", Toast.LENGTH_SHORT).show();
                        refreshSyncedSummary();
                    }

                    @Override public void onError(String message) {
                        if (syncStatus != null) syncStatus.setText(summary + " · 上报失败：" + message);
                    }
                });
            }

            @Override public void onError(String message) {
                if (syncStatus != null) syncStatus.setText(message);
            }
        });
    }

    private void readAndSync() {
        if (!targetProfileId.isEmpty() && !boundDeviceMatchesTarget()) {
            if (syncStatus != null) {
                syncStatus.setText("当前未连接 " + targetLabel() + "，请先在下方扫描连接");
            }
            NativeUi.toast(this, "请先连接 " + targetLabel() + " 再同步");
            return;
        }
        if (isK6Connected()) {
            final String k6mac = getSharedPreferences("k6_connection", MODE_PRIVATE)
                    .getString("mac", "");
            final String k6name = getSharedPreferences("k6_connection", MODE_PRIVATE)
                    .getString("name", "CoolWear K6 手环");
            if (k6mac == null || k6mac.isEmpty()) {
                if (syncStatus != null) syncStatus.setText(UiTranslator.tr(YuchengRingActivity.this, "K6 MAC 缺失，请重新扫描连接"));
                return;
            }
            WearableDeviceList.ensure(this, k6mac, "coolwear_k6", k6name);
            JSONArray k6Metrics = K6LiveStore.snapshot(this);
            if (k6Metrics.length() == 0) {
                if (syncStatus != null) {
                    syncStatus.setText(UiTranslator.tr(YuchengRingActivity.this, "K6 已连接，正在等待实时数据…"));
                }
                k6AutoSyncScheduled = false;
                NativeUi.toast(this, "K6 已连接，等待实时数据");
                return;
            }
            // 先切到 K6 自己的设备槽，避免 IZ18 的绑定把 K6 上报拦截。
            WearableDeviceList.activate(this, k6mac);
            RingDeviceStore k6Store = new RingDeviceStore(this);
            if (!"coolwear_k6".equalsIgnoreCase(k6Store.profileId())) {
                k6Store.saveProfileId("coolwear_k6");
                k6Store.saveDisplayName(k6name);
            }
            final WearableDriver k6Driver = WearableRegistry.byProfile("coolwear_k6");
            if (k6Driver == null) {
                if (syncStatus != null) syncStatus.setText(UiTranslator.tr(YuchengRingActivity.this, "K6 驱动未注册"));
                return;
            }
            if (syncStatus != null) syncStatus.setText(UiTranslator.tr(YuchengRingActivity.this, "K6 已连接，正在同步实时数据…"));
            WearableSyncPipeline.sync(this, k6Driver, k6mac, k6Metrics, "K6 实时数据",
                    new WearableSyncPipeline.Callback() {
                @Override public void onStatus(String message) {
                    if (syncStatus != null) syncStatus.setText(message);
                }

                @Override public void onSynced(String summary) {
                    if (syncStatus != null) {
                        syncStatus.setText("K6 数据已同步 · " + summary + " · "
                                + WearableFreshness.updatedLabel(System.currentTimeMillis()));
                    }
                    Toast.makeText(YuchengRingActivity.this, "K6 数据已同步", Toast.LENGTH_SHORT).show();
                    refreshSyncedSummary();
                }

                @Override public void onError(String message) {
                    if (syncStatus != null) syncStatus.setText("K6 同步失败：" + message);
                }
            });
            return;
        }
        if (RingAutoSync.isRunning()) {
            if (syncStatus != null) syncStatus.setText(UiTranslator.tr(YuchengRingActivity.this, "后台正在同步智能穿戴设备数据，请稍候…"));
            return;
        }
        if (!isYuchengProfile() && veepoo == null) {
            if (syncStatus != null) syncStatus.setText(UiTranslator.tr(YuchengRingActivity.this, "Veepoo SDK 未初始化，无法读数"));
            return;
        }
        boolean ycReady = false;
        try {
            ycReady = isYuchengProfile()
                    && YCBTClient.connectState() == Constants.BLEState.ReadWriteOK;
        } catch (Throwable ignored) {
        }
        if (!RingConnectionState.isConnected() && !ycReady) {
            if (syncStatus != null) syncStatus.setText(UiTranslator.tr(YuchengRingActivity.this, "请先连接智能穿戴设备，再读取数据"));
            return;
        }
        if (RingSyncManager.isSyncing()) {
            if (syncStatus != null) syncStatus.setText(UiTranslator.tr(YuchengRingActivity.this, "上一次同步尚未完成…"));
            return;
        }
        final String mac = connectingMac != null ? connectingMac : RingConnectionState.lastMac(this);
        if (isYuchengProfile()) {
            readAndSyncYucheng(mac);
            return;
        }
        if (syncStatus != null) syncStatus.setText(UiTranslator.tr(YuchengRingActivity.this, "正在读取智能穿戴设备数据…"));
        Log.i("YuchengRing", "readAndSync start mac=" + mac);
        // manual=true：用户主动点「立即读取并同步」，允许实时点测心率/血氧（耗时换准确）；
        // 后台自动同步走 BACKGROUND，按 10 分钟新鲜度门控点测，省电。
        WearableDriver driver = WearableRegistry.current(this);
        if (driver == null) driver = new VeepooWearableDriver();
        final WearableDriver selected = driver;
        selected.read(this, WearableDriver.ReadMode.MANUAL, new WearableDriver.Callback() {
            @Override public void onBattery(int percent) {
                if (percent > 0 && syncStatus != null) {
                    syncStatus.setText("电量 " + percent + "% · 正在读取健康数据…");
                }
            }

            @Override public void onStatus(String message) {
                if (syncStatus != null) syncStatus.setText(message);
            }

            @Override public void onMetrics(JSONArray metrics, String summary) {
                if (syncStatus != null) syncStatus.setText(summary + " · 正在上报…");
                Log.i("YuchengRing", "readAndSync ready metrics=" + metrics.length() + " summary=" + summary);
                WearableSyncPipeline.sync(YuchengRingActivity.this, selected, mac, metrics, summary,
                        new WearableSyncPipeline.Callback() {
                    @Override public void onStatus(String message) {
                        if (syncStatus != null) syncStatus.setText(summary + " · " + message);
                    }

                    @Override public void onSynced(String syncSummary) {
                        if (syncStatus != null) {
                            syncStatus.setText(summary + " · " + syncSummary
                                    + " · " + WearableFreshness.updatedLabel(System.currentTimeMillis()));
                        }
                        Toast.makeText(YuchengRingActivity.this, "智能穿戴设备数据已同步", Toast.LENGTH_SHORT).show();
                        refreshSyncedSummary();
                    }

                    @Override public void onError(String message) {
                        if (syncStatus != null) syncStatus.setText(summary + " · 上报失败：" + message);
                    }
                });
            }

            @Override public void onError(String message) {
                if (syncStatus != null) syncStatus.setText("读数失败：" + message);
            }
        });
    }

    private IBleWriteResponse writeResponse() {
        return code -> Log.d("YuchengRing", "write response=" + code);
    }

    /** 拉后端 summary 并展示"档案最新值"，保证智能穿戴设备页与首页数值一致。 */
    private void refreshSyncedSummary() {
        renderSavedDevices();
        String memberId = new SessionStore(this).memberId();
        if (memberId.isEmpty()) return;
        // YC 页优先展示本设备本次上报的本地快照。后端 summary 在 active-device 过滤部署前
        // 可能仍含已解绑 C16 的 HRV/压力/睡眠；不能在 YC 页把旧设备值当成本设备值。
        if (isYuchengProfile()) {
            String local = localYuchengSummary();
            if (!local.isEmpty()) {
                if (syncStatus != null) syncStatus.setText(local);
                return;
            }
        }
        new ApiClient(this).get("/api/v1/members/" + memberId + "/wearables/summary?days=1",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        if (isFinishing()) return;
                        String text = authoritativeText(data);
                        if (syncStatus != null && text != null && !text.isEmpty()) syncStatus.setText(text);
                    }

                    @Override public void onError(String message) { }
                });
    }

    /** 只读本设备最近一次上报快照，避免被后端多设备历史污染。 */
    private String localYuchengSummary() {
        RingDeviceStore store = new RingDeviceStore(getApplicationContext());
        String raw = store.lastMetricsJson();
        if (raw == null || raw.isEmpty()) return "";
        StringBuilder sb = new StringBuilder("设备最新：");
        try {
            org.json.JSONArray arr = new org.json.JSONArray(raw);
            for (int i = 0; i < arr.length(); i++) {
                org.json.JSONObject m = arr.optJSONObject(i);
                if (m == null) continue;
                String type = m.optString("metric_type", "");
                if ("heart_rate".equals(type)) {
                    appendPart(sb, "心率 " + formatNum(m.optDouble("value", Double.NaN)) + "bpm");
                } else if ("blood_pressure".equals(type)) {
                    String bp = m.optString("value_text", "").trim();
                    if (!bp.isEmpty()) appendPart(sb, "血压 " + bp + "mmHg");
                } else if ("spo2".equals(type)) {
                    appendPart(sb, "血氧 " + formatNum(m.optDouble("value", Double.NaN)) + "%");
                } else if ("temperature".equals(type)) {
                    appendPart(sb, "体温 " + formatNum(m.optDouble("value", Double.NaN)) + "℃");
                } else if ("steps".equals(type)) {
                    appendPart(sb, "步数 " + formatNum(m.optDouble("value", Double.NaN)) + "步");
                } else if ("active_energy".equals(type)) {
                    appendPart(sb, "活动 " + formatNum(m.optDouble("value", Double.NaN)) + "kcal");
                } else if ("distance".equals(type)) {
                    appendPart(sb, "距离 " + formatNum(m.optDouble("value", Double.NaN)) + "km");
                } else if ("hrv".equals(type)) {
                    appendPart(sb, "HRV " + formatNum(m.optDouble("value", Double.NaN)) + "ms");
                } else if ("stress".equals(type)) {
                    appendPart(sb, "压力 " + formatNum(m.optDouble("value", Double.NaN)) + "分");
                } else if ("sleep".equals(type)) {
                    appendPart(sb, "睡眠 " + formatNum(m.optDouble("value", Double.NaN)) + "h");
                }
            }
        } catch (Throwable e) {
            return "";
        }
        int battery = store.battery();
        if (battery > 0 && battery <= 100) {
            // 电量按可信度展示：旧值/档位误读不再显示成「电量 80%」的当前值。
            WearableBattery.Verdict verdict = WearableBattery.evaluate(this);
            if (verdict.level == WearableBattery.Level.FRESH
                    || verdict.level == WearableBattery.Level.AGING) {
                appendPart(sb, "电量 " + verdict.percent + "%"
                        + (verdict.charging ? "（充电中）" : ""));
            } else if (verdict.level == WearableBattery.Level.STALE) {
                appendPart(sb, "电量 " + verdict.percent + "%（"
                        + WearableFreshness.format(verdict.atMillis) + " 读到）");
            } else {
                appendPart(sb, "电量读数不可靠");
            }
        }
        return sb.length() <= "设备最新：".length() ? "" : sb.toString();
    }

    private String formatNum(double value) {
        if (Double.isNaN(value) || Double.isInfinite(value)) return "--";
        if (Math.abs(value - Math.rint(value)) < 0.05) return String.valueOf((long) Math.rint(value));
        return String.format(java.util.Locale.CHINA, "%.2f", value);
    }

    private String authoritativeText(JSONObject data) {
        StringBuilder sb = new StringBuilder("档案最新：");
        JSONObject types = data.optJSONObject("types");
        boolean band = WearableProfiles.isBandDevice(this);
        appendType(sb, "心率", types, "heart_rate", "bpm", 0);
        // 手环（C16）产品能力不含血压/HRV/压力，这些历史估算值不展示，避免用户误以为手环测量了这些指标。
        if (!band) {
            JSONObject bp = data.optJSONObject("blood_pressure_latest");
            if (bp != null) {
                String text = BpDisplay.calibrated(this, bp.optString("value_text", "").trim());
                if (!text.isEmpty()) appendPart(sb, "血压 " + text + "mmHg");
            }
        }
        appendType(sb, "血氧", types, "spo2", "%", 0);
        if (!band) appendType(sb, "HRV", types, "hrv", "ms", 0);
        appendType(sb, "体温", types, "temperature", "℃", 1);
        if (!band) appendType(sb, "压力", types, "stress", "分", 0);
        JSONObject sleep = types == null ? null : types.optJSONObject("sleep");
        if (sleep != null) {
            // 绑定当天：绑定前夜的睡眠是设备里遗留的旧数据（可能是前任使用者/测试），不展示。
            long boundAt = new RingDeviceStore(getApplicationContext()).boundAt();
            long sleepAt = parseServerUtcMs(sleep.optString("latest_at", ""));
            boolean sleepBeforeBound = band && boundAt > 0 && sleepAt > 0 && sleepAt < boundAt;
            if (sleepBeforeBound) {
                Log.i("YuchengRing", "sleep hidden in summary: sleepAt=" + sleepAt + " boundAt=" + boundAt);
            } else {
                double hours = sleep.optDouble("latest", Double.NaN);
                if (!Double.isNaN(hours) && hours > 0) {
                    String part = "睡眠 " + String.format(java.util.Locale.CHINA, "%.1f", hours) + "h";
                    RingDeviceStore store = new RingDeviceStore(getApplicationContext());
                    JSONObject structure = store.sleepStructure();
                    if (structure != null) {
                        int deep = structure.optInt("deep", -1);
                        int light = structure.optInt("light", -1);
                        int rem = structure.optInt("rem", -1);
                        if (deep > 0 || light > 0) {
                            part += "（深睡 " + formatMinutes(deep) + " / 浅睡 " + formatMinutes(light)
                                    + (rem >= 0 ? " / 快速眼动 " + formatMinutes(rem) : "") + "）";
                        }
                    }
                    appendPart(sb, part);
                }
            }
        }
        if (sb.length() <= "档案最新：".length()) {
            return "已同步，档案暂无可用指标（数据可能仍在处理中，稍后刷新）";
        }
        sb.append(" · ").append(WearableFreshness.updatedLabel(this, data));
        return sb.toString();
    }

    /** 服务端 UTC naive/带时区时间 → epoch ms（失败返回 0）。 */
    private static long parseServerUtcMs(String raw) {
        if (raw == null || raw.trim().isEmpty()) return 0;
        String value = raw.trim();
        try {
            return java.time.OffsetDateTime.parse(value).toInstant().toEpochMilli();
        } catch (Throwable ignored) {
        }
        try {
            return java.time.LocalDateTime.parse(value)
                    .toInstant(java.time.ZoneOffset.UTC).toEpochMilli();
        } catch (Throwable ignored) {
        }
        return 0;
    }

    private static void appendType(StringBuilder sb, String label, JSONObject types, String type, String unit, int decimals) {
        if (types == null) return;
        JSONObject item = types.optJSONObject(type);
        if (item == null) return;
        double value = item.optDouble("latest", Double.NaN);
        if (Double.isNaN(value) || value <= 0) return;
        String text = decimals <= 0
                ? String.format(java.util.Locale.CHINA, "%.0f", value)
                : String.format(java.util.Locale.CHINA, "%." + decimals + "f", value);
        appendPart(sb, label + " " + text + unit);
    }

    private static void appendPart(StringBuilder sb, String part) {
        if (part == null || part.isEmpty()) return;
        if (sb.length() > "档案最新：".length()) sb.append(" · ");
        sb.append(part);
    }

    private static String formatMinutes(int minutes) {
        if (minutes <= 0) return "--";
        return (minutes / 60) + "h " + (minutes % 60) + "m";
    }

    /** 测量中状态：文字爱马仕橙（真实设备进度文案由调用方传入）。 */
    private void setMeasuringStatus(String text) {
        if (status == null) return;
        status.setTextColor(NativeUi.color(this, R.color.care_hermes_orange));
        status.setText(text);
    }

    /** 测量结束/异常/结果：恢复常规文字颜色。 */
    private void setNormalStatus(String text) {
        if (status == null) return;
        status.setTextColor(NativeUi.color(this, R.color.care_ink));
        status.setText(text);
    }

    /** 真实设备进度条（0–100，爱马仕橙）。 */
    private void showMeasureProgress(int percent) {
        if (measureBar == null) return;
        measureBar.setProgress(Math.max(0, Math.min(100, percent)));
        measureBar.setVisibility(android.view.View.VISIBLE);
    }

    private void hideMeasureProgress() {
        if (measureBar != null) measureBar.setVisibility(android.view.View.GONE);
    }

    /** 没有真实进度时的动态百分比兜底（爱马仕橙 + 5→92%）。 */
    private void startMeasureProgress(String template) {
        if (status == null) return;
        if (measureProgress != null) measureProgress.cancel();
        measureProgress = AnalysisProgress.start(status, template);
    }

    private void cancelMeasureProgress() {
        if (measureProgress == null) return;
        measureProgress.cancel();
        measureProgress = null;
    }

    private void stopMeasureProgress(boolean success) {
        if (measureProgress == null) return;
        if (success) {
            measureProgress.succeed();
        } else {
            measureProgress.fail();
        }
        measureProgress = null;
    }

    /** 静息实测血压：设备历史血压是周期估算值，想要"此刻"的值需主动测量。 */
    private void measureBp() {
        if (veepoo == null || !RingConnectionState.isConnected()) {
            status.setText(UiTranslator.tr(YuchengRingActivity.this, "请先连接智能穿戴设备，再测血压"));
            return;
        }
        if (measuring || RingBpMonitor.isMeasuring()) {
            status.setText(UiTranslator.tr(YuchengRingActivity.this, "正在测量中，请稍候…"));
            return;
        }
        if (!RingCapabilities.bpLikelySupported()) {
            status.setText(UiTranslator.tr(YuchengRingActivity.this, "该智能穿戴设备设备能力未开启血压测量（无法主动实测）"));
            return;
        }
        measuring = true;
        hideMeasureProgress();
        startMeasureProgress(getString(R.string.analysis_measure_bp));
        final boolean[] done = {false};
        final boolean[] realProgress = {false};
        final Handler handler = new Handler(Looper.getMainLooper());
        final Runnable timeout = () -> {
            if (done[0]) return;
            done[0] = true;
            measuring = false;
            try {
                veepoo.stopDetectBP(writeResponse(), EBPDetectModel.DETECT_MODEL_PUBLIC);
            } catch (Throwable ignored) {
            }
            stopMeasureProgress(false);
            hideMeasureProgress();
            setNormalStatus("血压测量超时：请确认智能穿戴设备已戴好、电量充足后重试");
        };
        handler.postDelayed(timeout, 90000);
        try {
            veepoo.startDetectBP(writeResponse(), new IBPDetectDataListener() {
                @Override public void onDataChange(BpData data) {
                    if (data == null || done[0]) return;
                    Log.i("YuchengRing", "BP detect progress=" + data.getProgress()
                            + " status=" + data.getStatus()
                            + " low=" + data.getLowPressure() + " high=" + data.getHighPressure());
                    int progress = data.getProgress();
                    if (data.isHaveProgress() && progress > 0 && progress < 100
                            && data.getStatus() == EBPDetectStatus.STATE_BP_NORMAL) {
                        // 设备有真实进度时优先展示真实值；没有真实进度时保留动态百分比兜底。
                        if (!realProgress[0]) {
                            realProgress[0] = true;
                            cancelMeasureProgress();
                        }
                        showMeasureProgress(progress);
                        setMeasuringStatus(getString(R.string.analysis_measure_bp_real, progress));
                    }
                    if (data.getStatus() == EBPDetectStatus.STATE_BP_NORMAL
                            && data.getHighPressure() > 0 && data.getLowPressure() > 0
                            && data.getHighPressure() > data.getLowPressure()) {
                        done[0] = true;
                        measuring = false;
                        handler.removeCallbacks(timeout);
                        int high = data.getHighPressure();
                        int low = data.getLowPressure();
                        stopMeasureProgress(true);
                        hideMeasureProgress();
                        setNormalStatus("血压（智能穿戴设备实测）：" + high + "/" + low + " mmHg");
                        showMeasurementAnalysis("血压分析", bpAnalysisText(high, low), high >= 140 || low >= 90 || high < 90 || low < 60);
                        AnomalyNotifier.checkBp(YuchengRingActivity.this, high, low);
                        try {
                            veepoo.stopDetectBP(writeResponse(), EBPDetectModel.DETECT_MODEL_PUBLIC);
                        } catch (Throwable ignored) {
                        }
                        uploadSingleMetric("blood_pressure", high, high + "/" + low, "mmHg");
                    } else if (data.getStatus() == EBPDetectStatus.STATE_BP_WEAR_OFF) {
                        stopMeasureProgress(false);
                        hideMeasureProgress();
                        setNormalStatus("未检测到佩戴：请戴好智能穿戴设备再测血压");
                    } else if (data.getStatus() == EBPDetectStatus.STATE_BP_LOW_BATTERY) {
                        stopMeasureProgress(false);
                        hideMeasureProgress();
                        setNormalStatus("智能穿戴设备电量不足，无法测血压");
                    }
                }
            }, EBPDetectModel.DETECT_MODEL_PUBLIC);
        } catch (Throwable e) {
            done[0] = true;
            measuring = false;
            handler.removeCallbacks(timeout);
            stopMeasureProgress(false);
            hideMeasureProgress();
            setNormalStatus("开始血压测量失败：" + e.getMessage());
        }
    }

    /** 实测体温（约 30–60 秒），结果直接上报。 */
    private void measureTemperature() {
        if (veepoo == null || !RingConnectionState.isConnected()) {
            status.setText(UiTranslator.tr(YuchengRingActivity.this, "请先连接智能穿戴设备，再测体温"));
            return;
        }
        if (measuring) {
            status.setText(UiTranslator.tr(YuchengRingActivity.this, "正在测量中，请稍候…"));
            return;
        }
        if (!RingCapabilities.temperatureLikelySupported()) {
            status.setText(UiTranslator.tr(YuchengRingActivity.this, "该智能穿戴设备不支持体温测量（设备能力未开启）"));
            return;
        }
        measuring = true;
        hideMeasureProgress();
        setMeasuringStatus(getString(R.string.analysis_measure_temp_wait));
        final boolean[] done = {false};
        final Handler handler = new Handler(Looper.getMainLooper());
        final ITemptureDetectDataListener listener = new ITemptureDetectDataListener() {
            @Override public void onDataChange(TemptureDetectData data) {
                if (data == null || done[0]) return;
                int opt = data.getOprate();
                int state = data.getDeviceState();
                float value = data.getTempture();
                Log.i("YuchengRing", "temp detect opt=" + opt + " state=" + state
                        + " progress=" + data.getProgress() + " temp=" + value);
                if (opt == 0) {
                    done[0] = true;
                    measuring = false;
                    hideMeasureProgress();
                    setNormalStatus("智能穿戴设备不支持体温测量");
                    return;
                }
                if (opt != 2 && (state == 0 || state == 7)) {
                    // 设备真实进度与真实温度值：文字 + 进度条统一爱马仕橙。
                    int progress = data.getProgress();
                    boolean validValue = value > 30 && value < 45;
                    if (progress >= 0) {
                        showMeasureProgress(progress);
                        setMeasuringStatus(validValue
                                ? getString(R.string.analysis_measure_temp_real, progress, value)
                                : getString(R.string.analysis_measure_temp_progress, progress));
                    }
                    if (progress >= 100 && validValue) {
                        done[0] = true;
                        measuring = false;
                        hideMeasureProgress();
                        setNormalStatus("体温（智能穿戴设备实测）：" + value + "℃");
                        showMeasurementAnalysis("体温分析", tempAnalysisText(value), value >= 37.3f || value < 36.0f);
                        AnomalyNotifier.checkTemperature(YuchengRingActivity.this, value);
                        try {
                            veepoo.stopDetectTempture(writeResponse(), this);
                        } catch (Throwable ignored) {
                        }
                        uploadSingleMetric("temperature", Math.round(value * 10) / 10.0, "", "°C");
                    }
                } else if (state >= 1 && state <= 7) {
                    hideMeasureProgress();
                    setNormalStatus("设备正忙，体温测量已停止");
                } else if (state == 8) {
                    hideMeasureProgress();
                    setNormalStatus("智能穿戴设备电量不足，无法测体温");
                } else if (state == 9) {
                    hideMeasureProgress();
                    setNormalStatus("体温传感器异常，请联系售后");
                }
            }
        };
        try {
            veepoo.startDetectTempture(writeResponse(), listener);
            handler.postDelayed(() -> {
                if (done[0]) return;
                done[0] = true;
                measuring = false;
                try {
                    veepoo.stopDetectTempture(writeResponse(), listener);
                } catch (Throwable ignored) {
                }
                hideMeasureProgress();
                setNormalStatus("体温测量超时，请重试");
            }, 70000);
        } catch (Throwable e) {
            done[0] = true;
            measuring = false;
            hideMeasureProgress();
            setNormalStatus("开始体温测量失败：" + e.getMessage());
        }
    }

    /** 测量完成后的「正在分析」提示（爱马仕橙 + 动态百分比）。 */
    private void showMeasurementAnalysis(String title, String analysis, boolean abnormal) {
        LinearLayout box = NativeUi.column(this);
        box.setPadding(dp(20), dp(8), dp(20), 0);
        TextView line = NativeUi.body(this, getString(R.string.analysis_measure_done, 5));
        ProgressBar bar = new ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal);
        bar.setIndeterminate(true);
        AnalysisProgress.tint(bar);
        LinearLayout.LayoutParams barLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, dp(6));
        barLp.topMargin = dp(8);
        box.addView(line);
        box.addView(bar, barLp);

        final AnalysisProgress analysisProgress = AnalysisProgress.create();
        analysisProgress.bind(line, getString(R.string.analysis_measure_done));
        analysisProgress.start();

        androidx.appcompat.app.AlertDialog dialog = new androidx.appcompat.app.AlertDialog.Builder(this)
                .setTitle(title)
                .setView(box)
                .setPositiveButton("知道了", null)
                .create();
        dialog.setOnDismissListener(d -> analysisProgress.cancel());
        dialog.show();
        new Handler(Looper.getMainLooper()).postDelayed(() -> {
            analysisProgress.succeed();
            box.removeAllViews();
            TextView resultView = NativeUi.body(this, analysis);
            if (abnormal) {
                resultView.setTextColor(NativeUi.color(this, R.color.care_hermes_orange));
            }
            box.addView(resultView);
            autoSaveAnalysisEvent(title, analysis);
        }, 1200);
    }

    /** 实测分析自动写入健康档案（不要求用户点击）。 */
    private void autoSaveAnalysisEvent(String title, String analysis) {
        String memberId = new SessionStore(this).memberId();
        if (memberId == null || memberId.isEmpty()) return;
        try {
            JSONObject payload = new JSONObject();
            payload.put("event_type", "measurement_analysis");
            payload.put("title", title);
            payload.put("summary", analysis == null ? "" : (analysis.length() > 1900 ? analysis.substring(0, 1900) : analysis));
            payload.put("event_time", java.time.OffsetDateTime.now().format(
                    java.time.format.DateTimeFormatter.ISO_OFFSET_DATE_TIME));
            payload.put("source_type", "device");
            String mac = connectingMac != null ? connectingMac : RingConnectionState.lastMac(this);
            payload.put("source_id", mac == null ? "" : mac);
            new ApiClient(this).post("/api/v1/records/members/" + memberId + "/events", payload,
                    new ApiClient.JsonCallback() {
                        @Override public void onSuccess(JSONObject data) {
                        }
                        @Override public void onError(String message) {
                        }
                    });
        } catch (Exception ignored) {
        }
    }

    private String bpAnalysisText(int high, int low) {
        String grade;
        String advice;
        if (high >= 180 || low >= 110) {
            grade = "3 级（重度）";
            advice = "建议尽快就医复查；如伴头痛、胸痛、视物模糊请立即就医。";
        } else if (high >= 160 || low >= 100) {
            grade = "2 级（中度）";
            advice = "建议近几天连续晨起/睡前复测，并携带记录尽快复诊。";
        } else if (high >= 140 || low >= 90) {
            grade = "1 级（轻度）";
            advice = "建议安静休息 5 分钟后复测；连续多日偏高请就医评估。";
        } else if (high >= 120 || low >= 80) {
            grade = "正常高值";
            advice = "注意低盐饮食、规律运动，保持每日固定时间测量并记录趋势。";
        } else {
            grade = "正常";
            advice = "继续保持良好作息；如出现头晕、乏力等不适请复测。";
        }
        int pulse = high - low;
        StringBuilder sb = new StringBuilder();
        sb.append("智能穿戴设备实测：").append(high).append("/").append(low).append(" mmHg\n");
        sb.append("分级：").append(grade).append("（中国高血压指南诊室标准）\n");
        sb.append("脉压差：").append(pulse).append(" mmHg")
                .append(pulse >= 30 && pulse <= 50 ? "（正常范围）" : "（偏高/偏低，建议关注）").append("\n\n");
        sb.append(advice).append("\n\n");
        sb.append("说明：智能穿戴设备血压为光电估算，单次结果仅供参考，确诊/调药请以医院血压计与医生意见为准。");
        return sb.toString();
    }

    private String tempAnalysisText(float value) {
        String level;
        String advice;
        if (value < 36.0f) {
            level = "偏低";
            advice = "注意保暖、补充温热饮食；若持续偏低并伴乏力畏寒，建议就医。";
        } else if (value < 37.3f) {
            level = "正常";
            advice = "体温正常，继续保持规律作息与充足饮水。";
        } else if (value < 38.0f) {
            level = "低热";
            advice = "多喝温水、注意休息并每 2–4 小时复测；若持续或加重请就医。";
        } else if (value < 39.0f) {
            level = "中度发热";
            advice = "建议休息、补水并尽快就医评估，避免自行用药掩盖病情。";
        } else {
            level = "高热";
            advice = "建议立即就医；如伴意识改变、抽搐、呼吸困难请呼叫急救。";
        }
        StringBuilder sb = new StringBuilder();
        sb.append("智能穿戴设备实测：").append(String.format(java.util.Locale.CHINA, "%.1f", value)).append(" ℃\n");
        sb.append("分级：").append(level).append("\n\n");
        sb.append(advice).append("\n\n");
        sb.append("说明：智能穿戴设备体温为体表光电估算，会受环境与佩戴影响；发热判断请以腋温/耳温计为准。");
        return sb.toString();
    }

    /** 单条实测指标上报（复用 RingSyncManager 的绑定/ingest 链路）。 */
    private void uploadSingleMetric(String type, double value, String valueText, String unit) {
        String mac = connectingMac != null ? connectingMac : RingConnectionState.lastMac(this);
        if (mac == null || mac.isEmpty()) return;
        JSONArray metrics = new JSONArray();
        try {
            JSONObject metric = new JSONObject();
            metric.put("metric_type", type);
            metric.put("value", value);
            if (valueText != null && !valueText.isEmpty()) metric.put("value_text", valueText);
            if ("blood_pressure".equals(type) && valueText != null) {
                String[] parts = valueText.split("/");
                if (parts.length == 2) {
                    try {
                        metric.put("systolic", Integer.parseInt(parts[0].trim()));
                        metric.put("diastolic", Integer.parseInt(parts[1].trim()));
                    } catch (NumberFormatException ignored) {
                    }
                }
            }
            metric.put("unit", unit);
            metric.put("start_at", java.time.OffsetDateTime.now().format(
                    java.time.format.DateTimeFormatter.ISO_OFFSET_DATE_TIME));
            metric.put("source", "iz18");
            metrics.put(metric);
        } catch (Exception ignored) {
        }
        RingSyncManager.sync(this, mac, metrics, new RingSyncManager.Callback() {
            @Override public void onStatus(String message) { }

            @Override public void onSynced(String summary) {
                Toast.makeText(YuchengRingActivity.this, "实测数据已上报", Toast.LENGTH_SHORT).show();
                refreshSyncedSummary();
                Intent ringSync = new Intent(RingAutoSync.ACTION_RING_SYNCED);
                ringSync.setPackage(getPackageName());
                sendBroadcast(ringSync);
            }

            @Override public void onError(String message) {
                status.setText("实测数据上报失败：" + message);
            }
        });
    }

    @Override
    protected void onResume() {
        super.onResume();
        // 2026-12-13（REC-026）：从设置密码页返回后复位引导标记。
        if (launchingPwdSetup) {
            launchingPwdSetup = false;
            devicePwdPrompted = false;
            bindJustCompleted = false;
            // 2026-12-13（REC-030）：当前设备引导结束，释放互斥；
            // 若有设备在排队，串行处理下一台（保证每台都能设密码，不被吞掉）。
            pwdGuideInFlight = false;
            final String queuedMac = pendingPwdGuideMac;
            final String queuedName = pendingPwdGuideName;
            pendingPwdGuideMac = "";
            pendingPwdGuideName = "";
            if (queuedMac != null && !queuedMac.isEmpty()) {
                status.postDelayed(() -> promptDevicePasswordOnce(queuedMac, queuedName), 900);
            }
        }
        // 2026-12-12：设备页可见只做"短时让路"（进入页面后 90 秒内不抢 BLE），
        // 不再整体停摆自动同步。旧实现长时间停留本页会导致首页/后台数据停止更新，
        // 用户看到的就是"同步不及时"。
        RingAutoSync.setRingPageVisible(true);
        updateK6Fallback();
        renderSavedDevices();
        if (pendingAction != null) {
            final String action = pendingAction;
            pendingAction = null;
            new android.os.Handler(android.os.Looper.getMainLooper()).postDelayed(() -> {
                if ("bp".equals(action)) {
                    if (RingConnectionState.isConnected()) measureBp();
                    else NativeUi.toast(this, "请先在页面连接智能穿戴设备");
                } else if ("temp".equals(action)) {
                    if (RingConnectionState.isConnected()) measureTemperature();
                    else NativeUi.toast(this, "请先在页面连接智能穿戴设备");
                }
            }, 700);
        }
    }

    @Override
    protected void onPause() {
        RingAutoSync.setRingPageVisible(false);
        super.onPause();
    }

    /** 标准 BLE 扫描：弥合厂商 SDK 只返回自家设备的问题，让 IZ18/LZ18 等也能出现在同一列表。 */
    private void startStandardScan() {
        try {
            BluetoothManager manager = (BluetoothManager) getSystemService(Context.BLUETOOTH_SERVICE);
            BluetoothAdapter adapter = manager == null ? null : manager.getAdapter();
            if (adapter == null || !adapter.isEnabled()) return;
            standardScanner = adapter.getBluetoothLeScanner();
            if (standardScanner == null) return;
            // 已配对设备也加入列表，避免厂商 App 占用后停止广播。
            try {
                for (android.bluetooth.BluetoothDevice bonded : adapter.getBondedDevices()) {
                    if (bonded == null || bonded.getAddress() == null) continue;
                    String mac = bonded.getAddress();
                    if (!seen.add(mac)) continue;
                    ScanDeviceBean bean = new ScanDeviceBean();
                    bean.setDeviceMac(mac);
                    bean.setDeviceName((bonded.getName() == null ? getString(R.string.yc_not_named) : bonded.getName()) + " (已配对)");
                    bean.setDeviceRssi(-127);
                    bean.device = bonded;
                    veepooMacs.add(mac);
                    runOnUiThread(() -> addDevice(bean));
                }
            } catch (Throwable ignored) {
            }
            standardCallback = new ScanCallback() {
                @Override
                public void onScanResult(int callbackType, ScanResult result) {
                    handleStandardResult(result);
                }

                @Override
                public void onBatchScanResults(java.util.List<ScanResult> results) {
                    if (results == null) return;
                    for (ScanResult result : results) handleStandardResult(result);
                }

                @Override
                public void onScanFailed(int errorCode) {
                    status.setText("蓝牙扫描失败，错误码 " + errorCode);
                }
            };
            standardScanner.startScan(standardCallback);
            scanHandler.postDelayed(this::stopStandardScan, 13000);
        } catch (Throwable ignored) {
        }
    }

    private void handleStandardResult(ScanResult result) {
        if (result == null || result.getDevice() == null) return;
        String mac = result.getDevice().getAddress();
        if (mac == null || !seen.add(mac)) return;
        // 与 BleDevicesActivity 一致：优先读取广播包中的 deviceName，
        // 很多设备（包括 IZ18）的 BluetoothDevice.getName() 为空，但广播名存在。
        String name = null;
        try {
            if (result.getScanRecord() != null) name = result.getScanRecord().getDeviceName();
        } catch (Throwable ignored) {
        }
        if (name == null || name.isEmpty()) {
            try {
                name = result.getDevice().getName();
            } catch (Throwable ignored) {
            }
        }
        // 先按内置设备画像归类：玉成广播也可能带 Veepoo 厂商位，必须先识别 YC，
        // 否则会被误标成 "· Veepoo"，点击后走 Veepoo 归属校验而一直连不上。
        WearableProfile scanProfile = WearableProfiles.matchScan(this, name, mac);
        boolean isYcDevice = scanProfile != null
                && "yucheng".equalsIgnoreCase(scanProfile.protocol);
        if (isYcDevice) {
            ycDevices.put(mac, result.getDevice());
            ScanDeviceBean ycBean = new ScanDeviceBean();
            ycBean.setDeviceMac(mac);
            ycBean.setDeviceName(name == null || name.isEmpty() ? "玉成智能穿戴设备" : name);
            ycBean.setDeviceRssi(result.getRssi());
            ycBean.device = result.getDevice();
            runOnUiThread(() -> addDevice(ycBean));
            return;
        }
        boolean isVpDevice = false;
        try {
            if (veepoo != null && result.getScanRecord() != null) {
                isVpDevice = veepoo.isVPDevice(result.getScanRecord().getBytes());
            }
        } catch (Throwable e) {
            Log.w("YuchengRing", "isVPDevice failed", e);
        }
        String upperName = name == null ? "" : name.toUpperCase();
        boolean ringName = upperName.contains("IZ18") || upperName.contains("LZ18") || upperName.contains("VEEPOO");
        if (isVpDevice || name == null || name.isEmpty() || ringName) {
            veepooMacs.add(mac);
        }
        if (isVpDevice || ringName) {
            ringMacs.add(mac);
        }
        if (isVpDevice) {
            if (name == null || name.isEmpty()) name = "IZ18/Veepoo";
            else name = name + " · Veepoo";
        }
        ScanDeviceBean bean = new ScanDeviceBean();
        bean.setDeviceMac(mac);
        bean.setDeviceName(name == null || name.isEmpty()
                ? getString(R.string.yc_not_named) + " (" + getString(R.string.yc_standard_ble) + ")"
                : name);
        bean.setDeviceRssi(result.getRssi());
        bean.device = result.getDevice();
        runOnUiThread(() -> addDevice(bean));
    }

    private void stopStandardScan() {
        boolean wasScanning = standardScanner != null && standardCallback != null;
        try {
            if (wasScanning) {
                standardScanner.stopScan(standardCallback);
            }
        } catch (Throwable ignored) {
        }
        standardScanner = null;
        standardCallback = null;
        if (wasScanning) {
            // 扫描结束（13s 超时或用户点了设备）后一次性排序，避免扫描期间列表跳动。
            prioritizeRingButtons();
        }
    }

    @Override
    public void onRequestPermissionsResult(int requestCode, @androidx.annotation.NonNull String[] permissions,
                                           @androidx.annotation.NonNull int[] grantResults) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults);
        if (requestCode == 1201 && autoScan && hasBlePermission()
                && RingConnectionState.lastMac(this) == null) {
            scanHandler.postDelayed(this::startScan, 400);
        }
    }

    private boolean hasBlePermission() {
        if (Build.VERSION.SDK_INT >= 31) {
            return ContextCompat.checkSelfPermission(this, Manifest.permission.BLUETOOTH_SCAN) == PackageManager.PERMISSION_GRANTED
                    && ContextCompat.checkSelfPermission(this, Manifest.permission.BLUETOOTH_CONNECT) == PackageManager.PERMISSION_GRANTED;
        }
        return ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED;
    }

    private void setupK6Session() {
        k6Session = K6Session.get(this);
        k6Session.setListener(new K6Session.Listener() {
            @Override public void onK6Connected(String mac, String name) {
                WearableDeviceList.ensure(YuchengRingActivity.this, mac, "coolwear_k6",
                        name == null || name.isEmpty() ? "CoolWear K6 手环" : name);
                renderSavedDevices();
                updateK6Fallback();
                if (syncStatus != null) syncStatus.setText(UiTranslator.tr(YuchengRingActivity.this, "K6 已连接，正在接收实时数据…"));
                // 2026-12-13（REC-021，用户强制）：任何穿戴设备都走同一套绑定流程。
                // K6 的 SDK 没有密码接口（物理上无密码），等价于「密码是 0000」，
                // 因此这里与 Veepoo 一致：提示连接成功 → 弹出设置新密码。
                try {
                    RingDeviceStore k6Store = new RingDeviceStore(YuchengRingActivity.this);
                    k6Store.saveProfileId("coolwear_k6");
                    DeviceIdentity.save(YuchengRingActivity.this, mac, "coolwear",
                            "coolwear_k6", name);
                    if (name != null && !name.trim().isEmpty()) {
                        k6Store.saveDisplayName(name);
                    }
                    WearableDeviceList.activate(YuchengRingActivity.this, mac);
                } catch (Throwable ignored) {
                }
                bindJustCompleted = true;
                final String bindMac = mac;
                final String bindName = name == null || name.isEmpty() ? "CoolWear K6 手环" : name;
                runOnUiThread(() -> {
                    Toast.makeText(YuchengRingActivity.this,
                            "设备已连接", Toast.LENGTH_SHORT).show();
                    promptDevicePasswordOnce(bindMac, bindName);
                });
                scheduleK6Sync(5000);
            }

            @Override public void onK6Disconnected() {
                if (syncStatus != null) syncStatus.setText(UiTranslator.tr(YuchengRingActivity.this, "K6 已断开，可重新扫描连接"));
                updateK6Fallback();
            }

            @Override public void onK6Metrics(java.util.Map<String, String> values) {
                if (syncStatus != null && !k6AutoSyncScheduled) {
                    String hr = values == null ? "" : values.get("心率");
                    String spo2 = values == null ? "" : values.get("血氧");
                    StringBuilder sb = new StringBuilder("K6 已连接");
                    if (hr != null && !hr.isEmpty()) sb.append(" · 心率 ").append(hr);
                    if (spo2 != null && !spo2.isEmpty()) sb.append(" · 血氧 ").append(spo2);
                    syncStatus.setText(sb);
                }
                scheduleK6Sync(2500);
            }

            @Override public void onK6Status(String message) {
                if (syncStatus != null && message != null && !message.isEmpty()) {
                    syncStatus.setText(message);
                }
            }
        });
    }

    private void scheduleK6Sync(long delayMs) {
        if (k6AutoSyncScheduled || isFinishing()) return;
        k6AutoSyncScheduled = true;
        new android.os.Handler(android.os.Looper.getMainLooper()).postDelayed(() -> {
            if (isFinishing()) return;
            readAndSync();
        }, delayMs);
    }

    private void connectK6(String mac, String name) {
        if (k6Session == null) setupK6Session();
        if (syncStatus != null) syncStatus.setText(UiTranslator.tr(YuchengRingActivity.this, "正在按统一流程连接 K6 手环…"));
        k6Session.connect(mac, name);
    }

    private void requestBlePermissions() {
        if (Build.VERSION.SDK_INT >= 31) {
            ActivityCompat.requestPermissions(this, new String[]{
                    Manifest.permission.BLUETOOTH_SCAN,
                    Manifest.permission.BLUETOOTH_CONNECT
            }, 1201);
        } else {
            ActivityCompat.requestPermissions(this, new String[]{Manifest.permission.ACCESS_FINE_LOCATION}, 1201);
        }
    }

    @Override
    protected void onDestroy() {
        if (measureProgress != null) {
            measureProgress.cancel();
            measureProgress = null;
        }
        try {
            YCBTClient.stopScanBle();
            YCBTClient.unRegisterBleStateChange(connectResponse);
        } catch (Throwable ignored) {
        }
        stopStandardScan();
        if (veepoo != null && veepooScanning) {
            try { veepoo.stopScanDevice(); } catch (Throwable ignored) { }
        }
        scanHandler.removeCallbacksAndMessages(null);
        super.onDestroy();
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }
}

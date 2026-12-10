package com.lingdong.kangyang.voice;

import android.Manifest;
import android.bluetooth.BluetoothAdapter;
import android.bluetooth.BluetoothDevice;
import android.content.pm.PackageManager;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.yucheng.ycbtsdk.Constants;
import com.yucheng.ycbtsdk.YCBTClient;

/**
 * 只读探测 YC121 的能力位（不解绑、不绑定、不上报数据）。
 *
 * <p>用于核实厂商说法：除了历史 HRV/压力位（isHasHrv/isHasPressure），
 * SDK 还有测量位（isHasHrvMeasurement / IS_HAS_MF_HRV / isHasPressureMeasurement /
 * 情绪压力）与 ECG HRV 通道。探测页只连接、打印、断开。</p>
 */
public class YcCapabilityProbeActivity extends BaseActivity {
    private static final String TAG = "YuchengCapsProbe";
    private static final String YC121_MAC = "C4:F7:DD:1A:71:F2";
    private final Handler handler = new Handler(Looper.getMainLooper());
    private TextView status;
    private boolean connecting;
    private boolean connected;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        RingAutoSync.setRingPageVisible(true);

        LinearLayout page = NativeUi.column(this);
        page.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        page.addView(buildHeader());

        LinearLayout content = NativeUi.column(this);
        content.setPadding(NativeUi.dp(this, 18), NativeUi.dp(this, 8),
                NativeUi.dp(this, 18), NativeUi.dp(this, 24));
        content.addView(NativeUi.text(this,
                "只读探测：连接 YC121，读取历史/测量/监测能力位与 measurementFunction，"
                        + "不绑定、不上报、不改设置；结束后自动断开。",
                10, NativeUi.color(this, R.color.care_sub), false));
        status = NativeUi.text(this, "准备连接…", 10,
                NativeUi.color(this, R.color.care_ink), false);
        status.setPadding(0, NativeUi.dp(this, 12), 0, 0);
        content.addView(status);
        com.google.android.material.button.MaterialButton retry =
                NativeUi.primaryButton(this, "重新连接并读取");
        retry.setOnClickListener(v -> connect());
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = NativeUi.dp(this, 12);
        content.addView(retry, lp);
        page.addView(NativeUi.scroll(this, content), new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f));
        setContentView(page);

        handler.postDelayed(this::connect, 600);
    }

    private LinearLayout buildHeader() {
        LinearLayout header = NativeUi.row(this);
        header.setGravity(Gravity.CENTER_VERTICAL);
        header.setPadding(NativeUi.dp(this, 18), NativeUi.dp(this, 14),
                NativeUi.dp(this, 18), NativeUi.dp(this, 6));
        FrameLayout back = new FrameLayout(this);
        back.setBackground(NativeUi.rounded(this,
                NativeUi.color(this, R.color.care_surface), 21));
        back.addView(NativeUi.icon(this, R.drawable.ic_back, R.color.care_ink),
                new FrameLayout.LayoutParams(NativeUi.dp(this, 20),
                        NativeUi.dp(this, 20), Gravity.CENTER));
        back.setOnClickListener(v -> finish());
        header.addView(back, new LinearLayout.LayoutParams(
                NativeUi.dp(this, 42), NativeUi.dp(this, 42)));
        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(NativeUi.dp(this, 12), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "YC CAPABILITY PROBE"));
        titles.addView(NativeUi.title(this, "YC 能力探测"));
        header.addView(titles, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        return header;
    }

    private boolean hasConnectPermission() {
        if (Build.VERSION.SDK_INT < 31) return true;
        return checkSelfPermission(Manifest.permission.BLUETOOTH_CONNECT)
                == PackageManager.PERMISSION_GRANTED;
    }

    private void connect() {
        if (connecting) return;
        if (!hasConnectPermission()) {
            setStatus("缺少蓝牙连接权限，无法探测。");
            return;
        }
        connecting = true;
        connected = false;
        setStatus("正在连接 YC121（" + YC121_MAC + "）…");
        Log.i(TAG, "probe connect " + YC121_MAC);
        try {
            BluetoothAdapter adapter = BluetoothAdapter.getDefaultAdapter();
            if (adapter == null || !adapter.isEnabled()) {
                connecting = false;
                setStatus("蓝牙未开启。");
                return;
            }
            BluetoothDevice device = adapter.getRemoteDevice(YC121_MAC);
            boolean started = YCBTClient.connectBleDevice(device, code -> runOnUiThread(() -> {
                connecting = false;
                if (code == Constants.BLEState.ReadWriteOK) {
                    connected = true;
                    setStatus("已连接，正在读取能力位…");
                    logCapabilities();
                    handler.postDelayed(this::disconnect, 8000);
                } else {
                    setStatus("连接失败 code=" + code + "（确认戒指在附近、未被其他 App 占用）");
                }
            }));
            if (!started) {
                connecting = false;
                setStatus("SDK 未接受连接请求。");
            }
        } catch (SecurityException e) {
            connecting = false;
            setStatus("蓝牙权限被拒绝：" + e.getMessage());
        } catch (Throwable e) {
            connecting = false;
            setStatus("连接异常：" + e.getClass().getSimpleName() + " " + e.getMessage());
        }
    }

    private void disconnect() {
        try {
            YCBTClient.disconnectBle();
        } catch (Throwable ignored) {
        }
        connected = false;
        setStatus(buildCapabilityText() + "\n\n已断开（未绑定、未上报）。");
    }

    private void logCapabilities() {
        String text = buildCapabilityText();
        Log.i(TAG, text.replace('\n', ' '));
        setStatus(text + "\n\n正在读取 measurementFunction…");
        try {
            YCBTClient.getMeasurementFunction((code, id, map) ->
                    Log.i(TAG, "measurementFunction code=" + code + " map=" + map));
        } catch (Throwable e) {
            Log.w(TAG, "measurementFunction failed: " + e.getMessage());
        }
        try {
            YCBTClient.getDeviceInfo((code, id, map) ->
                    Log.i(TAG, "deviceInfo code=" + code + " map=" + map));
        } catch (Throwable e) {
            Log.w(TAG, "deviceInfo failed: " + e.getMessage());
        }
    }

    private String buildCapabilityText() {
        try {
            return "历史/基础位：\n"
                    + "sleep=" + YCBTClient.isSupportFunction(Constants.FunctionConstant.ISHASSLEEP)
                    + " step=" + YCBTClient.isSupportFunction(Constants.FunctionConstant.ISHASSTEPCOUNT)
                    + " heart=" + YCBTClient.isSupportFunction(Constants.FunctionConstant.ISHASHEARTRATE)
                    + " bp=" + YCBTClient.isSupportFunction(Constants.FunctionConstant.ISHASBLOOD)
                    + " spo2=" + YCBTClient.isSupportFunction(Constants.FunctionConstant.ISHASBLOODOXYGEN)
                    + " temp=" + YCBTClient.isSupportFunction(Constants.FunctionConstant.ISHASTEMP)
                    + "\nHRV/压力：\n"
                    + "hrvHistory=" + YCBTClient.isSupportFunction(Constants.FunctionConstant.ISHASHRV)
                    + " hrvMeasure=" + YCBTClient.isSupportFunction(Constants.FunctionConstant.IS_HAS_HRV_MEASUREMENT)
                    + " mfHrv=" + YCBTClient.isSupportFunction(Constants.FunctionConstant.IS_HAS_MF_HRV)
                    + "\npressure=" + YCBTClient.isSupportFunction(Constants.FunctionConstant.IS_HAS_PRESSURE)
                    + " pressureMeasure=" + YCBTClient.isSupportFunction(Constants.FunctionConstant.IS_HAS_PRESSURE_MEASUREMENT)
                    + " emotionPressure=" + YCBTClient.isSupportFunction(Constants.FunctionConstant.IS_HAS_HENGAI_EMOTION_PRESSURE)
                    + "\nECG：ecg=" + YCBTClient.isSupportFunction(Constants.FunctionConstant.ISHASECGREALUPLOAD)
                    + " ecgDiag=" + YCBTClient.isSupportFunction(Constants.FunctionConstant.ISHASECGDIAGNOSIS);
        } catch (Throwable e) {
            return "读取能力位失败：" + e.getMessage();
        }
    }

    private void setStatus(String text) {
        if (status != null) status.setText(text);
    }

    @Override
    protected void onDestroy() {
        handler.removeCallbacksAndMessages(null);
        RingAutoSync.setRingPageVisible(false);
        if (connected) {
            try {
                YCBTClient.disconnectBle();
            } catch (Throwable ignored) {
            }
        }
        super.onDestroy();
    }
}

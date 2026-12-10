import io

# 1. YuchengRingActivity: add standard BLE scan merge + auto scan
p = r'D:\DSH\zhongyi\hardware\android\app\src\main\java\com\lingdong\kangyang\voice\YuchengRingActivity.java'
s = io.open(p, encoding='utf-8').read()

s = s.replace('package com.lingdong.kangyang.voice;\n\nimport android.Manifest;',
'''package com.lingdong.kangyang.voice;

import android.Manifest;
import android.bluetooth.BluetoothAdapter;
import android.bluetooth.BluetoothManager;
import android.bluetooth.le.BluetoothLeScanner;
import android.bluetooth.le.ScanCallback;
import android.bluetooth.le.ScanResult;
import android.bluetooth.le.ScanSettings;
import android.content.Context;
import android.os.Handler;
import android.os.Looper;''', 1)

s = s.replace('''    private final Set<String> seen = new HashSet<>();''','''    private final Set<String> seen = new HashSet<>();
    private final Handler scanHandler = new Handler(Looper.getMainLooper());
    private BluetoothLeScanner standardScanner;
    private ScanCallback standardCallback;
    private boolean autoScan;''', 1)

s = s.replace('''        YCBTClient.registerBleStateChange(connectResponse);
        requestBlePermissions();''','''        YCBTClient.registerBleStateChange(connectResponse);
        autoScan = getIntent().getBooleanExtra("auto_scan", false);
        requestBlePermissions();
        if (hasBlePermission() && autoScan) {
            scanHandler.postDelayed(this::startScan, 400);
        }''', 1)

# Extend connect response for unsupported protocol
s = s.replace('''        if (code == Constants.BLEState.ReadWriteOK) {
            status.setText(R.string.yc_connected);
        } else if (code == Constants.BLEState.Disconnect) {
            status.setText(R.string.yc_disconnected);
        }''','''        if (code == Constants.BLEState.ReadWriteOK) {
            status.setText(R.string.yc_connected);
        } else if (code == Constants.BLEState.Disconnect) {
            status.setText(R.string.yc_disconnected);
        } else {
            status.setText(getString(R.string.yc_connect_failed) + " (" + code + ")");
        }''', 1)

# Add standard scan to startScan
s = s.replace('''        try {
            YCBTClient.startScanBle(new BleScanResponse() {
                @Override
                public void onScanResponse(int i, ScanDeviceBean bean) {
                    if (bean == null || bean.getDeviceMac() == null || !seen.add(bean.getDeviceMac())) return;
                    runOnUiThread(() -> addDevice(bean));
                }
            }, 8);
        } catch (Throwable e) {
            status.setText(getString(R.string.yc_scan_failed) + e.getMessage());
        }''','''        try {
            YCBTClient.startScanBle(new BleScanResponse() {
                @Override
                public void onScanResponse(int i, ScanDeviceBean bean) {
                    if (bean == null || bean.getDeviceMac() == null || !seen.add(bean.getDeviceMac())) return;
                    runOnUiThread(() -> addDevice(bean));
                }
            }, 8);
        } catch (Throwable e) {
            status.setText(getString(R.string.yc_scan_failed) + e.getMessage());
        }
        startStandardScan();''', 1)

# Add methods before hasBlePermission
s = s.replace('''    private boolean hasBlePermission() {''','''    /** 标准 BLE 扫描：弥合厂商 SDK 只返回自家设备的问题，让 IZ18/LZ18 等也能出现在同一列表。 */
    private void startStandardScan() {
        try {
            BluetoothManager manager = (BluetoothManager) getSystemService(Context.BLUETOOTH_SERVICE);
            BluetoothAdapter adapter = manager == null ? null : manager.getAdapter();
            if (adapter == null || !adapter.isEnabled()) return;
            standardScanner = adapter.getBluetoothLeScanner();
            if (standardScanner == null) return;
            standardCallback = new ScanCallback() {
                @Override
                public void onScanResult(int callbackType, ScanResult result) {
                    if (result == null || result.getDevice() == null) return;
                    String mac = result.getDevice().getAddress();
                    String name = result.getDevice().getName();
                    if (mac == null || !seen.add(mac)) return;
                    ScanDeviceBean bean = new ScanDeviceBean();
                    bean.setDeviceMac(mac);
                    bean.setDeviceName(name == null || name.isEmpty()
                            ? getString(R.string.yc_not_named) + " (" + getString(R.string.yc_standard_ble) + ")"
                            : name);
                    bean.setDeviceRssi(result.getRssi());
                    bean.device = result.getDevice();
                    runOnUiThread(() -> addDevice(bean));
                }
            };
            ScanSettings settings = new ScanSettings.Builder()
                    .setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY)
                    .build();
            standardScanner.startScan(null, settings, standardCallback);
            scanHandler.postDelayed(this::stopStandardScan, 9000);
        } catch (Throwable ignored) {
        }
    }

    private void stopStandardScan() {
        try {
            if (standardScanner != null && standardCallback != null) {
                standardScanner.stopScan(standardCallback);
            }
        } catch (Throwable ignored) {
        }
        standardScanner = null;
        standardCallback = null;
    }

    @Override
    public void onRequestPermissionsResult(int requestCode, @androidx.annotation.NonNull String[] permissions,
                                           @androidx.annotation.NonNull int[] grantResults) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults);
        if (requestCode == 1201 && autoScan && hasBlePermission()) {
            scanHandler.postDelayed(this::startScan, 400);
        }
    }

    private boolean hasBlePermission() {''', 1)

s = s.replace('''        try {
            YCBTClient.stopScanBle();
            YCBTClient.unRegisterBleStateChange(connectResponse);
        } catch (Throwable ignored) {
        }''','''        try {
            YCBTClient.stopScanBle();
            YCBTClient.unRegisterBleStateChange(connectResponse);
        } catch (Throwable ignored) {
        }
        stopStandardScan();
        scanHandler.removeCallbacksAndMessages(null);''', 1)

io.open(p, 'w', encoding='utf-8', newline='').write(s)

# 2. Prompt auto-scan
p = r'D:\DSH\zhongyi\hardware\android\app\src\main\java\com\lingdong\kangyang\voice\RingConnectPrompt.java'
s = io.open(p, encoding='utf-8').read()
s = s.replace('activity.startActivity(new Intent(activity, YuchengRingActivity.class));',
              'activity.startActivity(new Intent(activity, YuchengRingActivity.class).putExtra("auto_scan", true));', 1)
io.open(p, 'w', encoding='utf-8', newline='').write(s)

# 3. DevicesActivity false connected -> bound
p = r'D:\DSH\zhongyi\hardware\android\app\src\main\java\com\lingdong\kangyang\voice\DevicesActivity.java'
s = io.open(p, encoding='utf-8').read()
s = s.replace('if ("active".equals(status)) return chip("已连接", R.color.care_green, R.color.care_mint);',
              'if ("active".equals(status)) return chip("已绑定", R.color.care_green, R.color.care_mint);', 1)
s = s.replace('+ " · 来自已连接设备");', '+ " · 来自已绑定/同步设备");', 1)
s = s.replace('配对成功后设备状态变为「已连接」。', '配对成功后设备状态变为「已绑定」，并不代表当前蓝牙在线。', 1)
io.open(p, 'w', encoding='utf-8', newline='').write(s)

# strings
p = r'D:\DSH\zhongyi\hardware\android\app\src\main\res\values\strings.xml'
s = io.open(p, encoding='utf-8').read()
add = '    <string name="yc_connect_failed">连接失败</string>\n    <string name="yc_standard_ble">标准BLE</string>\n'
if 'name="yc_connect_failed"' not in s:
    s = s.replace('</resources>', add + '</resources>', 1)
io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('ring scan merge + status fix')

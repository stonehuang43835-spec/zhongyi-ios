import io

p = r'D:\DSH\zhongyi\hardware\android\app\src\main\java\com\lingdong\kangyang\voice\YuchengRingActivity.java'
s = io.open(p, encoding='utf-8').read()

# imports
s = s.replace('''import com.yucheng.ycbtsdk.Constants;''','''import com.inuker.bluetooth.library.Code;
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
import com.veepoo.protocol.model.datas.DeviceFunctionPackage1;
import com.veepoo.protocol.model.datas.DeviceFunctionPackage2;
import com.veepoo.protocol.model.datas.DeviceFunctionPackage3;
import com.veepoo.protocol.model.datas.DeviceFunctionPackage4;
import com.veepoo.protocol.model.datas.DeviceFunctionPackage5;
import com.veepoo.protocol.model.datas.FunctionDeviceSupportData;
import com.veepoo.protocol.model.datas.FunctionSocailMsgData;
import com.veepoo.protocol.model.datas.PwdData;

import com.yucheng.ycbtsdk.Constants;''', 1)

# fields
s = s.replace('''    private boolean autoScan;''','''    private boolean autoScan;
    private final Set<String> veepooMacs = new HashSet<>();
    private VPOperateManager veepoo;
    private boolean veepooScanning;''', 1)

# init manager and scan
s = s.replace('''        autoScan = getIntent().getBooleanExtra("auto_scan", false);
        requestBlePermissions();''','''        autoScan = getIntent().getBooleanExtra("auto_scan", false);
        try {
            veepoo = VPOperateManager.getInstance();
            veepoo.init(getApplicationContext());
        } catch (Throwable ignored) {
            veepoo = null;
        }
        requestBlePermissions();''', 1)

# start veepoo scan after standard
s = s.replace('        startStandardScan();','        startStandardScan();\n        startVeepooScan();', 1)

# add methods before standard scan
s = s.replace('''    /** 标准 BLE 扫描：弥合厂商 SDK 只返回自家设备的问题，让 IZ18/LZ18 等也能出现在同一列表。 */''','''    /** 威波（HBand/Veepoo）扫描：IZ18 使用该协议，成功连接后走密码校验。 */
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

    private void connectVeepoo(String mac) {
        if (veepoo == null) return;
        status.setText(R.string.yc_connecting);
        veepoo.connectDevice(mac, new IConnectResponse() {
            @Override public void connectState(int code, BleGattProfile profile, boolean isOadModel) {
                if (code == Code.REQUEST_SUCCESS) {
                    runOnUiThread(() -> status.setText("已连接，正在校验密码…"));
                } else {
                    runOnUiThread(() -> status.setText("连接失败（Veepoo " + code + "）"));
                }
            }
        }, new INotifyResponse() {
            @Override public void notifyState(int state) {
                if (state == Code.REQUEST_SUCCESS) {
                    confirmVeepooPassword();
                } else {
                    runOnUiThread(() -> status.setText("通知开启失败，无法校验密码"));
                }
            }
        });
    }

    private void confirmVeepooPassword() {
        if (veepoo == null) return;
        final IPwdDataListener pwdListener = new IPwdDataListener() {
            @Override public void onPwdDataChange(PwdData pwdData) {
                runOnUiThread(() -> status.setText(getString(R.string.yc_connected) + "（Veepoo）"));
            }
            @Override public void onConnectionConfirmTimeout() {
                runOnUiThread(() -> status.setText("密码校验超时，请重试"));
            }
        };
        final IDeviceFuctionDataListener functionListener = new IDeviceFuctionDataListener() {
            @Override public void onFunctionSupportDataChange(FunctionDeviceSupportData data) { }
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
            @Override public void onResponse(int code) { }
        };
        try {
            veepoo.confirmDevicePwd(writeResponse, pwdListener, functionListener, socialListener, "0000", true);
            status.setText("正在校验密码（默认 0000）…");
        } catch (Throwable e) {
            status.setText("密码校验失败：" + e.getMessage());
        }
    }

    /** 标准 BLE 扫描：弥合厂商 SDK 只返回自家设备的问题，让 IZ18/LZ18 等也能出现在同一列表。 */''', 1)

# connect routing in addDevice
s = s.replace('''        button.setOnClickListener(v -> {
            YCBTClient.stopScanBle();
            status.setText(R.string.yc_connecting);
            YCBTClient.connectBle(bean.getDeviceMac(), connectResponse);
        });''','''        button.setOnClickListener(v -> {
            YCBTClient.stopScanBle();
            stopStandardScan();
            status.setText(R.string.yc_connecting);
            if (veepooMacs.contains(bean.getDeviceMac())) {
                connectVeepoo(bean.getDeviceMac());
            } else {
                YCBTClient.connectBle(bean.getDeviceMac(), connectResponse);
            }
        });''', 1)

# stop veepoo scan on destroy
s = s.replace('''        stopStandardScan();
        scanHandler.removeCallbacksAndMessages(null);''','''        stopStandardScan();
        if (veepoo != null && veepooScanning) {
            try { veepoo.stopScanDevice(); } catch (Throwable ignored) { }
        }
        scanHandler.removeCallbacksAndMessages(null);''', 1)

io.open(p, 'w', encoding='utf-8', newline='').write(s)

# init in Application
p = r'D:\DSH\zhongyi\hardware\android\app\src\main\java\com\lingdong\kangyang\voice\LingdongApp.java'
s = io.open(p, encoding='utf-8').read()
if 'VPOperateManager' not in s:
    s = s.replace('import com.yucheng.ycbtsdk.YCBTClient;', 'import com.yucheng.ycbtsdk.YCBTClient;\nimport com.veepoo.protocol.VPOperateManager;', 1)
    s = s.replace('''        try {
            YCBTClient.initClient(this, true, false);''','''        try {
            VPOperateManager.getInstance().init(this);
        } catch (Throwable ignored) {
            // Veepoo SDK 初始化失败不阻塞应用启动
        }
        try {
            YCBTClient.initClient(this, true, false);''', 1)
io.open(p, 'w', encoding='utf-8', newline='').write(s)

print('veepoo activity integration')

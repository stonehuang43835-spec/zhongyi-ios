import io

p = r'D:\DSH\zhongyi\hardware\android\app\src\main\java\com\lingdong\kangyang\voice\YuchengRingActivity.java'
s = io.open(p, encoding='utf-8').read()

# Remove Yucheng SDK scan from startScan (keep standard + optional Veepoo) to avoid scanner conflicts
old = '''        try {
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
        startStandardScan();
        startVeepooScan();'''
new = '''        // 标准 BLE 扫描是主扫描：与 DevicesActivity 已验证的扫描方式一致。
        // 玉成/Veepoo SDK 不再同时抢占 scanner，避免 IZ18 被漏扫。
        startStandardScan();'''
assert old in s
s = s.replace(old, new, 1)

# standard scan: default startScan, extend duration, add bonded devices
old = '''            standardScanner = adapter.getBluetoothLeScanner();
            if (standardScanner == null) return;
            standardCallback = new ScanCallback() {'''
new = '''            standardScanner = adapter.getBluetoothLeScanner();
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
            standardCallback = new ScanCallback() {'''
assert old in s
s = s.replace(old, new, 1)

s = s.replace('''            ScanSettings settings = new ScanSettings.Builder()
                    .setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY)
                    .build();
            standardScanner.startScan(null, settings, standardCallback);
            scanHandler.postDelayed(this::stopStandardScan, 9000);''','''            standardScanner.startScan(standardCallback);
            scanHandler.postDelayed(this::stopStandardScan, 13000);''', 1)

io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('standard scan primary')

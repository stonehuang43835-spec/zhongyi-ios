import io

p = r'D:\DSH\zhongyi\hardware\android\app\src\main\java\com\lingdong\kangyang\voice\YuchengRingActivity.java'
s = io.open(p, encoding='utf-8').read()

# Replace standard callback body to use scanRecord name + batch + fail
old = '''            standardCallback = new ScanCallback() {
                @Override
                public void onScanResult(int callbackType, ScanResult result) {
                    if (result == null || result.getDevice() == null) return;
                    String mac = result.getDevice().getAddress();
                    String name = result.getDevice().getName();
                    if (mac == null || !seen.add(mac)) return;
                    // 未命名标准 BLE 或名称匹配 IZ18/LZ18 时优先走 Veepoo 协议
                    String upperName = name == null ? "" : name.toUpperCase();
                    if (name == null || name.isEmpty() || upperName.contains("IZ18")
                            || upperName.contains("LZ18") || upperName.contains("VEEPOO")) {
                        veepooMacs.add(mac);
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
            };'''
new = '''            standardCallback = new ScanCallback() {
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
            };'''
assert old in s
s = s.replace(old, new, 1)

# Insert helper before stopStandardScan
marker = '''    private void stopStandardScan() {'''
helper = '''    private void handleStandardResult(ScanResult result) {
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
        String upperName = name == null ? "" : name.toUpperCase();
        if (name == null || name.isEmpty() || upperName.contains("IZ18")
                || upperName.contains("LZ18") || upperName.contains("VEEPOO")) {
            veepooMacs.add(mac);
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

'''
assert marker in s
s = s.replace(marker, helper + marker, 1)

io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('scan record name + batch')

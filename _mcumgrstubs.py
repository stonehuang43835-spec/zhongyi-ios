import io, os

base = r'D:\DSH\zhongyi\hardware\android\app\src\main\java\io\runtime\mcumgr'
files = {
    'McuMgrTransport.java': '''package io.runtime.mcumgr;

/** Minimal stub: Veepoo only needs this class to exist when initializing its optional Nordic OTA manager. */
public class McuMgrTransport {
}
''',
    'dfu/FirmwareUpgradeCallback.java': '''package io.runtime.mcumgr.dfu;

public class FirmwareUpgradeCallback {
}
''',
    'ble/McuMgrBleTransport.java': '''package io.runtime.mcumgr.ble;

import android.bluetooth.BluetoothDevice;
import android.content.Context;

import io.runtime.mcumgr.McuMgrTransport;

public class McuMgrBleTransport extends McuMgrTransport {
    public McuMgrBleTransport(Context context, BluetoothDevice device) { }
    public void release() { }
    public void setInitialMtu(int mtu) { }
    public void requestConnPriority(int priority) { }
}
''',
    'dfu/mcuboot/FirmwareUpgradeManager.java': '''package io.runtime.mcumgr.dfu.mcuboot;

import io.runtime.mcumgr.McuMgrTransport;
import io.runtime.mcumgr.dfu.FirmwareUpgradeCallback;

public class FirmwareUpgradeManager {
    public FirmwareUpgradeManager(McuMgrTransport transport, FirmwareUpgradeCallback callback) { }
    public static class Mode { }
    public static class Settings {
        public static class Builder {
            public Builder setEraseAppSettings(boolean value) { return this; }
            public Builder setEstimatedSwapTime(int value) { return this; }
            public Builder setWindowCapacity(int value) { return this; }
            public Builder setMemoryAlignment(int value) { return this; }
            public Settings build() { return new Settings(); }
        }
    }
    public void setMode(Mode mode) { }
    public void start(Object imageSet, Settings settings) { }
}
''',
}
for rel, content in files.items():
    p = os.path.join(base, rel)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    io.open(p, 'w', encoding='utf-8', newline='').write(content)
print('mcumgr stubs')

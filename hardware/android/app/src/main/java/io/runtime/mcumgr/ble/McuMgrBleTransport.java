package io.runtime.mcumgr.ble;

import android.bluetooth.BluetoothDevice;
import android.content.Context;

import io.runtime.mcumgr.McuMgrTransport;

/**
 * Minimal binary-compatibility stub of mcumgr-android's {@code McuMgrBleTransport}.
 *
 * <p>Veepoo's {@code com.veepoo.protocol.nordic.McuMgrOtaManager.init(Context, BluetoothDevice)}
 * instantiates this class unconditionally on every BLE connect callback and stores it in a field.
 * We never start an actual Nordic OTA/DFU with it, so the constructor and the few referenced
 * methods are intentionally no-ops. The class shape (implements McuMgrTransport, exact method
 * descriptors) matches the real library to keep the AAR binaries linkable.</p>
 */
public class McuMgrBleTransport implements McuMgrTransport {
    public McuMgrBleTransport(Context context, BluetoothDevice device) { }

    public void release() { }

    public void setInitialMtu(int mtu) { }

    public void requestConnPriority(int priority) { }
}

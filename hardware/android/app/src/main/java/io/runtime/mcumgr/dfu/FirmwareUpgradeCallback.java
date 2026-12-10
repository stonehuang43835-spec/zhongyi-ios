package io.runtime.mcumgr.dfu;

import io.runtime.mcumgr.exception.McuMgrException;

/**
 * Minimal binary-compatibility stub of mcumgr-android's {@code FirmwareUpgradeCallback}.
 *
 * <p>IMPORTANT: the real type is an <b>interface</b>. Veepoo's
 * {@code com.veepoo.protocol.nordic.McuMgrOtaManager$vp_a} declares
 * {@code implements io.runtime.mcumgr.dfu.FirmwareUpgradeCallback}; declaring it as a class here
 * makes ART throw {@link IncompatibleClassChangeError} on the first BLE connect callback
 * ({@code VPOperateManager$vp_bd.onConnectStatusChanged -> McuMgrOtaManager.init}).</p>
 *
 * <p>Method list mirrors the public overrides found in the R8-obfuscated Veepoo class (the
 * State-carrying callbacks are erased to {@link Object} in that class, so the same descriptors are
 * used here). Nothing in our app ever starts a firmware upgrade, so these are never invoked.</p>
 */
public interface FirmwareUpgradeCallback {
    void onUpgradeStarted(FirmwareUpgradeController controller);

    void onStateChanged(Object oldState, Object newState);

    void onUpgradeFailed(Object state, McuMgrException error);

    void onUpgradeCanceled(Object state);

    void onUpgradeCompleted();

    void onUploadProgressChanged(int current, int total, long timestamp);
}

package io.runtime.mcumgr.dfu.mcuboot;

import io.runtime.mcumgr.McuMgrTransport;
import io.runtime.mcumgr.dfu.FirmwareUpgradeCallback;
import io.runtime.mcumgr.dfu.mcuboot.model.ImageSet;

/**
 * Minimal binary-compatibility stub of mcumgr-android's {@code FirmwareUpgradeManager}.
 *
 * <p>Veepoo's {@code McuMgrOtaManager.init()} creates one instance with
 * {@code new FirmwareUpgradeManager(McuMgrBleTransport, FirmwareUpgradeCallback)} inside the BLE
 * connect callback. The real class is the entry point of a Nordic OTA/DFU session; our app never
 * starts an upgrade, so every method here is a no-op. Nested types must exist because the
 * R8-obfuscated Veepoo classes reference them in descriptors / field accesses:</p>
 *
 * <ul>
 *   <li>{@code McuMgrOtaManager.<init>}: {@code <init>(McuMgrTransport, FirmwareUpgradeCallback)V}</li>
 *   <li>{@code McuMgrOtaManager.upgrade()}: {@code setMode(Mode)}, {@code start(ImageSet, Settings)}</li>
 *   <li>{@code VPOperateManager$vp_aa}: {@code getstatic Mode.CONFIRM_ONLY}</li>
 *   <li>{@code Settings$Builder}: {@code setEraseAppSettings(Z)}, {@code setEstimatedSwapTime(I)},
 *       {@code setWindowCapacity(I)}, {@code setMemoryAlignment(I)}, {@code build()}</li>
 *   <li>{@code State}: only used as a reference type in callbacks / checkcast</li>
 * </ul>
 */
public class FirmwareUpgradeManager {

    public FirmwareUpgradeManager(McuMgrTransport transport, FirmwareUpgradeCallback callback) {
    }

    public void setMode(Mode mode) {
    }

    public void start(ImageSet imageSet, Settings settings) {
    }

    /** Stub of the real upgrade-mode enum; Veepoo reads {@link #CONFIRM_ONLY}. */
    public static class Mode {
        public static final Mode CONFIRM_ONLY = new Mode();
        public static final Mode TEST_ONLY = new Mode();
        public static final Mode TEST_AND_CONFIRM = new Mode();
    }

    /** Stub of the real upgrade state type; only passed around as a reference by Veepoo. */
    public static class State {
    }

    /** Stub of the real upgrade settings. */
    public static class Settings {
        public static class Builder {
            public Builder setEraseAppSettings(boolean value) {
                return this;
            }

            public Builder setEstimatedSwapTime(int value) {
                return this;
            }

            public Builder setWindowCapacity(int value) {
                return this;
            }

            public Builder setMemoryAlignment(int value) {
                return this;
            }

            public Settings build() {
                return new Settings();
            }
        }
    }
}

package io.runtime.mcumgr.dfu.mcuboot.model;

/**
 * Minimal binary-compatibility stub of mcumgr-android's {@code ImageSet}.
 *
 * <p>Referenced by {@code McuMgrOtaManager.upgrade()} and {@code com.veepoo.protocol.util.ZipPackage}.
 * Only reached when an actual firmware upgrade is started (never in our app); the members exist so
 * the Veepoo AAR verifies/links.</p>
 */
public class ImageSet {
    public ImageSet() {
    }

    public ImageSet add(byte[] image) {
        return this;
    }

    public ImageSet add(TargetImage image) {
        return this;
    }

    public ImageSet set(java.util.List<java.lang.Object> images) {
        return this;
    }
}

package io.runtime.mcumgr;

/**
 * Minimal binary-compatibility stub of the real mcumgr-android {@code McuMgrTransport}.
 *
 * <p>The Veepoo/HBandSDK protocol AAR references this type only as the first parameter of
 * {@code FirmwareUpgradeManager(McuMgrTransport, FirmwareUpgradeCallback)}. The real library
 * declares it as an interface, so we must keep it an interface to stay binary compatible
 * (otherwise any {@code implements McuMgrTransport} in the AAR would throw
 * {@link IncompatibleClassChangeError}).</p>
 */
public interface McuMgrTransport {
}

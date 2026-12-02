import Foundation

#if canImport(VeepooBleSDK)
import VeepooBleSDK

/// 单次续体保护：SDK 回调可能多次触发，避免重复 resume 崩溃。
private final class OnceFlag: @unchecked Sendable {
    private var fired = false
    func fire(_ action: () -> Void) {
        guard !fired else { return }
        fired = true
        action()
    }
}

/// Veepoo/HBand 官方 iOS SDK（`VeepooBleSDK` 2.2.X）的真机实现。
///
/// 与 Android 端同一套口径：
/// - 直接 SDK 扫描（不做系统蓝牙配对）；
/// - 连接后 SDK 自动下发默认密码 `0000`，以 `BleVerifyPasswordSuccess` 为就绪标志；
/// - 只上报真实读到的值，读不到就是 `nil`，不伪造。
@MainActor
final class VeepooWearableService: WearableService {
    private var scanned: [String: VPPeripheralModel] = [:]
    private var connected = false
    private var lastState: DeviceConnectState = .bleConnectFailed
    private var lastBattery: Int?
    private var lastHeartRate: Int?

    // MARK: - 扫描

    func scan(timeout: TimeInterval = 6) async throws -> [WearableDevice] {
        guard let manager = VPBleCentralManage.sharedBleManager() as? VPBleCentralManage else {
            throw WearableError.sdkUnavailable
        }
        scanned.removeAll()
        manager.veepooSDKStartScanDeviceAndReceiveScanningDevice { [weak self] model in
            let name = model.deviceName as String
            guard !name.isEmpty else { return }
            let key = model.deviceAddress as String
            Task { @MainActor in
                self?.scanned[key.isEmpty ? name : key] = model
            }
        }
        try? await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
        manager.veepooSDKStopScanDevice()
        return scanned.map { key, model in
            let name = model.deviceName as String
            return WearableDevice(id: key, name: name, profileId: Self.profileId(for: name))
        }
    }

    private static func profileId(for name: String) -> String {
        let lower = name.lowercased()
        if lower.contains("iz18") { return "veepoo_iz18" }
        if lower.contains("smart band") || lower.contains("c16") { return "veepoo_c16" }
        return "veepoo"
    }

    // MARK: - 连接

    func connect(_ device: WearableDevice) async throws {
        guard let model = scanned[device.id] else { throw WearableError.notConnected }
        guard let manager = VPBleCentralManage.sharedBleManager() as? VPBleCentralManage else {
            throw WearableError.sdkUnavailable
        }
        let flag = OnceFlag()
        let ok: Bool = await withCheckedContinuation { continuation in
            manager.veepooSDKConnectDevice(model) { [weak self] state in
                Task { @MainActor in
                    self?.lastState = state
                    switch state {
                    case .bleVerifyPasswordSuccess:
                        flag.fire { continuation.resume(returning: true) }
                    case .bleConnectFailed, .bleVerifyPasswordFailure, .blePoweredOff, .bleConnectTimeout:
                        flag.fire { continuation.resume(returning: false) }
                    default:
                        break
                    }
                }
            }
        }
        guard ok else { throw WearableError.notConnected }
        connected = true
    }

    // MARK: - 读取

    func readSnapshot() async throws -> WearableSnapshot {
        guard connected else { throw WearableError.notConnected }
        guard let peripheral = VPPeripheralBaseManage.shareVPPeripheralManager() as? VPPeripheralBaseManage else {
            throw WearableError.sdkUnavailable
        }
        lastBattery = await readBattery(peripheral)
        lastHeartRate = await readHeartRate(peripheral)
        return WearableSnapshot(
            battery: lastBattery,
            steps: nil,
            heartRate: lastHeartRate,
            measuredAt: Date()
        )
    }

    private func readBattery(_ peripheral: VPPeripheralBaseManage) async -> Int? {
        let flag = OnceFlag()
        return await withCheckedContinuation { continuation in
            peripheral.veepooSDKReadDeviceBatteryInfo { isPercent, _, value in
                flag.fire {
                    let percent = isPercent ? Int(value) : min(Int(value) * 25, 100)
                    continuation.resume(returning: percent)
                }
            }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                flag.fire { continuation.resume(returning: nil) }
            }
        }
    }

    private func readHeartRate(_ peripheral: VPPeripheralBaseManage) async -> Int? {
        let flag = OnceFlag()
        return await withCheckedContinuation { continuation in
            peripheral.veepooSDKTestHeartStart(true) { state, value in
                Task { @MainActor in
                    if state == .vpTestHeartStateTesting || state == .vpTestHeartStateOver {
                        if value > 0 {
                            flag.fire { continuation.resume(returning: Int(value)) }
                        }
                    } else if state == .vpTestHeartStateNotWear || state == .vpTestHeartStateDeviceBusy {
                        flag.fire { continuation.resume(returning: nil) }
                    }
                }
            }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 12_000_000_000)
                peripheral.veepooSDKTestHeartStart(false) { _, _ in }
                flag.fire { continuation.resume(returning: nil) }
            }
        }
    }

    func disconnect() async {
        (VPBleCentralManage.sharedBleManager() as? VPBleCentralManage)?.veepooSDKDisconnectDevice()
        connected = false
    }

    var stateDescription: String {
        switch lastState {
        case .bleVerifyPasswordSuccess: return "已连接（密码校验通过）"
        case .bleConnectSuccess: return "已连接，正在校验密码…"
        case .bleConnecting: return "连接中…"
        case .bleConnectTimeout: return "连接超时"
        case .bleVerifyPasswordFailure: return "密码校验失败"
        case .blePoweredOff: return "蓝牙未开启"
        default: return "未连接"
        }
    }
}
#endif

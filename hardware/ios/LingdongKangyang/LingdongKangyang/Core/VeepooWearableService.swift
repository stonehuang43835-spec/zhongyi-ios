import Foundation

#if canImport(VeepooBleSDK)
import VeepooBleSDK

/// 单次续体保护：SDK 回调可能多次触发，避免重复 resume 崩溃。
private final class OnceFlag: @unchecked Sendable {
    private var fired = false
    private let lock = NSLock()
    func fire(_ action: () -> Void) {
        lock.lock()
        if fired { lock.unlock(); return }
        fired = true
        lock.unlock()
        action()
    }
}

/// Veepoo/HBand 官方 iOS SDK（`VeepooBleSDK` 2.2.X）的真机实现。
///
/// - 直接 SDK 扫描（不做系统蓝牙配对）；
/// - 连接后 SDK 自动下发默认密码 `0000`，以「密码校验成功」为就绪标志；
/// - 只上报真实读到的值，读不到就是 `nil`，不伪造。
final class VeepooWearableService: WearableService {
    private var scanned: [String: VPPeripheralModel] = [:]
    private var connected = false
    private var connectedAddress = ""
    private var lastStateRaw = 0
    private var lastBattery: Int?
    private var lastHeartRate: Int?
    private let stateLock = NSLock()

    // MARK: - 扫描

    func scan() async throws -> [WearableDevice] {
        guard let manager = VPBleCentralManage.sharedBleManager() as? VPBleCentralManage else {
            throw WearableError.sdkUnavailable
        }
        scanned.removeAll()
        manager.veepooSDKStartScanDeviceAndReceiveScanningDevice { [weak self] model in
            guard let self, let device = model else { return }
            let name = device.deviceName as String
            guard !name.isEmpty else { return }
            let address = device.deviceAddress as String
            self.scanned[address.isEmpty ? name : address] = device
        }
        try? await Task.sleep(nanoseconds: 6_000_000_000)
        manager.veepooSDKStopScanDevice()
        return scanned.map { key, device in
            let name = device.deviceName as String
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
                guard let self else { return }
                // DeviceConnectState: 0 蓝牙未开 / 1 连接中 / 2 已连接 / 3 连接失败 /
                //                     4 密码校验成功 / 5 密码失败 / 6 超时 / 7 确认超时
                self.stateLock.lock()
                self.lastStateRaw = state.rawValue
                self.stateLock.unlock()
                switch state.rawValue {
                case 4:
                    flag.fire { continuation.resume(returning: true) }
                case 0, 3, 5, 6:
                    flag.fire { continuation.resume(returning: false) }
                default:
                    break
                }
            }
        }
        guard ok else { throw WearableError.notConnected }
        connected = true
        let address = model.deviceAddress as String
        connectedAddress = address.isEmpty ? device.id : address
    }

    // MARK: - 读取

    func readSnapshot() async throws -> WearableSnapshot {
        guard connected else { throw WearableError.notConnected }
        guard let peripheral = VPPeripheralBaseManage.shareVPPeripheralManager() as? VPPeripheralBaseManage else {
            throw WearableError.sdkUnavailable
        }
        lastBattery = await readBattery(peripheral)
        if let lastBattery { UserDefaults.standard.set(lastBattery, forKey: "wearable_battery_pct") }
        lastHeartRate = await readHeartRate(peripheral)
        let steps = await readSteps()
        return WearableSnapshot(
            battery: lastBattery,
            steps: steps,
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
            DispatchQueue.global().asyncAfter(deadline: .now() + 5) {
                flag.fire { continuation.resume(returning: nil) }
            }
        }
    }

    /// 读取当天步数（SDK 返回 Step/Dis/Cal 三个键，身高按设备默认 175 换算距离与卡路里）。
    private func readSteps() async -> Int? {
        guard !connectedAddress.isEmpty else { return nil }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let today = formatter.string(from: Date())
        let flag = OnceFlag()
        return await withCheckedContinuation { continuation in
            VPDataBaseOperation.veepooSDKGetStepData(
                withDate: today,
                andTableID: connectedAddress,
                changeUserStature: 175
            ) { dict in
                let info = dict ?? [:]
                let step = (info["Step"] as? NSNumber)?.intValue ?? (info["Step"] as? Int)
                flag.fire { continuation.resume(returning: step) }
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + 6) {
                flag.fire { continuation.resume(returning: nil) }
            }
        }
    }

    private func readHeartRate(_ peripheral: VPPeripheralBaseManage) async -> Int? {
        let flag = OnceFlag()
        return await withCheckedContinuation { continuation in
            peripheral.veepooSDKTestHeartStart(true) { state, value in
                // VPTestHeartState: 0 开始 / 1 检测中 / 2 未佩戴 / 3 设备忙 / 4 结束
                if state.rawValue == 1 || state.rawValue == 4 {
                    if value > 0 {
                        flag.fire { continuation.resume(returning: Int(value)) }
                    }
                } else if state.rawValue == 2 || state.rawValue == 3 {
                    flag.fire { continuation.resume(returning: nil) }
                }
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + 12) {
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
        stateLock.lock()
        let raw = lastStateRaw
        stateLock.unlock()
        switch raw {
        case 4: return "已连接（密码校验通过）"
        case 2: return "已连接，正在校验密码…"
        case 1: return "连接中…"
        case 6: return "连接超时"
        case 5: return "密码校验失败"
        case 0: return "蓝牙未开启"
        default: return "未连接"
        }
    }
}
#endif

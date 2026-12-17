import Foundation
import CoreBluetooth

/// 多 SDK 穿戴聚合：Veepoo（IZ18/C16 等）+ CoolWear K6。
/// 扫描同时问两个 SDK；连接按设备 profile 分派；读取由当前连接的服务完成。
final class WearableHub: WearableService {
    private let veepoo: WearableService
    /// `CoolWearWearableService` 只在 canImport(BluetoothLibrary) 时存在，
    /// 因此**声明处不能直接实例化**，必须在 init 内按条件编译赋值。
    private let coolwear: WearableService
    private let ute: WearableService

    /// 生理期读取闭包（真机时注入；模拟器无 BLE SDK 时为 nil）。
    /// 用闭包是为了让 `readDeviceFemale` 的签名不引用条件编译类型。
    private var femaleReader: (() async -> DeviceFemaleReadResult)?

    init() {
        #if canImport(VeepooBleSDK) && !targetEnvironment(simulator)
        veepoo = VeepooWearableService()
        #else
        veepoo = UnavailableWearableService()
        #endif
        #if canImport(BluetoothLibrary) && !targetEnvironment(simulator)
        coolwear = CoolWearWearableService()
        #else
        coolwear = UnavailableWearableService()
        #endif
        #if canImport(UTESmartBandApi) && !targetEnvironment(simulator)
        ute = UteWearableService()
        #else
        ute = UnavailableWearableService()
        #endif
        #if canImport(VeepooBleSDK) && !targetEnvironment(simulator)
        // 真机：把 Veepoo 的读取能力包成闭包（类型只在真机存在）
        if let v = veepoo as? VeepooWearableService {
            femaleReader = { await v.readDeviceFemale() }
        }
        #endif
    }
    private var active: WearableService?

    var isConnected: Bool {
        veepoo.isConnected || coolwear.isConnected || ute.isConnected
    }

    private func service(for device: WearableDevice) -> WearableService {
        if device.profileId.hasPrefix("ute") { return ute }
        return device.profileId.hasPrefix("coolwear") ? coolwear : veepoo
    }

    func scan() async throws -> [WearableDevice] {
        switch CBManager.authorization {
        case .denied, .restricted:
            throw WearableError.bluetoothDenied
        default:
            break
        }
        async let veepooDevices = try? veepoo.scan()
        async let coolwearDevices = try? coolwear.scan()
        async let uteDevices = try? ute.scan()
        let (v, c, u) = await (veepooDevices, coolwearDevices, uteDevices)
        let combined = (v ?? []) + (c ?? []) + (u ?? [])
        if combined.isEmpty {
            if CBManager.authorization == .notDetermined { throw WearableError.bluetoothDenied }
        }
        return combined.sorted { $0.name.localizedCompare($1.name) == .orderedAscending }
    }

    func connect(_ device: WearableDevice) async throws {
        active = service(for: device)
        try await active?.connect(device)
    }

    /// 按 MAC 连接（对齐 Android `connectDeviceByMac`）。
    ///
    /// <p>MAC 规范化后按前缀/缓存判定走哪家 SDK：`coolwear` 走 K6，其余先给 Veepoo；
    /// Veepoo 找不到该 MAC 时再退到 CoolWear 试一次，避免把 K6 的 MAC 送进错 SDK。</p>
    func connect(mac: String, nameHint: String) async throws {
        let normalized = WearableMac.normalize(mac)
        guard !normalized.isEmpty else { throw WearableError.notConnected }
        do {
            try await veepoo.connect(mac: normalized, nameHint: nameHint)
            active = veepoo
        } catch {
            do {
                try await coolwear.connect(mac: normalized, nameHint: nameHint)
                active = coolwear
            } catch {
                try await ute.connect(mac: normalized, nameHint: nameHint)
                active = ute
            }
        }
    }

    func readSnapshot() async throws -> WearableSnapshot {
        guard let active else { throw WearableError.notConnected }
        return try await active.readSnapshot()
    }

    /// 2026-12-13（REC-018）：连接后校验设备当前密码，交由实际连接的服务处理。
    func verifyPassword(_ password: String) async -> Bool {
        if let active { return await active.verifyPassword(password) }
        return await veepoo.verifyPassword(password)
    }

    /// 主动实测血压：交给当前连接的服务（K6 无此能力，返回 nil）。
    func measureBloodPressure() async throws -> (systolic: Int, diastolic: Int)? {
        guard let active else { throw WearableError.notConnected }
        return try await active.measureBloodPressure()
    }

    /// 主动实测体温：交给当前连接的服务（K6 无此能力，返回 nil）。
    func measureTemperature() async throws -> Double? {
        guard let active else { throw WearableError.notConnected }
        return try await active.measureTemperature()
    }

    func setPassword(_ password: String) async -> Bool {
        if let active { return await active.setPassword(password) }
        return await veepoo.setPassword(password)
    }

    /// 设置新密码，并显式提供设备**当前**密码用于建立会话（2026-12-13，REC-016 回合 4）。
    ///
    /// <p>SDK 的同步密码分两步：先用当前密码校验（type 0）建立会话，再写入新密码（type 1）。
    /// 直接写会被设备回 CHECK_FAIL → SETTING_FAIL。当前密码由调用方（UI，MainActor）
    /// 从 `DevicePasswordStore` 取出后传入，避免 actor 隔离问题。</p>
    func setPassword(_ password: String, currentPassword: String) async -> Bool {
        // `VeepooWearableService` 只在 canImport(VeepooBleSDK) 时存在，
        // 类型转换必须放进条件编译，否则模拟器构建报 cannot find type。
        #if canImport(VeepooBleSDK) && !targetEnvironment(simulator)
        if let veepooService = veepoo as? VeepooWearableService {
            veepooService.currentPassword = currentPassword
        }
        #endif
        if let active { return await active.setPassword(password) }
        return await veepoo.setPassword(password)
    }

    func disconnect() async {
        await veepoo.disconnect()
        await coolwear.disconnect()
        await ute.disconnect()
        active = nil
    }

    /// 转发：读取设备生理期数据（仅 Veepoo 链路支持）。
    ///
    /// 2026-12-15（第 77 轮）：CI 报 `value of type 'WearableHub' has no member
    /// 'readDeviceFemale'` —— 因为 `VeepooWearableService` 整个类都在
    /// `#if canImport(VeepooBleSDK) && !targetEnvironment(simulator)` 内，模拟器构建时该类型不存在，
    /// 导致本方法无法编译、进而不存在。
    ///
    /// 改为用**闭包注入**：真机时 init 里赋值，模拟器时保持 nil。
    /// 方法签名不引用任何条件编译类型，任何配置下都可见。
    func readDeviceFemale() async -> DeviceFemaleReadResult {
        guard let reader = femaleReader else { return .sdkUnavailable }
        return await reader()
    }
}

enum BluetoothPermission {
    static var isDenied: Bool {
        CBManager.authorization == .denied || CBManager.authorization == .restricted
    }

}

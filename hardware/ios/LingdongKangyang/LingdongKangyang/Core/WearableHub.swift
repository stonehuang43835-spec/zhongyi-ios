import Foundation
import CoreBluetooth

/// 多 SDK 穿戴聚合：Veepoo（IZ18/C16 等）+ CoolWear K6。
/// 扫描同时问两个 SDK；连接按设备 profile 分派；读取由当前连接的服务完成。
final class WearableHub: WearableService {
    private let veepoo: WearableService
    /// `CoolWearWearableService` 只在 canImport(BluetoothLibrary) 时存在，
    /// 因此**声明处不能直接实例化**，必须在 init 内按条件编译赋值。
    private let coolwear: WearableService

    init() {
        #if canImport(VeepooBleSDK)
        veepoo = VeepooWearableService()
        #else
        veepoo = UnavailableWearableService()
        #endif
        #if canImport(BluetoothLibrary)
        coolwear = CoolWearWearableService()
        #else
        coolwear = UnavailableWearableService()
        #endif
    }
    private var active: WearableService?

    var isConnected: Bool {
        veepoo.isConnected || coolwear.isConnected
    }

    private func service(for device: WearableDevice) -> WearableService {
        device.profileId.hasPrefix("coolwear") ? coolwear : veepoo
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
        let (v, c) = await (veepooDevices, coolwearDevices)
        let combined = (v ?? []) + (c ?? [])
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
            try await coolwear.connect(mac: normalized, nameHint: nameHint)
            active = coolwear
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
        #if canImport(VeepooBleSDK)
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
        active = nil
    }
}

enum BluetoothPermission {
    static var isDenied: Bool {
        CBManager.authorization == .denied || CBManager.authorization == .restricted
    }

    /// 转发：读取设备生理期数据（仅 Veepoo 链路支持）。
    /// 其它 SDK 返回 `.sdkUnavailable`，由上层如实提示。
    func readDeviceFemale() async -> DeviceFemaleReadResult {
        #if canImport(VeepooBleSDK)
        if let v = veepoo as? VeepooWearableService {
            return await v.readDeviceFemale()
        }
        #endif
        return .sdkUnavailable
    }
}

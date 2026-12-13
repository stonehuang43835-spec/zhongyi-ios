import Foundation
import CoreBluetooth

/// 多 SDK 穿戴聚合：Veepoo（IZ18/C16 等）+ CoolWear K6。
/// 扫描同时问两个 SDK；连接按设备 profile 分派；读取由当前连接的服务完成。
final class WearableHub: WearableService {
    private let veepoo: WearableService
    private let coolwear: WearableService = CoolWearWearableService()

    init() {
        #if canImport(VeepooBleSDK)
        veepoo = VeepooWearableService()
        #else
        veepoo = UnavailableWearableService()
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

    func readSnapshot() async throws -> WearableSnapshot {
        guard let active else { throw WearableError.notConnected }
        return try await active.readSnapshot()
    }

    /// 2026-12-13（REC-018）：连接后校验设备当前密码，交由实际连接的服务处理。
    func verifyPassword(_ password: String) async -> Bool {
        if let active { return await active.verifyPassword(password) }
        return await veepoo.verifyPassword(password)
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
        if let veepooService = veepoo as? VeepooWearableService {
            veepooService.currentPassword = currentPassword
        }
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
}

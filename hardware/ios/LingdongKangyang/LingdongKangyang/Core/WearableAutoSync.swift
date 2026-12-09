import Foundation

/// iOS 端穿戴设备前台 5 分钟连接巡检。
///
/// 与 Android `RingAutoSync` 对齐：只对已保存/已连接过的设备重连，不主动扫描陌生设备；
/// 数据新鲜但连接已断时仍然重连。iOS 没有 Android 前台服务，本实现只在 App 活跃期间运行；
/// 真正后台 BLE 需要 CoreBluetooth state restoration / 后台模式，另行实现。
@MainActor
final class WearableAutoSync {
    static let shared = WearableAutoSync()

    let service: WearableService = WearableFactory.make()
    private var task: Task<Void, Never>?
    private let defaults = UserDefaults.standard
    private let deviceKey = "wearable_last_device"

    private init() {}

    func start() {
        guard task == nil else { return }
        task = Task { [weak self] in
            while !Task.isCancelled {
                await self?.tick()
                try? await Task.sleep(nanoseconds: 300_000_000_000) // 5 min
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }

    func noteConnected(_ device: WearableDevice) {
        defaults.set([
            "id": device.id,
            "name": device.name,
            "profileId": device.profileId,
        ], forKey: deviceKey)
    }

    func noteDisconnected() {
        defaults.removeObject(forKey: deviceKey)
    }

    private func savedDevice() -> WearableDevice? {
        guard let value = defaults.dictionary(forKey: deviceKey),
              let id = value["id"] as? String, !id.isEmpty,
              let name = value["name"] as? String,
              let profileId = value["profileId"] as? String else { return nil }
        return WearableDevice(id: id, name: name, profileId: profileId)
    }

    private func tick() async {
        guard !service.isConnected, let saved = savedDevice() else { return }
        do {
            let devices = try await service.scan()
            guard let match = devices.first(where: { $0.id == saved.id })
                    ?? devices.first(where: { $0.name == saved.name }) else { return }
            try await service.connect(match)
            if let snapshot = try? await service.readSnapshot() {
                _ = try? await WearableSyncService.shared.upload(snapshot: snapshot, device: match)
            }
        } catch {
            // 设备不在身边/蓝牙关闭：保留保存的设备，下一轮 5 分钟继续尝试。
        }
    }
}

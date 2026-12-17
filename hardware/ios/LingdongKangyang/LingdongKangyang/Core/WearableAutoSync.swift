import Foundation

/// iOS 端穿戴设备前台 2 分钟连接巡检。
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
                try? await Task.sleep(nanoseconds: 120_000_000_000) // 2 min（所有穿戴设备统一节拍）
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

    /// 最近一次连接的设备（供 ECG 等页面做「同步到健康档案」）。
    var lastDevice: WearableDevice? { savedDevice() }

    private func savedDevice() -> WearableDevice? {
        guard let value = defaults.dictionary(forKey: deviceKey),
              let id = value["id"] as? String, !id.isEmpty,
              let name = value["name"] as? String,
              let profileId = value["profileId"] as? String else { return nil }
        return WearableDevice(id: id, name: name, profileId: profileId)
    }

    private func tick() async {
        // 2026-12-14（WEAR-009）：原来的 `guard !service.isConnected ... else { return }`
        // 会在设备**保持连接**时整轮直接返回 —— 于是"5 分钟刷新"只对断连的设备生效，
        // 连着的时候永远不重读快照（前端数据停在首次连接那一刻）。
        // 与 Android RingAutoSync 对齐：已连接也要按 5 分钟周期重读并上报。
        guard let saved = savedDevice() else { return }

        if service.isConnected {
            // 已连接：直接读快照并上报，不重扫、不重连。
            if let snapshot = try? await service.readSnapshot() {
                _ = try? await WearableSyncService.shared.upload(snapshot: snapshot, device: saved)
            }
            return
        }

        do {
            let devices = try await service.scan()
            guard let match = devices.first(where: { $0.id == saved.id })
                    ?? devices.first(where: { $0.name == saved.name }) else { return }
            try await service.connect(match)
            if let snapshot = try? await service.readSnapshot() {
                _ = try? await WearableSyncService.shared.upload(snapshot: snapshot, device: match)
            }
        } catch {
            // 设备不在身边/蓝牙关闭：保留保存的设备，下一轮 2 分钟继续尝试。
        }
    }
}

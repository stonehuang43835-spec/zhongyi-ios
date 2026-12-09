import Foundation

/// 把 Veepoo 读取到的指标写入后端（对齐 Android `RingSyncManager` 的登录态上报链路）：
/// 1. `GET /api/v1/devices?member_id=&status=active` 找已绑定设备；
/// 2. 没有则 `POST /api/v1/devices` 建一台待配对设备（iOS 端不做免登录配对，直接用 Bearer 同步）；
/// 3. `POST /api/v1/devices/{id}/sync` 批量上报 metrics。
@MainActor
final class WearableSyncService {
    static let shared = WearableSyncService()

    private let defaults = UserDefaults.standard
    private var syncing = false

    private init() {}

    func upload(snapshot: WearableSnapshot, device: WearableDevice) async throws -> Int {
        guard !snapshot.metrics.isEmpty else { return 0 }
        guard !syncing else { return 0 }
        syncing = true
        defer { syncing = false }

        let session = SessionStore.shared
        guard let token = session.token, !token.isEmpty,
              let memberId = session.memberId, !memberId.isEmpty else {
            throw WearableError.noLogin
        }

        let deviceId = try await ensureBackendDevice(device, memberId: memberId, token: token, language: session.language)
        let body: [String: Any] = ["metrics": snapshot.metrics.map(\.body)]
        _ = try await APIClient.payload(
            "/api/v1/devices/\(deviceId)/sync",
            method: "POST",
            body: body,
            token: token,
            language: session.language
        )
        defaults.set(Date().timeIntervalSince1970, forKey: "wearable_last_sync_at")
        return snapshot.metrics.count
    }

    var lastSyncAt: Date? {
        let value = defaults.double(forKey: "wearable_last_sync_at")
        return value > 0 ? Date(timeIntervalSince1970: value) : nil
    }

    private func ensureBackendDevice(_ device: WearableDevice, memberId: String, token: String, language: String) async throws -> String {
        let cacheKey = "wearable_backend_device_id"
        if let cached = defaults.string(forKey: cacheKey), !cached.isEmpty {
            return cached
        }

        let list = APIClient.dict(try await APIClient.payload(
            "/api/v1/devices?member_id=\(memberId)&status=active&limit=20",
            token: token, language: language))
        for item in (list["items"] as? [[String: Any]]) ?? [] {
            let external = item.str("external_id") ?? ""
            let name = item.str("name") ?? ""
            if external == device.id || name == device.name, let id = item.str("id"), !id.isEmpty {
                defaults.set(id, forKey: cacheKey)
                return id
            }
        }

        let created = APIClient.dict(try await APIClient.payload(
            "/api/v1/devices",
            method: "POST",
            body: ["member_id": memberId, "name": device.name, "platform": "veepoo"],
            token: token, language: language))
        guard let id = created.str("id") ?? created.str("device_id"), !id.isEmpty else {
            throw WearableError.deviceBusy
        }
        defaults.set(id, forKey: cacheKey)
        return id
    }
}

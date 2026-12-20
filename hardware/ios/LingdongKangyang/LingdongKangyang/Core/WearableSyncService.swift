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

        // 2026-12-11 硬规则：一台穿戴设备只能绑定一台手机（与系统无关）。
        // 上报前必须校验归属，否则另一台手机（安卓/鸿蒙/iOS）可以先连上再写入别人账号。
        try await assertOwnership(device, memberId: memberId, token: token, language: session.language)

        // 2026-12-20：设备归属校验通过后，按 10 分钟窗口写入设备维度本地快照表；
        // 与后端上传解耦，上传失败时本地仍有最近一次读数。
        WearableLocalDb.shared.saveIfDue(memberId: memberId, deviceId: device.id, snapshot: snapshot)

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

    private func platform(for device: WearableDevice) -> String {
        if device.profileId == "apple_health" { return "apple_health" }
        if device.profileId.hasPrefix("coolwear") { return "coolwear" }
        if device.profileId.hasPrefix("ute") { return "ute" }
        return "veepoo"
    }

    private func ensureBackendDevice(_ device: WearableDevice, memberId: String, token: String, language: String) async throws -> String {
        let cacheKey = "wearable_backend_device_id_\(device.id)"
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
            body: {
                var body: [String: Any] = [
                    "member_id": memberId,
                    "name": device.name,
                    "platform": platform(for: device),
                    "external_id": device.id,
                ]
                if device.profileId == "ute_band" {
                    // 2026-12-20（WEAR-037）：Ute SDK 可返回其它 Ute 型号；登记时用真实广播名，
                    // 不得把所有 Ute 设备都写成 G69。
                    body["device_model"] = device.name
                    body["profile_id"] = "ute_band"
                }
                return body
            }(),
            token: token, language: language))
        guard let id = created.str("id") ?? created.str("device_id"), !id.isEmpty else {
            throw WearableError.deviceBusy
        }
        defaults.set(id, forKey: cacheKey)
        return id
    }

    // MARK: - 设备归属（2026-12-11 一设备一手机）

    private static let installPrefKey = "install_id"

    /// 本机安装标识（与 Android `InstallId`、鸿蒙 `RingSync.installId` 同语义）。
    /// 首次生成后持久化；卸载重装会重新生成，属于换机场景，需在原手机解绑。
    var installId: String {
        if let value = defaults.string(forKey: Self.installPrefKey), !value.isEmpty {
            return value
        }
        let value = "ios-" + UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        defaults.set(value, forKey: Self.installPrefKey)
        return value
    }

    /// 归属校验：bound_to_other / bound_to_other_phone 一律拒绝。
    private func assertOwnership(_ device: WearableDevice,
                                 memberId: String,
                                 token: String,
                                 language: String) async throws {
        var path = "/api/v1/devices/binding-status?external_id="
            + (device.id.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? device.id)
        path += "&member_id=" + (memberId.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? memberId)
        let install = installId
        path += "&install_id=" + (install.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? install)

        let payload = APIClient.dict(try await APIClient.payload(path, token: token, language: language))
        let status = payload.str("status") ?? ""
        if status == "bound_to_other" || status == "bound_to_other_phone" {
            let message = payload.str("message") ?? ""
            throw WearableError.boundToOther(
                message.isEmpty
                    ? "该设备已经绑定其他用户（另一台手机），请先在原手机的设备页解绑后再连接"
                    : message
            )
        }
    }
}

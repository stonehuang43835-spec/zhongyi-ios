import Foundation

/// 穿戴设备身份门面（2026-12-13，REC-029）。
///
/// 用户反馈「IZ18 怎么和玉成扯上关系了，每个穿戴设备，不要彼此混淆」。
/// 根因是历史实现用单值承载"当前设备"，多台设备（IZ18 / 玉成 YC / CoolWear K6）
/// 共用同一槽位，切换时互相覆盖身份。
///
/// **硬规则**：设备身份（平台 / 画像 / 名称）必须按 MAC 分槽存取，
/// 禁止再从全局单值推断"当前是哪台"。
@MainActor
final class DeviceIdentity {
    static let shared = DeviceIdentity()

    private let defaults = UserDefaults.standard
    private let prefix = "device_identity|"

    private init() {}

    private func key(_ mac: String, _ field: String) -> String {
        let m = mac.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return prefix + m + "|" + field
    }

    /// 保存一台设备的身份。platform: veepoo / yucheng / coolwear / unknown
    func save(mac: String, platform: String, profileId: String, name: String) {
        guard !mac.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        defaults.set(platform, forKey: key(mac, "platform"))
        defaults.set(profileId, forKey: key(mac, "profile_id"))
        defaults.set(name, forKey: key(mac, "name"))
    }

    func platform(mac: String) -> String {
        defaults.string(forKey: key(mac, "platform")) ?? ""
    }

    func profileId(mac: String) -> String {
        defaults.string(forKey: key(mac, "profile_id")) ?? ""
    }

    func name(mac: String) -> String {
        defaults.string(forKey: key(mac, "name")) ?? ""
    }

    /// 这台设备是否需要「设备密码」流程。
    ///
    /// 只有 Veepoo（IZ18/C16）有密码接口；玉成 YC / CoolWear K6 没有，
    /// 不能拿它们的校验失败当密码错误，否则用户永远连不上。
    func requiresPassword(mac: String) -> Bool {
        let p = platform(mac: mac)
        if p.isEmpty { return true }
        return p == "veepoo"
    }

    /// 解绑后清理身份。
    func clear(mac: String) {
        guard !mac.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        for field in ["platform", "profile_id", "name"] {
            defaults.removeObject(forKey: key(mac, field))
        }
        // 2026-12-13：解绑后同步移除「我的设备」条目，避免残留成幽灵设备
        // （Android REC-014：解绑后仍留在「我的设备」是真实事故）。
        defaults.removeObject(forKey: key(mac, "bound"))
        defaults.removeObject(forKey: key(mac, "bound_at"))
    }

    // MARK: - 「我的设备」列表（对齐 Android WearableDeviceList）

    /// 已绑定到云端的设备（只有绑过的才进「我的设备」）。
    ///
    /// <p>Android 用 `WearableDeviceList.isBound(record)` 判定；
    /// iOS 侧以 `bound=true` + 非空 `profile_id` 作为等价判据。</p>
    struct SavedDevice: Identifiable, Hashable {
        let mac: String
        let name: String
        let platform: String
        let profileId: String
        let boundAt: TimeInterval

        var id: String { mac }

        /// 画像展示名（对齐 Android `savedProfileLabel()`）。
        var profileLabel: String {
            switch profileId {
            case "veepoo_iz18": return "IZ18 智能戒指"
            case "veepoo_c16": return "C16 智能手环"
            case "yucheng_ring": return "玉成智能戒指"
            case "coolwear_k6": return "CoolWear K6 手环"
            default: return "智能穿戴设备"
            }
        }
    }

    /// 标记一台设备已绑定（云端 device_id 已建立）。
    func markBound(mac: String) {
        guard !mac.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        defaults.set(true, forKey: key(mac, "bound"))
        defaults.set(Date().timeIntervalSince1970, forKey: key(mac, "bound_at"))
    }

    func isBound(mac: String) -> Bool {
        defaults.bool(forKey: key(mac, "bound"))
    }

    /// 全部已绑定设备，按绑定时间倒序（最新在前，与 Android 一致）。
    func savedDevices() -> [SavedDevice] {
        var result: [SavedDevice] = []
        for (rawKey, value) in defaults.dictionaryRepresentation() {
            guard rawKey.hasPrefix(prefix), rawKey.hasSuffix("|bound") else { continue }
            guard let flag = value as? Bool, flag else { continue }
            let mac = rawKey
                .replacingOccurrences(of: prefix, with: "")
                .replacingOccurrences(of: "|bound", with: "")
            let profile = profileId(mac: mac)
            guard !profile.isEmpty else { continue }
            let title = name(mac: mac)
            result.append(SavedDevice(
                mac: mac,
                name: title.isEmpty ? "智能穿戴设备" : title,
                platform: platform(mac: mac),
                profileId: profile,
                boundAt: defaults.double(forKey: key(mac, "bound_at"))
            ))
        }
        return result.sorted { $0.boundAt > $1.boundAt }
    }
}

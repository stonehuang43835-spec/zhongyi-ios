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
    }
}

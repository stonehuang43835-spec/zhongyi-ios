import Foundation

/// 设备连接密码本地缓存（2026-12-11，P0 安全）。
///
/// 背景：Veepoo 类设备出厂密码固定 0000，任何 App 都能用 0000 连上已绑定设备。
/// 方案：首次绑定后强制用户设置 4 位新密码，通过
/// `veepooSDKSynchronousPasswordWithType:` 写入设备固件；本类缓存该密码，
/// 后端 `device_meta.device_pwd` 作为换机恢复来源。
///
/// 缓存按设备地址区分，换设备不会串用密码。
@MainActor
final class DevicePasswordStore {
    static let shared = DevicePasswordStore()

    /// 出厂默认密码；未改密码的设备用它连接。
    static let factoryPassword = "0000"

    private let defaults = UserDefaults.standard
    private let prefix = "device_pwd_"

    private init() {}

    private func key(_ address: String) -> String {
        prefix + address.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }

    /// 读取该设备密码；未设置返回出厂密码 0000（向后兼容）。
    func password(for address: String) -> String {
        let value = defaults.string(forKey: key(address)) ?? ""
        return value.count == 4 ? value : Self.factoryPassword
    }

    /// 是否已完成「非出厂密码」设置。
    func isConfigured(for address: String) -> Bool {
        let value = defaults.string(forKey: key(address)) ?? ""
        return value.count == 4 && value != Self.factoryPassword
    }

    func save(_ password: String, for address: String) {
        guard password.count == 4, password.allSatisfy({ $0.isNumber }) else { return }
        defaults.set(password, forKey: key(address))
    }

    func clear(for address: String) {
        defaults.removeObject(forKey: key(address))
    }

    /// 校验输入的 4 位密码；返回 nil 表示通过。
    static func validate(_ password: String) -> String? {
        guard password.count == 4, password.allSatisfy({ $0.isNumber }) else {
            return "密码必须是 4 位数字"
        }
        if password == factoryPassword {
            return "不能使用出厂密码 0000，请设置其他 4 位数字"
        }
        return nil
    }
}

import Foundation

struct WearableDevice: Identifiable, Hashable {
    let id: String
    let name: String
    let profileId: String

    var isBand: Bool {
        let lower = name.lowercased()
        return profileId == "veepoo_c16" || lower.contains("c16") || lower.contains("smart band")
    }
}

enum WearableError: LocalizedError {
    case sdkUnavailable
    case notConnected
    case deviceBusy
    case noLogin
    case bluetoothDenied
    /// 2026-12-11 硬规则：一台穿戴设备只能绑定一台手机。
    case boundToOther(String)

    var errorDescription: String? {
        switch self {
        case .sdkUnavailable: return "iOS 端蓝牙 SDK 尚未接入（需厂商 iOS Framework），当前不能扫描或连接设备"
        case .notConnected: return "设备未连接"
        case .deviceBusy: return "设备忙，请稍后重试"
        case .noLogin: return "请先登录后再同步穿戴数据"
        case .bluetoothDenied: return "蓝牙权限未开启。请到 设置 → 灵动康养云 → 蓝牙 打开后重试"
        case .boundToOther(let message): return message
        }
    }
}

/// 穿戴设备抽象层：真机 SDK 到位后只需替换 `WearableFactory.make()` 的实现，
/// 页面与上报逻辑无需改动。SDK 不可用时显式报错，绝不伪造数据。
protocol WearableService: AnyObject {
    var isConnected: Bool { get }
    func scan() async throws -> [WearableDevice]
    func connect(_ device: WearableDevice) async throws
    func readSnapshot() async throws -> WearableSnapshot
    func setPassword(_ password: String) async -> Bool
    /// 用指定密码校验能否连接（2026-12-13，REC-018）。
    ///
    /// <p>连接后必须先校验设备当前密码：是 0000 直接通过并引导设置新密码；
    /// 不是则邀请用户输入绑定密码。返回 false 表示密码不符或无 SDK 能力。</p>
    func verifyPassword(_ password: String) async -> Bool
    func disconnect() async
}

final class UnavailableWearableService: WearableService {
    var isConnected: Bool { false }
    func scan() async throws -> [WearableDevice] { throw WearableError.sdkUnavailable }
    func connect(_ device: WearableDevice) async throws { throw WearableError.sdkUnavailable }
    func readSnapshot() async throws -> WearableSnapshot { throw WearableError.sdkUnavailable }
    func setPassword(_ password: String) async -> Bool { false }
    func disconnect() async {}
}

enum WearableFactory {
    static func make() -> WearableService {
        return WearableHub()
    }
}

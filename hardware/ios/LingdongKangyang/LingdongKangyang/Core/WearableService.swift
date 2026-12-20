import Foundation

/// 扫描到的一台穿戴设备。
///
/// ⚠️ 2026-12-13：这两个类型曾在本文件重写时被误删，导致全仓 `cannot find type 'WearableDevice'`。
/// 它们必须与本文件同存 —— `WearableService` 协议签名直接引用。
struct WearableDevice: Identifiable, Hashable {
    let id: String
    let name: String
    let profileId: String

    var isBand: Bool {
        return profileId == "veepoo_c16"
            || WearableNameMatch.containsToken(name, "c16")
            || WearableNameMatch.containsToken(name, "smart band")
            || WearableNameMatch.containsToken(name, "smartband")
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
        case .sdkUnavailable:
            return "iOS 端蓝牙 SDK 尚未接入（需厂商 iOS Framework），当前不能扫描或连接设备"
        case .notConnected:
            return "设备未连接"
        case .deviceBusy:
            return "设备忙，请稍后重试"
        case .noLogin:
            return "请先登录后再同步穿戴数据"
        case .bluetoothDenied:
            return "蓝牙权限未开启。请到 设置 → 灵动康养云 → 蓝牙 打开后重试"
        case .boundToOther(let message):
            return message
        }
    }
}

/// 穿戴设备抽象层：真机 SDK 到位后只需替换 `WearableFactory.make()` 的实现，
/// 页面与上报逻辑无需改动。SDK 不可用时显式报错，绝不伪造数据。
///
/// 2026-12-13（iOS ≡ Android 逐页一致性）：按 Android `YuchengRingActivity`（2946 行）
/// 的能力清单扩展协议 —— 补齐「已保存设备列表 / 按 MAC 连接 / 解绑 / 实测血压体温 / 能力位」。
protocol WearableService: AnyObject {
    var isConnected: Bool { get }

    func scan() async throws -> [WearableDevice]
    func connect(_ device: WearableDevice) async throws

    /// 按 MAC 直接连接（对齐 Android `connectDeviceByMac`）。
    ///
    /// <p>用于两类场景：① 手动输入 MAC；② 「我的设备」里切换已保存设备。
    /// MAC 必须是 `AA:BB:CC:DD:EE:FF` 形式，由调用方先经 `WearableMac.normalize` 规范化。</p>
    func connect(mac: String, nameHint: String) async throws

    func readSnapshot() async throws -> WearableSnapshot
    func setPassword(_ password: String) async -> Bool

    /// 设置新密码，并显式提供设备**当前**密码用于建立会话（2026-12-13，REC-016 回合 4）。
    ///
    /// <p>SDK 的同步密码分两步：先用当前密码校验（type 0）建立会话，再写入新密码（type 1）。
    /// 直接写会被设备回 CHECK_FAIL → SETTING_FAIL。**必须放进协议**——
    /// `DevicePwdSetupView` 持的是 `WearableService` 静态类型，协议里没有这个重载就报
    /// `extra argument 'currentPassword' in call`（CI 实证）。</p>
    /// 默认实现退化为只写新密码，由各 SDK 实现按需覆盖。
    func setPassword(_ password: String, currentPassword: String) async -> Bool

    /// 用指定密码校验能否连接（2026-12-13，REC-018）。
    func verifyPassword(_ password: String) async -> Bool

    /// 实测血压（对齐 Android `measureBp`，静息实测，非周期估算）。
    /// 返回 (收缩压, 舒张压)；nil 表示不支持或未取得结果。
    func measureBloodPressure() async throws -> (systolic: Int, diastolic: Int)?

    /// 实测体温（对齐 Android `measureTemperature`），单位 ℃。
    func measureTemperature() async throws -> Double?

    func disconnect() async
}

/// 协议默认实现：不关心"当前密码"的实现只需写新密码。
///
/// 这样 `CoolWear` / `Unavailable` 等无密码语义的服务无需为满足协议写空实现，
/// 只有真正需要两步握手的 SDK（Veepoo / Hub）才覆盖。
extension WearableService {
    func setPassword(_ password: String, currentPassword: String) async -> Bool {
        await setPassword(password)
    }
}

/// MAC 规范化：对齐 Android `YuchengRingActivity.normalizeMac`。
///
/// <p>2026-12-13 真机演练发现：手输 MAC 不带冒号时（`41421DC09CBA`），SDK 完全无回调，
/// 20 秒后只报「设备无响应」，用户误以为设备坏了。统一转成带冒号大写形式；
/// 非 12 位十六进制一律返回空串，由调用方提示重输（不得原样透传）。</p>
enum WearableMac {
    static func normalize(_ raw: String?) -> String {
        guard let raw else { return "" }
        let hex = raw.uppercased().filter { $0.isHexDigit }
        guard hex.count == 12 else { return "" }
        var parts: [String] = []
        var index = hex.startIndex
        for _ in 0..<6 {
            let next = hex.index(index, offsetBy: 2)
            parts.append(String(hex[index..<next]))
            index = next
        }
        return parts.joined(separator: ":")
    }

    /// 是否看起来像合法 MAC（用于输入框即时校验）。
    static func isValid(_ raw: String?) -> Bool {
        !normalize(raw).isEmpty
    }
}

final class UnavailableWearableService: WearableService {
    var isConnected: Bool { false }
    func scan() async throws -> [WearableDevice] { throw WearableError.sdkUnavailable }
    func connect(_ device: WearableDevice) async throws { throw WearableError.sdkUnavailable }
    func connect(mac: String, nameHint: String) async throws { throw WearableError.sdkUnavailable }
    func readSnapshot() async throws -> WearableSnapshot { throw WearableError.sdkUnavailable }
    func setPassword(_ password: String) async -> Bool { false }
    func verifyPassword(_ password: String) async -> Bool { false }
    func measureBloodPressure() async throws -> (systolic: Int, diastolic: Int)? { nil }
    func measureTemperature() async throws -> Double? { nil }
    func disconnect() async {}
}

enum WearableFactory {
    static func make() -> WearableService {
        return WearableHub()
    }
}

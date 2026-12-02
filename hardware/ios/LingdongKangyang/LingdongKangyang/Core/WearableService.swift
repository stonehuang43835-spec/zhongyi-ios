import Foundation

struct WearableDevice: Identifiable, Hashable {
    let id: String
    let name: String
    let profileId: String
}

struct WearableSnapshot {
    let battery: Int?
    let steps: Int?
    let heartRate: Int?
    let measuredAt: Date
}

enum WearableError: LocalizedError {
    case sdkUnavailable
    case notConnected
    case deviceBusy

    var errorDescription: String? {
        switch self {
        case .sdkUnavailable: return "iOS 端蓝牙 SDK 尚未接入（需厂商 iOS Framework），当前不能扫描或连接设备"
        case .notConnected: return "设备未连接"
        case .deviceBusy: return "设备忙，请稍后重试"
        }
    }
}

/// 穿戴设备抽象层：真机 SDK 到位后只需替换 `WearableFactory.make()` 的实现，
/// 页面与上报逻辑无需改动。当前实现显式报错，绝不伪造数据。
protocol WearableService {
    func scan() async throws -> [WearableDevice]
    func connect(_ device: WearableDevice) async throws
    func readSnapshot() async throws -> WearableSnapshot
    func disconnect() async
}

final class UnavailableWearableService: WearableService {
    func scan() async throws -> [WearableDevice] { throw WearableError.sdkUnavailable }
    func connect(_ device: WearableDevice) async throws { throw WearableError.sdkUnavailable }
    func readSnapshot() async throws -> WearableSnapshot { throw WearableError.sdkUnavailable }
    func disconnect() async {}
}

enum WearableFactory {
    static func make() -> WearableService {
        #if canImport(VeepooBleSDK)
        return VeepooWearableService()
        #else
        return UnavailableWearableService()
        #endif
    }
}

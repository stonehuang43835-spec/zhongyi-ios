import Foundation

#if canImport(UTESmartBandApi) && !targetEnvironment(simulator)
import UTESmartBandApi
#endif

/// 玉成 Ute（RK 协议）G69 的 iOS SDK 内置入口。
/// 设备构建时链接并嵌入 `Vendor/UTESmartBandApi.framework`；
/// 模拟器不链接厂商二进制，避免 arm64 设备 framework 阻断 CI。
enum UteSdk {
    static var isAvailable: Bool {
        #if canImport(UTESmartBandApi) && !targetEnvironment(simulator)
        return true
        #else
        return false
        #endif
    }

    static var frameworkVersion: String {
        #if canImport(UTESmartBandApi) && !targetEnvironment(simulator)
        return "UTESmartBandApi"
        #else
        return "unavailable"
        #endif
    }
}

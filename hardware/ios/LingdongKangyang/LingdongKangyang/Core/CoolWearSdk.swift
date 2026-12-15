import Foundation

#if canImport(BluetoothLibrary) && !targetEnvironment(simulator)
import BluetoothLibrary
#endif

/// CoolWear K6 iOS SDK 的内置入口。
///
/// 设备构建时链接并嵌入 `Vendor/CoolWear/BluetoothLibrary.framework`；
/// 模拟器构建不链接厂商二进制，避免 arm64 设备 framework 阻断 CI。
enum CoolWearSdk {
    static var isAvailable: Bool {
        #if canImport(BluetoothLibrary) && !targetEnvironment(simulator)
        return true
        #else
        return false
        #endif
    }

    static var frameworkVersion: String {
        #if canImport(BluetoothLibrary) && !targetEnvironment(simulator)
        return "CoolWear BluetoothLibrary"
        #else
        return "unavailable"
        #endif
    }
}

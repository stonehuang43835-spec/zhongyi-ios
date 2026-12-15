import Foundation

#if canImport(VeepooBleSDK) && !targetEnvironment(simulator)
import VeepooBleSDK
#endif
#if canImport(BluetoothLibrary) && !targetEnvironment(simulator)
import BluetoothLibrary
#endif

/// 设备端「清空数据 / 恢复出厂」（2026-12-12 新功能 2）。
///
/// 用户要求：支持“解绑并清除历史数据”，清的是**设备里的数据**，不是 App 记录。
///
/// 能力边界（2026-12-12 用头文件 + 二进制符号核实）：
/// - Veepoo（HBand/IZ18/C16）：`VPPeripheralBaseManage.veepooSDKClearDeviceData()`
///   —— 头文件注释明确「清数据后手环自动关机、**无法监听是否成功**」，所以只能报 `no_response`。
/// - CoolWear K6：`CE_ClearDataCmd` + `CEProductK6.sendCmdToDevice(_:complete:)`，有 NSError 回调。
/// - 玉成 YC：**项目未集成 iOS SDK**（Vendor 里没有 YCProduct），一律 `unsupported`。
///
/// 回执与后端 `clear_result` 对齐：cleared / write_failed / no_response / unsupported。
/// **绝不**在拿不到确认时回报 cleared（Veepoo 侧永远拿不到）。
enum DeviceFactoryReset {

    static let cleared = "cleared"
    static let writeFailed = "write_failed"
    static let noResponse = "no_response"
    static let unsupported = "unsupported"

    /// 下发清除；返回 clear_result 字符串（供 /unbind/confirm 上报）。
    ///
    /// 注意：iOS 上无法区分“哪台型号已连接”，调用方已由服务端给出 clear_supported；
    /// 这里优先尝试 Veepoo（项目里接入最完整），失败再尝试 CoolWear，都没有则 unsupported。
    static func clear() -> String {
        if runVeepoo() {
            // Veepoo 无回调：指令已下发，但无法确认是否清完
            return noResponse
        }
        switch runCoolWear() {
        case .notLinked:
            return unsupported
        case .failed:
            return writeFailed
        case .sent:
            return noResponse
        }
    }

    private enum CoolWearOutcome {
        case notLinked
        case failed
        case sent
    }

    private static func runVeepoo() -> Bool {
        #if canImport(VeepooBleSDK) && !targetEnvironment(simulator)
        guard let manager = VPPeripheralBaseManage.shareVPPeripheralManager() else { return false }
        manager.veepooSDKClearDeviceData()
        return true
        #else
        return false
        #endif
    }

    private static func runCoolWear() -> CoolWearOutcome {
        #if canImport(BluetoothLibrary) && !targetEnvironment(simulator)
        guard let product = CEProductK6.shareInstance() else { return .notLinked }
        guard product.status == .connected || product.status == .completed else { return .notLinked }
        var failed = false
        let command = CE_ClearDataCmd()
        product.sendCmd(toDevice: command) { error in
            if error != nil { failed = true }
        }
        return failed ? .failed : .sent
        #else
        return .notLinked
        #endif
    }
}

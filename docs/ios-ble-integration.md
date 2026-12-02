# iOS 穿戴 BLE 接入记录（Veepoo/HBand 官方 SDK，2026-12-02）

## 接入内容

| 项 | 状态 |
|---|---|
| SDK 来源 | https://github.com/HBandSDK/iOS_Ble_SDK（Apache-2.0，公开） |
| 版本 | `Framework/2.2.XX.15/VeepooBleSDK.framework` |
| 入库位置 | `hardware/ios/LingdongKangyang/Vendor/VeepooBleSDK.framework`（14.1 MB） |
| 架构 | **仅真机** `arm64-apple-ios`（`Modules/*.swiftmodule` 只有 arm64-apple-ios，无模拟器切片） |
| 链接方式 | `project.yml` 里按 SDK 条件：`FRAMEWORK_SEARCH_PATHS[sdk=iphoneos*]` + `OTHER_LDFLAGS[sdk=iphoneos*] = -framework VeepooBleSDK`；模拟器不链接 |
| 代码 | `Core/VeepooWearableService.swift`（`#if canImport(VeepooBleSDK)`），`WearableFactory` 自动切换 |
| 权限 | Info.plist 已加 `NSBluetoothAlwaysUsageDescription` / `NSBluetoothPeripheralUsageDescription` |

## 已实现的 API 调用

| 能力 | SDK 接口 | 说明 |
|---|---|---|
| 扫描 | `VPBleCentralManage.sharedBleManager().veepooSDKStartScanDeviceAndReceiveScanningDevice` | 6 秒窗口，按 `deviceAddress` 去重；型号按名称推断 `veepoo_iz18` / `veepoo_c16` |
| 连接 | `veepooSDKConnectDevice(_:deviceConnectBlock:)` | 等 `DeviceConnectState.rawValue == 4`（密码校验成功）；0/3/5/6 视为失败 |
| 密码 | SDK 连接后自动下发默认 `0000` | 未额外调用 `veepooSDKSynchronizePassword` |
| 电量 | `VPPeripheralBaseManage.shareVPPeripheralManager().veepooSDKReadDeviceBatteryInfo` | 非百分比模式按 0–4 格 ×25 换算 |
| 心率 | `veepooSDKTestHeartStart(_:testResult:)` | 12 秒超时；未佩戴/设备忙返回 nil |
| 步数 | `VPDataBaseOperation.veepooSDKGetStepDataWithDate:andTableID:changeUserStature:result:` | 取当天 `Step` 键；6 秒超时；身高按设备默认 175 换算 |

所有读取失败都返回 `nil`，**不伪造数据**。

## 链接依赖（已解决）

补齐后真机架构**链接已通过**。放进 `Vendor/ThirdParty/` 的依赖：

```
ABParTool、GRDFUSDK、JLDialUnit、JL_BLEKit、MJExtension、UIUtilities、ZipZap、FMDB
（Nordic 路径可能还需要 SwiftCBOR、ZIPFoundation、iOSMcuManagerLibrary）
```

`ABParTool`、`DFUnits`、`GRDFUSDK`、`JLDialUnit`、`JL_BLEKit`、`ZipZap`、`iOSMcuManagerLibrary`、`SwiftCBOR`、`ZIPFoundation` 来自 SDK 仓库；`FMDB`、`MJExtension` 用官方 Demo 的 Pods 源码直接编进 App（XcodeGen `sources` + `HEADER_SEARCH_PATHS` + `-lsqlite3`）。「UIUtilities」只出现在链接器 auto-link 警告里，未产生未定义符号，暂不处理。

### 下一步

1. ~~补齐第三方 framework~~ ✅
2. ~~真机架构链接~~ ✅（CI 已改成硬门禁）
3. ~~步数读取~~ ✅
4. **真机验收**：用 IZ18/C16 实机跑「扫描 → 连接 → 密码成功 → 电量/心率/步数」，需要一台真机和已付费开发者账号签名；
5. 上报后端 `/devices/ingest`（Android 侧逻辑已有，iOS 需补 token 流程）。

## CI 现状

- 模拟器构建：**绿**（不链接 SDK，BLE 代码走 `UnavailableWearableService` 兜底）；
- 真机架构构建：**编译、链接均绿**，已是硬性门禁；


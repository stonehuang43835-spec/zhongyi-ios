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
| 步数 | 未接 | 需 `VPDataBaseOperation.veepooSDKGetStepDataWithDate` 或 origin 数据，待下一步 |

所有读取失败都返回 `nil`，**不伪造数据**。

## 当前卡点：链接缺第三方依赖

真机架构编译已通过（Swift 与 SDK 桥接正确），**链接阶段**缺厂商其余 framework：

```
ABParTool、GRDFUSDK、JLDialUnit、JL_BLEKit、MJExtension、UIUtilities、ZipZap、FMDB
（Nordic 路径可能还需要 SwiftCBOR、ZIPFoundation、iOSMcuManagerLibrary）
```

这些在 SDK 仓库的 `iOS_sdk_source/doc/K系列第三方库/`、`doc/NordicFramework/`、`doc/GRDFUSDK.framework` 里有一部分；FMDB / MJExtension / UIUtilities 可能来自厂商 Demo 的 Podfile（需 CocoaPods 或直接拿打包好的 framework）。

### 下一步（按顺序）

1. 把 SDK 仓库里能拿到的第三方 framework 全部复制进 `Vendor/`，逐个加进条件链接；
2. 缺的（FMDB/MJExtension/UIUtilities）找厂商要，或用 `pod` 装同版本；
3. 全部链接通过后，把 CI 的 `device arch` 步骤从 `continue-on-error: true` 改回硬性门禁；
4. 接步数/origin 数据读取，按 Android 的 `RingReader` 口径做（串行、看门狗、只上报真实值）；
5. 真机验收：扫描 → 连接 → 密码成功 → 电量/心率/步数读数 → 上报后端 `/devices/ingest`。

## CI 现状

- 模拟器构建：**绿**（不链接 SDK，BLE 代码走 `UnavailableWearableService` 兜底）；
- 真机架构构建：**编译绿、链接红**（缺上述依赖），步骤设为 `continue-on-error: true`，不阻断流水线；
- 日志里能看到完整 `Undefined symbols` 清单，补齐依赖后即可转硬门禁。

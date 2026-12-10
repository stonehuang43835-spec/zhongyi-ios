# CoolWear SDK 内置（2026-12-04）

官方入口：https://luckringmax.coolwear.fit/sdk/developer.html

## 1. Android（已完成，构建通过）

- 官方仓库：https://github.com/Coolwear/androidSDK
- 使用最新 AAR：`coolwear_bluesdk-release.aar`，AAR 版本 **1.4.3**（原 1.4.0）
- 文件大小：677,236 字节
- SHA256：`242D4F677860C304DDD5461ABFAB5E3E16442942464E9FBD3F7CAAE70866D998`
- 位置：`hardware/android/app/libs/coolwear_bluesdk-release.aar`
- `app/build.gradle` 的 `verifyK6Sdk` 哈希已同步更新；
- 初始化仍为 `LingdongApp` 的 `BluetoothHelper.init()/initProxy()`，K6Session 读取链路未改；
- Android `assembleDebug` 已通过，模拟器安装启动无 crash。
- **注意**：现有 K6 真机连接/读数本次没有重新做真机验证。

## 2. iOS（已内置，未编译验证）

- 官方仓库：https://github.com/Coolwear/iosSdk
- 使用最新 `BluetoothLibrary.framework`：
  - 位置 `hardware/ios/LingdongKangyang/Vendor/CoolWear/BluetoothLibrary.framework`
  - 103 个文件，753,383 字节
  - 二进制 SHA256 `997ABB68914FA294B9BB8C3E1DA625DE992C2E8EA15E13ACDD9AA822E7584D94`
- `project.yml`：
  - 设备构建链接 `-framework BluetoothLibrary`，framework 搜索路径指向 `Vendor/CoolWear`；
  - `postBuildScripts` 只在 `SDK_NAME=iphoneos*` 时把 framework 复制进 App 的 `Frameworks/` 并签名；
  - 模拟器构建不链接设备 framework，保持 CI 模拟器截图可用。
- 新增 `Core/CoolWearSdk.swift`，设备构建可用 `#if canImport(BluetoothLibrary)` 判断。
- **本机 Windows 无 Xcode，未编译、未真机验证**；iOS 可穿戴业务仍走现有 Veepoo/云端链路，CoolWear 二进制已内置，页面业务待接。

## 3. HarmonyOS（上游阻塞）

- 官方仓库：https://github.com/Coolwear/harmonyOS-SDK
- 实测：仓库只有 15 字节 README，**没有任何 HAR/源码/Release**；官方页面明确写“HarmonyOS SDK 正在整理与更新中”。
- 因此不能把不存在的 SDK 冒充成已内置，也没有把 Android/iOS 二进制硬塞进鸿蒙工程（不兼容）。
- 现有鸿蒙工程仍内置 Veepoo `entry/libs/veepoo-vpble-sdk-1.2.8.har`，可继续连接现有设备。
- 待官方发布 HarmonyOS HAR 后，接入位置：
  - 文件：`hardware/harmonyos/LingdongKangyang/entry/libs/coolwear-*.har`
  - 依赖：`entry/oh-package.json5` 增加 `"@coolwear/...": "file:libs/coolwear-*.har"`
  - 驱动：新增 `entry/src/main/ets/.../CoolWearWearableDriver.ets`，复用现有统一设备/上报链路。
- 详见 `hardware/harmonyos/LingdongKangyang/entry/libs/README-COOLWEAR-HARMONY.md`。

## 发布状态

- Android 本地构建 **1.5.429 / 463**；线上仍为 1.5.428，原因是发布门禁的生产腾讯 TTS 当前返回
  `401: 请先登录`（ASR 正常），门禁未通过，按规则不覆盖线上清单。
- iOS/HarmonyOS 未发布；iOS 仍需 Mac 编译。

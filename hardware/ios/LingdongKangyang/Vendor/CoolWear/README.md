# CoolWear K6 iOS SDK（内置）

来源：2026-12-04 官方仓库 `https://github.com/Coolwear/iosSdk` 的 `sdk/sdk.zip`。

## 文件

- `BluetoothLibrary.framework`：二进制 + `Headers/` + `Modules/`（103 个文件，753,383 字节）；
- `CoolWear_iOS_SDK_Guide_EN.docx`：官方接入指南；
- 公开头文件：`Headers/BluetoothLibrary.h`、`Headers/CEProductK6.h`、`Headers/CE_K6Protocol.h`。

## 工程接入（已写入 project.yml）

- 设备构建（`iphoneos*`）：
  - `FRAMEWORK_SEARCH_PATHS` 指向 `Vendor/CoolWear`；
  - `OTHER_LDFLAGS` 链接 `-framework BluetoothLibrary`；
  - `postBuildScripts` 在设备构建后把 framework 复制到 App 的 `Frameworks/`，并按签名身份签名。
- 模拟器构建：不链接设备版 framework，避免 CI 的 `generic/platform=iOS Simulator` 因缺少模拟器切片失败。
- `Core/CoolWearSdk.swift` 提供 `CoolWearSdk.isAvailable` 入口。

## 边界

- 本机是 Windows，无 Xcode；只完成文件内置和 XcodeGen 配置，**未在 Mac 上编译/真机验证**。
- 厂商 framework 为 arm64 iPhoneOS 二进制；上架前需在 Mac 上确认签名、隐私清单和 App Store 合规。
- 目前 iOS 的可穿戴业务仍走已有 Veepoo/云端链路；CoolWear 二进制已内置，业务页面待接入。

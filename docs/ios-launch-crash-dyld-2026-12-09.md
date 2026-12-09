# iOS 真机启动崩溃（dyld）定位与修复（2026-12-09）

## 现象

TestFlight 1.0.1 (16) 装上后一点就崩溃，iOS 弹「已崩溃」；模拟器截图构建正常。

## 根因

Veepoo/第三方 BLE 框架中有一部分是**动态框架**，但工程只用 `OTHER_LDFLAGS -framework ...` 链接、**没有嵌入** `.app/Frameworks`：

- 动态（必须嵌入）：BluetoothLibrary、ABParTool、GRDFUSDK、JLDialUnit、SwiftCBOR、ZIPFoundation、ZipZap、iOSMcuManagerLibrary
- 静态（**不能**嵌入，只能链接）：VeepooBleSDK、DFUnits、JL_BLEKit

真机启动时 dyld 找不到 `@rpath/*.framework`，进程立即被杀；模拟器不链接这些设备框架，所以 CI 截图一直正常。

## 修复

1. `project.yml` 的 post-build 脚本嵌入 8 个动态框架（含 CoolWear 路径），逐个 `codesign`；
2. 新增 `scripts/sanitize_vendor_frameworks.sh`：
   - `MinimumOSVersion` 提到 16.0（Apple 90362）；
   - 修正 `CFBundlePackageType/CFBundleExecutable`；
   - `bitcode_strip -r` 去掉 bitcode（Apple 90362/90668）；
3. 发布工作流新增「Sanitize vendor frameworks」步骤；
4. IPA 检查新增门禁：8 个动态框架缺一个就失败，并打印 `otool -L`；
5. DFUnits / JL_BLEKit / VeepooBleSDK 保持静态链接、不嵌入（否则 Apple 90171 拒绝）。

## 验证

- 发布 run（tag `ios-v1.0.33`）全绿：Sanitize → Archive → Export → Inspect IPA（框架门禁）→ Upload；
- TestFlight build **1.0.1 (18)** `VALID`，已入内部/外部组，Beta 审核 **APPROVED**；
- 真机启动验证：待用户安装 1.0.1 (18) 确认。

## 遗留

- App Store 版本 1.0 已改关联修复后的 **build 19**（1.0，2026-12-09 上传，含全部框架修复）。提交校验唯一阻塞仍是 App 隐私问卷（`STATE_ERROR.APP_DATA_USAGES_REQUIRED`，Apple 无 API）。
- 崩溃上报（如果用户点了「共享」）可在 App Store Connect → TestFlight → 崩溃 查看。

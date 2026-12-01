# iOS 端交付总结（2026-12-01，第 40 轮）

## 一、这轮交付到底做了什么

| 项 | 结果 | 证据 |
|---|---|---|
| iOS 客户端 | SwiftUI 工程，`hardware/ios/LingdongKangyang`，XcodeGen 生成，iOS 16+ | CI 编译通过 |
| 页面 | **39 个页面文件**已实现 | [ios-page-inventory.md](ios-page-inventory.md) |
| 运行截图 | 30+ 张模拟器实拍，归档 `docs/ios-shots/` | GitHub Actions `ci-shots` 分支 |
| 逐块对齐 Android | **6 页**（首页、我的、历史健康档案、舌象、会员中心、家庭档案） | [ios-android-diff-table.md](ios-android-diff-table.md) |
| 本地化 | **47 条 × 10 语言**（zh-CN/en/th/vi/id/ms/fil/km/lo/my） | `Core/L10n.swift` |
| Core 接口层 | ~24 个端点封装（登录、首页、档案、指标、舌象、会员、家庭、设备、教练、记录等） | `Core/HealthAPI.swift` |
| 设计系统 | care_* 色板 + 12 个组件（HeroCard/PrimaryButton/Chip/MetricTile 等） | `DesignSystem/` |
| 编译验证 | 公开仓 13 次构建：**11 绿、2 红（均已修复）** | `ci-logs/last-build.log` |
| CI 通道 | 私有主仓 + 独立公开仓 `zhongyi-ios`（免费 macOS runner） | 见下 |

## 二、覆盖矩阵（终稿）

| 状态 | 数量 | 说明 |
|---|---|---|
| 已逐块比对 Android | **6 页** | 结构、文案、数值逐项核对 |
| 有 Android 基准图·未比对 | 13 页 | 有图但没逐块核对 |
| 无 Android 基准图 | 20 页 | 仓库里没有对应 Android 截图 |
| 合计 | **39 页** | |

明细见 [ios-page-inventory.md](ios-page-inventory.md) 与 [ios-parity-matrix.md](ios-parity-matrix.md)。

## 三、未验证项（必须明确）

1. **全量截图回归未完成**：第 39 轮把 30 个路由设为默认截图，编译通过但 20 分钟内没有产出新截图，已恢复为 10 个核心路由；全量截图需手动 dispatch。
2. **没有任何一页用真实账号连生产后端跑过**：所有截图基于 `-demoSession` 演示数据。
3. **穿戴 BLE 未实现**：`WearableService` 只有协议和"SDK 不可用"实现，等 Veepoo iOS SDK。
4. **会员购买未实现**：会员页只展示权益与档位，购买需 Apple IAP 配置。
5. **ECG、推送、应用内更新**未实现（ECG 依赖 BLE；iOS 更新走 App Store）。
6. **10 语言只覆盖 47 条文案**，页面主体仍是中文；没有在真机上逐语言切 UI 验收。
7. **后台监测、会诊写入**仍是只读/本地开关。

## 四、外部依赖怎么接（需要你提供）

### 1. 穿戴 BLE（Veepoo iOS SDK）
- 需要厂商提供 iOS 版 `VpBluetooth`/`VpProtocol` framework（目前 `_scratch/yc_sdk_sample` 只有 YC 的 iOS 片段）；
- 接入点：实现 `Core/WearableService.swift` 里的协议，替换 `UnavailableWearableService`；
- 能力位、密码流程、读数顺序可照搬 Android 的 `RingReader` 经验（见 AGENTS.md「戒指」各节）。

### 2. 会员购买（Apple IAP）
- 需要 App Store Connect 里创建内购商品（如 `membership.personal.year99`），拿到商品 ID；
- 需要付费开发者账号 + Team ID + API Key（Issuer ID / Key ID / `.p8`），**不要贴在聊天里**，放 CI Secrets；
- 接入点：`MembershipView` 的套餐行接 `StoreKit 2`，服务端校验收据后写会员状态。

### 3. 真实后端联调
- 需要一个测试账号（手机号+密码，单独创建，验证后清理）；
- 按 [ios-backend-integration-checklist.md](ios-backend-integration-checklist.md) 的 13 页逐项核对「真实数据 / 空态 / 错误态」；
- 启动时不带 `-demoSession` 即走真实接口。

## 五、CI 怎么继续用

- 主仓（私有）：`github` 远端，代码与文档；**不再跑 iOS Actions**（免费额度已耗尽）。
- iOS CI 仓（公开）：`ios-public` → `git@github-ios:stonehuang43835-spec/zhongyi-ios.git`，只含 `hardware/ios` + `ios.yml`。
- 同步并触发：
  ```powershell
  powershell -File tools\ios_public_sync.ps1            # 只编译
  powershell -File tools\ios_public_sync.ps1 -Shots     # 编译 + 10 页截图
  ```
- 读结果：
  ```powershell
  git fetch -f ios-public ci-logs
  git show FETCH_HEAD:ci-logs/last-build.log | Select-String 'BUILD SUCCEEDED|error:'
  ```
- 全量截图：GitHub Actions 页面手动 Run workflow，勾选 `full_screenshots`。

## 六、结论

- **可运行、可编译、有截图的 iOS 客户端已成型**：39 页、47 条多语言、核心接口封装完整；
- **与 Android "100% 对齐"没有达成**：6/39 页完成逐块比对，核心业务页对齐，其余页面只有"能开、能看"的截图证据；
- **穿戴与会员购买受外部依赖阻塞**，不是代码写完就能收尾的部分。

后续优先级建议：真实后端联调 → 补齐 13 页有基准图的比对 → BLE / IAP 接入 → 全量多语言。

# iOS 端交付索引（从这里开始）

本目录的 iOS 文档按"先结论、再看细节"组织。接手的人只需要读这一页，再按需点进对应文件。

## 一、先看这三份

| 文档 | 内容 |
|---|---|
| [ios-final-delivery.md](ios-final-delivery.md) | **交付总结终稿**：做到了什么、没做成什么、需要外部提供什么 |
| [ios-page-inventory.md](ios-page-inventory.md) | **39 页逐页清单**：每页的代码文件、路由、截图、Android 基准、状态 |
| [ios-parity-progress.md](ios-parity-progress.md) | 按批次记录的开发日志（27 批） |

## 二、想核对"对齐得怎么样"看这几份

| 文档 | 内容 |
|---|---|
| [ios-android-diff-table.md](ios-android-diff-table.md) | 逐块差异表：每页哪些区块对齐、哪些是有意差异 |
| [ios-design-system-audit.md](ios-design-system-audit.md) | 39 页静态巡检：裸颜色 0、组件覆盖、i18n 缺口 |
| [ios-parity-matrix.md](ios-parity-matrix.md) | 覆盖矩阵（早期版本，细节以最终交付总结为准） |

## 三、想跑起来/接入外部依赖看这几份

| 文档 | 内容 |
|---|---|
| [ios-ble-integration.md](ios-ble-integration.md) | 穿戴 SDK 集成：依赖、链接、能力、真机验证步骤 |
| [ios-backend-integration-checklist.md](ios-backend-integration-checklist.md) | 13 个页面与后端接口的联调清单 |
| [ios-android-diff-table.md](ios-android-diff-table.md) | 与 Android 的差异与平台差异说明（含安装更新） |

## 四、截图与代码位置

| 项 | 位置 |
|---|---|
| 页面截图（23 张，CI 产物） | `docs/ios-shots/` |
| iOS 工程 | `hardware/ios/LingdongKangyang/` |
| 页面源码（39 个） | `hardware/ios/LingdongKangyang/LingdongKangyang/Features/` |
| 设计系统 | `DesignSystem/Tokens.swift`、`DesignSystem/Components.swift` |
| 本地化 | `Core/L10n.swift`（94 key × 10 语言） |
| 穿戴 | `Core/VeepooWearableService.swift`、`Core/WearableService.swift`、`Vendor/` |

## 五、怎么构建和验证

```powershell
# 1. 同步到公开仓（CI 在这里跑）
powershell -File tools\ios_public_sync.ps1

# 2. 需要截图时加 -Shots（会触发 route 截图）
powershell -File tools\ios_public_sync.ps1 -Shots

# 3. 读构建结果
git fetch -f ios-public ci-logs
git show FETCH_HEAD:ci-logs/last-build.log | Select-String 'job:|BUILD SUCCEEDED|BUILD FAILED|error:'

# 4. 读截图（分支 ci-shots）
git fetch -f ios-public ci-shots
```

门禁：模拟器构建 + 真机架构构建（链接 Veepoo BLE SDK）**两段都必须绿**。

## 六、当前状态的三个数字

- **22 / 22**：有 Android 基准的页面，已完成逐块比对；
- **17**：无 Android 基准的页面，只做了设计系统一致性验收（**未比对，不可声称一致**）；
- **94 × 10**：本地化 key × 语言数（页面级中文约 350 条待抽取）。

## 七、还没做、需要外部条件的三件事

1. **真机 BLE 实测** —— 需要 iPhone + 付费签名；
2. **会员购买（IAP）** —— 需要 App Store Connect 商品与付费账号；
3. **真实后端联调** —— 需要测试账号（验完清理）。

这三件没有凭证做不了，已在 [ios-final-delivery.md](ios-final-delivery.md) §七、§八 写清。

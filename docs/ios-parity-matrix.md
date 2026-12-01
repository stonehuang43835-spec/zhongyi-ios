# iOS ↔ Android 页面对齐矩阵（2026-12-01）

对照基准：`docs/android-full-page-inventory.md`（Android 57 Activity + 4 Fragment）。
iOS 工程：`hardware/ios/LingdongKangyang`（SwiftUI + XcodeGen）。
运行证据：GitHub Actions 模拟器截图，归档在 `docs/ios-shots/`。

状态说明：✅ 已实现且有运行截图 ｜ 🟡 已实现但缺运行证据或功能不全 ｜ ⛔ 未实现 ｜ ➖ 明确不适用 iOS 用户端

| Android 页面 / 功能 | iOS 对应 | 状态 | 证据 |
|---|---|---|---|
| MainActivity（4 Tab + 中央语音） | `MainTabView` | ✅ | [02-home](ios-shots/02-home.png) |
| HomeFragment（今日） | `HomeTabView` | ✅ | [02-home](ios-shots/02-home.png) |
| ChatFragment（问询） | `ChatTabView` | ✅ | [03-chat](ios-shots/03-chat.png) |
| CareFragment（档案） | `ArchiveTabView` | ✅ | [04-archive](ios-shots/04-archive.png) |
| ProfileFragment（我的） | `ProfileTabView` | ✅ | [05-profile](ios-shots/05-profile.png) |
| LoginActivity | `LoginView` | ✅ | [01-login](ios-shots/01-login.png) |
| RegisterActivity | `RegisterView` | 🟡 | 无截图 |
| OnboardingActivity | `OnboardingView` | 🟡 | 无截图 |
| HealthStatusActivity | `HealthStatusView` | ✅ | [07-health-status](ios-shots/07-health-status.png) |
| MetricDetailActivity（10 指标） | `MetricDetailView` | ✅ | [06-metric](ios-shots/06-metric.png) |
| DailyGuidanceActivity | `DailyGuidanceView` | ✅ | [13-guidance](ios-shots/13-guidance.png) |
| DailyReportActivity | `DailyReportView` | 🟡 | 无截图 |
| RecordsCenterActivity | `RecordsCenterView` | ✅ | [12-records](ios-shots/12-records.png) |
| HealthArchiveActivity | `HealthArchiveView` | 🟡 | 无截图 |
| TongueActivity | `TongueView` | ✅ | [08-tongue](ios-shots/08-tongue.png) |
| GoalsTasksActivity | `GoalsTasksView` | 🟡 | 无截图 |
| DevicesActivity | `DevicesView` | ✅ | [11-devices](ios-shots/11-devices.png) |
| YuchengRingActivity（穿戴连接） | `WearableService`（协议 + 显式不可用） | ⛔ | 等厂商 iOS SDK |
| MembershipActivity | `MembershipView` | ✅ | [09-membership](ios-shots/09-membership.png) |
| TokenCenterActivity（购买） | 同上（仅展示） | ⛔ | 等 Apple IAP 配置 |
| VoiceActivity（语音问询） | `VoiceSheet` + `RealtimeVoiceClient` | 🟡 | 无截图 |
| 语音指令上报 | `VoiceCommandView` | 🟡 | 无截图 |
| FamilyActivity / 邀请 / 审批 | `FamilyView`、`JoinFamilyView` | ✅ | [10-family](ios-shots/10-family.png) |
| AnomalyAlertActivity | `AlertsView` | 🟡 | 无截图 |
| BackgroundSettingsActivity | `MonitorSettingsView` | 🟡 | 仅本机开关，未同步服务端 |
| ConsentPrivacyActivity | `ConsentView`、`PrivacyView`、`LegalView` | 🟡 | 无截图 |
| 分享卡 | `ShareCardView` | 🟡 | 无截图 |
| 邀请有礼 | `ReferralView` | 🟡 | 无截图 |
| 个人头像 | `AvatarView` | 🟡 | 无截图 |
| 教练列表 / 详情 / 咨询 | `CoachesView`、`CoachDetailView`、`CoachConsultationsView` | ✅ | [14-coaches](ios-shots/14-coaches.png) |
| 历史问询 | `ConversationHistoryView` | 🟡 | 无截图 |
| 临床工具（分诊/用药/量表） | `ClinicalToolsView` | 🟡 | 无截图 |
| 专业会诊 | `EscalationsView` | 🟡 | 只读列表 |
| 女性健康 | `WomenHealthView` | 🟡 | 无截图 |
| ECG 测量 | `ECGView` | ⛔ | 依赖 BLE |
| 服务台 / 全部服务 | `ServiceHubView` | 🟡 | 无截图 |
| 关于 / 协议 | `AboutView`、`LegalView` | 🟡 | 无截图 |
| InstallPromptActivity | 未做 | ⛔ | iOS 走 App Store 更新 |
| 模型配置 / 知识采集 / 专业端登录 | — | ➖ | 运营端，不随用户 App 发布 |

## 统计

| 状态 | 数量 |
|---|---|
| ✅ 有截图 | 14 |
| 🟡 已实现待补证据 | 20 |
| ⛔ 未实现（外部依赖） | 5 |
| ➖ 不适用 | 1 |

## 未验证项（不可写成已完成）

- 所有页面只在模拟器 + 演示数据下验证过，**未用真实账号连生产后端跑通**。
- 穿戴 BLE（Veepoo iOS SDK 未获取）、会员 IAP（未配置商品与验签）、推送通知均未实现。
- 10 语言仅覆盖 15 条文案，页面仍是中文；`L10n` 全量抽取未做。
- 截图对比只做了"单端可用性"核对，尚未逐页与 Android 截图并排比对像素级差异。

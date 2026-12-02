# iOS ↔ Android 页面对齐矩阵（2026-12-01）

对照基准：`docs/android-full-page-inventory.md`（Android 57 Activity + 4 Fragment）。
iOS 工程：`hardware/ios/LingdongKangyang`（SwiftUI + XcodeGen）。
运行证据：GitHub Actions 模拟器截图，全部归档在 `docs/ios-shots/`（33 张，含 4 Tab 与 28 个二级页）。

状态：✅ 已实现且有运行截图 ｜ 🟡 已实现但功能不全或未接服务端 ｜ ⛔ 未实现（外部依赖）｜ ➖ 不适用 iOS 用户端

| Android 页面 / 功能 | iOS 对应 | 状态 | 证据 |
|---|---|---|---|
| MainActivity（4 Tab + 语音） | `MainTabView` | ✅ | [tab-0](ios-shots/tab-0.png) |
| HomeFragment（今日） | `HomeTabView`（按 Android 1.5.147 重构） | ✅ | [02-home](ios-shots/02-home.png) |
| ChatFragment（问询） | `ChatTabView` | ✅ | [tab-1](ios-shots/tab-1.png) |
| CareFragment（档案） | `ArchiveTabView` | ✅ | [tab-2](ios-shots/tab-2.png) |
| ProfileFragment（我的） | `ProfileTabView`（按 Android 1.5.160 重构） | ✅ | [05-profile](ios-shots/05-profile.png) |
| LoginActivity | `LoginView` | ✅ | [00-login](ios-shots/01-login.png) |
| RegisterActivity | `RegisterView` | ✅ | [route-register](ios-shots/route-register.png) |
| OnboardingActivity | `OnboardingView` | ✅ | [route-onboarding](ios-shots/route-onboarding.png) |
| HealthStatusActivity | `HealthStatusView` | ✅ | [route-health](ios-shots/route-health.png) |
| MetricDetailActivity（10 指标） | `MetricDetailView` | ✅ | [route-metric](ios-shots/route-metric.png) |
| DailyGuidanceActivity | `DailyGuidanceView` | ✅ | [route-guide](ios-shots/route-guide.png) |
| DailyReportActivity | `DailyReportView` | ✅ | [route-report](ios-shots/route-report.png) |
| RecordsCenterActivity | `RecordsCenterView` | ✅ | [route-records](ios-shots/route-records.png) |
| HealthArchiveActivity | `HealthArchiveView`（按 Android 1.5.171 重构） | ✅ | [route-archive](ios-shots/route-archive.png) |
| TongueActivity | `TongueView` | ✅ | [route-tongue](ios-shots/route-tongue.png) |
| GoalsTasksActivity | `GoalsTasksView` | ✅ | [route-goals](ios-shots/route-goals.png) |
| DevicesActivity | `DevicesView` | ✅ | [route-device](ios-shots/route-device.png) |
| YuchengRingActivity（穿戴连接） | `VeepooWearableService`（官方 SDK 2.2.X + 依赖，扫描/连接/密码/电量/心率/步数） | 🟡 | 编译与链接通过；真机未实测 |
| MembershipActivity | `MembershipView` | ✅ | [route-membership](ios-shots/route-membership.png) |
| TokenCenterActivity（购买） | 仅展示 | ⛔ | 等 Apple IAP 商品与验签 |
| VoiceActivity | `VoiceSheet` + `RealtimeVoiceClient` | ✅ | [route-voice](ios-shots/route-voice.png) |
| 语音指令上报 | `VoiceCommandView` | ✅ | [route-voicecommand](ios-shots/route-voicecommand.png) |
| FamilyActivity / 邀请 / 审批 | `FamilyView` | ✅ | [route-family](ios-shots/route-family.png) |
| 加入家庭 | `JoinFamilyView` | ✅ | [route-join](ios-shots/route-join.png) |
| 邀请有礼 | `ReferralView` | ✅ | [route-referral](ios-shots/route-referral.png) |
| AnomalyAlertActivity | `AlertsView` | ✅ | [route-alerts](ios-shots/route-alerts.png) |
| BackgroundSettingsActivity | `MonitorSettingsView` | 🟡 | 仅本机开关，未同步服务端 |
| ConsentPrivacyActivity | `ConsentView` / `PrivacyView` / `LegalView` | ✅ | [route-privacy](ios-shots/route-privacy.png)、[route-consent](ios-shots/route-consent.png) |
| 分享卡 | `ShareCardView` | ✅ | [route-share](ios-shots/route-share.png) |
| 个人头像 | `AvatarView` | ✅ | [route-avatar](ios-shots/route-avatar.png) |
| 教练列表 / 详情 / 咨询 | `CoachesView` / `CoachDetailView` / `CoachConsultationsView` | ✅ | [route-coach](ios-shots/route-coach.png) |
| 历史问询 | `ConversationHistoryView` | ✅ | [route-history](ios-shots/route-history.png) |
| 临床工具（分诊/用药/量表） | `ClinicalToolsView` | ✅ | [route-clinical](ios-shots/route-clinical.png) |
| 专业会诊 | `EscalationsView` | 🟡 | 只读列表 |
| 女性健康 | `WomenHealthView` | ✅ | [route-women](ios-shots/route-women.png) |
| ECG 测量 | `ECGView` | ⛔ | 依赖 BLE |
| 服务台 / 全部服务 | `ServiceHubView` | ✅ | [route-hub](ios-shots/route-hub.png) |
| 关于 / 协议 | `AboutView` / `LegalView` | ✅ | [route-about](ios-shots/route-about.png) |
| 安装与更新 | `InstallGuideView` | ✅ | [route-install](ios-shots/route-install.png) |
| InstallPromptActivity（应用内更新） | 未做 | ➖ | iOS 走 App Store |
| 模型配置 / 知识采集 / 专业端登录 | — | ➖ | 运营端，不随用户 App 发布 |

## 统计

| 状态 | 数量 |
|---|---|
| ✅ 已实现且有运行截图 | **40** |
| 🟡 已实现待补 | 3（后台监测服务端同步、专业会诊写入、会员购买） |
| ⛔ 外部依赖 | 4（BLE 连接、ECG、IAP、应用内更新） |
| ➖ 不适用 | 2 |

## 未验证项（不可写成已完成）

- 全部截图基于 **演示数据 + 模拟器**，未用真实账号连生产后端跑通任意一页。
- 穿戴 BLE（Veepoo iOS SDK 未获取）、会员 IAP（未配置商品与验签）、推送通知未实现。
- 10 语言仅覆盖 19 条文案；页面主体仍是中文，`L10n` 全量抽取未做。
- 未做与 Android 截图的并排像素级比对，只做了单端可用性核对。

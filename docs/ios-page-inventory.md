# iOS 页面清单与比对状态（2026-12-01）

- **iOS 截图**：`docs/ios-shots/`（GitHub Actions 模拟器实拍）
- **Android 基准图**：`docs/*.png`（仓库里已有的 Android 真机/模拟器截图）
- 状态：`已比对` = 逐块核对过结构；`有基准·未比对` = 仓库有 Android 截图但还没逐块核对；`无基准` = 没有对应 Android 截图
- 「入口」列中 `-demoRoute` 表示 CI 截图直达参数

## Tab 与登录

| # | iOS 页面 | 文件 | 入口 | iOS 截图 | Android 基准 | 状态 |
|---|---|---|---|---|---|---|
| 1 | 登录 | `LoginView.swift` | 根视图 | `01-login.png` | `app-native-login.png` | **已比对** |
| 2 | 注册 | `RegisterView.swift` | route `register` | `route-register.png` | `app-native-register.png` | **已比对** |
| 3 | 建档引导 | `OnboardingView.swift` | route `onboarding` | `route-onboarding.png` | 无（该基线图实为「注册后首页」，非建档页） | 无基准 |
| 4 | 今日（Tab0） | `HomeTabView.swift` + `MyCareView.swift` | 启动 | `02-home.png` | HomeFragment 源码（现行版，旧截图已过期） | **已比对** |
| 5 | 问询（Tab1） | `ChatTabView.swift` | 启动 | `03-chat.png` | `app-native-chat.png` | **已比对** |
| 6 | 档案（Tab2） | `ArchiveTabView.swift` | 启动 | `04-archive.png` | `app-native-care.png` + CareFragment 源码 | **已比对** |
| 7 | 我的（Tab3） | `ProfileTabView.swift` | 启动 | `05-profile.png` | `android-profile-membership-usage-1.5.160.png` | **已比对** |

## 健康与数据

| # | iOS 页面 | 文件 | 入口 | iOS 截图 | Android 基准 | 状态 |
|---|---|---|---|---|---|---|
| 8 | 历史健康档案 | `HealthArchiveView.swift` | route `archive` | `route-archive.png` | `android-health-archive-real-1.5.171.png` | **已比对** |
| 9 | 健康状态 | `HealthStatusView.swift` | route `health` | `07-health-status.png` | `android-health-status-1.5.51.png` + 源码 | **已比对** |
| 10 | 指标详情 | `MetricDetailView.swift` | route `metric` | `06-metric.png` | `android-metric-detail-hr-1.5.58.png` + 1.5.59 周月总结 | **已比对** |
| 11 | 今日康养准则 | `DailyGuidanceView.swift` | route `guide` | `13-guidance.png` | 源码 DailyGuidanceActivity + `android-guidance-full-page-fixed-1.5.165.png` | **已比对** |
| 12 | 今日日报 | `DailyReportView.swift` | route `report` | `route-report.png` | 无 | 无基准 |
| 13 | 目标与任务 | `GoalsTasksView.swift` | route `goals` | `route-goals.png` | `goals-ui-*.png` + GoalsTasksActivity 源码 | **已比对** |
| 14 | 记录中心 | `RecordsCenterView.swift` | route `records` | `12-records.png` | `huanglei-records.png` + 源码 | **已比对** |
| 15 | 舌象观察 | `TongueView.swift` | route `tongue` | `route-tongue.png` | `android-tongue-analysis-fixed-1.5.167.png` | **已比对** |
| 16 | 设备与数据 | `DevicesView.swift` | route `device` | `11-devices.png` | DevicesActivity 源码 | **已比对** |
| 17 | 会员中心 | `MembershipView.swift` | route `membership` | `route-membership.png` | `android-membership-tiers-1.5.160.png` | **已比对** |

## 家庭与社交

| # | iOS 页面 | 文件 | 入口 | iOS 截图 | Android 基准 | 状态 |
|---|---|---|---|---|---|---|
| 18 | 家庭 / 健康档案 | `FamilyView.swift` | route `family` | `route-family.png` | `app-native-records.png` | **已比对** |
| 19 | 加入家庭 | `JoinFamilyView.swift` | route `join` | `route-join.png` | `android-join-family-1.5.74.png` | **已比对** |
| 20 | 推荐有礼 | `ReferralView.swift` | route `referral` | `route-referral.png` | ReferralActivity 源码 | **已比对** |
| 21 | 分享成果卡 | `ShareCardView.swift` | route `share` | `route-share.png` | 无 | 无基准 |
| 22 | 头像 | `AvatarView.swift` | route `avatar` | `route-avatar.png` | Android AvatarActivity（拍照/旋转/裁剪） | **已比对** |
| 23 | 预警 | `AlertsView.swift` | route `alerts` | `route-alerts.png` | 无 | 无基准 |

## 专业服务

| # | iOS 页面 | 文件 | 入口 | iOS 截图 | Android 基准 | 状态 |
|---|---|---|---|---|---|---|
| 24 | 教练列表 | `CoachesView.swift` | route `coach` | `14-coaches.png` | CoachListActivity 源码 | **已比对** |
| 25 | 教练详情 | `CoachDetailView.swift` | 列表内 | 无独立截图 | CoachListActivity 咨询表单 | 已实现，未独立截图 |
| 26 | 教练咨询 | `CoachConsultationsView.swift` | 列表内 | 无独立截图 | 无 | 无基准 |
| 27 | 专业会诊 | `EscalationsView.swift` | route `escalations` | `route-escalations.png` | 无 | 无基准 |
| 28 | 临床工具 | `ClinicalToolsView.swift` | route `clinical` | `route-clinical.png` | 无 | 无基准 |
| 29 | 女性健康 | `WomenHealthView.swift` | route `women` | `route-women.png` | 无 | 无基准 |
| 30 | 历史问询 | `ConversationHistoryView.swift` | route `history` | `route-history.png` | 无 | 无基准 |

## 语音

| # | iOS 页面 | 文件 | 入口 | iOS 截图 | Android 基准 | 状态 |
|---|---|---|---|---|---|---|
| 31 | 语音对话 | `VoiceSheet.swift` | route `voice` / FAB | `route-voice.png` | RealtimeVoiceActivity 源码 | **已比对** |
| 32 | 语音指令上报 | `VoiceCommandView.swift` | route `voicecommand` | `route-voicecommand.png` | 无 | 无基准 |

## 设置与合规

| # | iOS 页面 | 文件 | 入口 | iOS 截图 | Android 基准 | 状态 |
|---|---|---|---|---|---|---|
| 33 | 隐私与数据 | `PrivacyView.swift` | route `privacy` | `route-privacy.png` | 无 | 无基准 |
| 34 | 知情同意 | `ConsentView.swift` | route `consent` | `route-consent.png` | 无 | 无基准 |
| 35 | 协议正文 | `LegalView.swift` | 关于内 | 无独立截图 | 无 | 无基准 |
| 36 | 后台监测 | `MonitorSettingsView.swift` | route `monitor` | `route-monitor.png` | 无 | 无基准 |
| 37 | 安装与更新 | `InstallGuideView.swift` | route `install` | `route-install.png` | `app-native-update.png` | **已比对（平台差异）** |
| 38 | 关于 | `AboutView.swift` | route `about` | `route-about.png` | 无 | 无基准 |
| 39 | 服务台 | `ServiceHubView.swift` | route `hub` | `route-hub.png` | 无 | 无基准 |

## 统计

| 状态 | 数量 | 含义 |
|---|---|---|
| **已逐块比对 Android** | **22 页** | 有 Android 截图或源码，逐区块核对过结构与字段 |
| 有基准·未比对 | 0 页 | 全部有基准的页面已完成比对 |
| 无基准 | 17 页 | 无对应 Android 截图，只按设计系统与信息架构一致性验收 |
| 合计 | **39 页** | |

> 边界说明：无基准的 16 页（日报、分享卡、预警、教练详情/咨询、会诊、临床工具、女性健康、历史问询、语音指令、隐私、知情同意、协议、后台监测、关于、服务台）**不是"跳过"，而是 Android 仓库没有对应截图**。它们已经"能开、结构统一、文案完整、走同一套 Tokens/组件"，但**不能声称与 Android 一致**——需要 Android 端补齐基准截图后才能逐块比对。
>
> 建档引导（`OnboardingView`）原先登记的基准图 `android-register-home-1.5.140.png` 实际是「注册后的首页」，不是建档页——已改判为无基准；登录、注册已在本轮补齐比对。

## 未验证项（与页面无关或跨页面）

- 所有截图来自**演示数据 + 模拟器**，没有一页用真实账号连生产后端跑过；
- 穿戴 BLE 连接、ECG、会员购买、推送通知未实现；
- 本地化 47 条 vs 页面可见文案约 1000 条，且未在真机上逐语言切过 UI。

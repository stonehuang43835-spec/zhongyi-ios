# 三端页面矩阵（Android 基准）

更新时间：2026-12-04
状态：`完成` / `部分` / `未对齐` / `未审计`

> 说明：该矩阵用于逐页验收，不以“改名”作为完成。iOS 列代码完成≠编译通过（Windows 无 Xcode）。

## 首页 / 我的

| Android 页面 | HarmonyOS | iOS | 状态 |
|---|---|---|---|
| MainActivity（首页） | home | HomeTabView | 部分：Harmony 已对齐顺序/天气/我的康养/健康数据；iOS 缺天气/我的康养/上报 |
| ProfileFragment（我的） | meView | ProfileTabView | 未审计：菜单项/顺序仍有差异 |
| DevicesActivity（设备与数据） | devices（已并入 ring） | DevicesView | 部分：Harmony 入口合并；iOS 为服务端设备页 |
| YuchengRingActivity（智能穿戴设备） | ringView | WearableNativeView | 部分：Harmony C16 连接/同步已通，YC/K6/按 MAC 直连缺；iOS 仅代码骨架，未编译 |
| Theme/语言/关于 | settings/about | Settings/About | 未审计 |

## 健康 / 档案

| Android 页面 | HarmonyOS | iOS | 状态 |
|---|---|---|---|
| HealthStatusActivity | healthStatusView | HealthStatusView | 部分：结构接近，未逐按钮核对 |
| HealthAnalysisActivity（体质分析） | constitutionAnalysisView | ConstitutionAnalysisView | 部分：Harmony 有评分/雷达/舌象/AI/建议；iOS 代码有评分/雷达/舌象，未编译 |
| CareFragment（档案） | archiveView | ArchiveTabView | 未审计 |
| RecordsCenterActivity | records | RecordsCenterView | 未审计 |
| HealthArchiveActivity | archive/timeline | HealthArchiveView | 未审计 |
| MetricDetailActivity | metricDetail | MetricDetailView | 未审计 |
| TongueActivity | tongue | TongueView | 未审计 |
| DailyReportActivity | dailyReport | DailyReportView | 未审计 |
| DailyGuidanceActivity | guidance | DailyGuidanceView | 未审计 |
| Checkups/Documents | checkups/documents | Records | 未审计 |
| WomenHealthActivity | women | WomenHealthView | 未审计 |
| EcgMeasureActivity | ecg | 无独立页 | 未对齐 |

## 家庭 / 服务

| Android 页面 | HarmonyOS | iOS | 状态 |
|---|---|---|---|
| Family/Join/Invite | family/inviteJoin | FamilyView/JoinFamilyView | 未审计 |
| MembershipActivity | membership | MembershipView | 未审计 |
| ReferralActivity | referral | ReferralView | 未审计 |
| ServiceHubActivity | serviceHub | ServiceHubView | 未审计 |
| GoalsTasksActivity | goals | GoalsTasksView | 未审计 |
| FollowUpPlanActivity | 无独立页 | 无 | 未对齐 |
| DiseaseStrategyActivity | 无独立页 | 无 | 未对齐 |
| Settings/MonitorSettings | settings/monitor | Settings/MonitorSettingsView | 未审计 |
| ConsentPrivacyActivity | consentPrivacy | PrivacyView/ConsentView | 未审计 |
| About/Install/Legal | about/installHelp | About/Legal | 未审计 |

## 问询 / 语音 / 专业端

| Android 页面 | HarmonyOS | iOS | 状态 |
|---|---|---|---|
| ChatFragment | chatView | ChatTabView | 未审计 |
| VoiceActivity/RealtimeVoice | voiceFull/realtimeVoice | VoiceSheet/RealtimeVoiceClient | 未审计 |
| VoiceHistoryActivity | voiceHistory | ConversationHistoryView | 未审计 |
| ClinicalToolsActivity | clinicalTools | ClinicalToolsView | 未审计 |
| Coach 系列（列表/详情/咨询/工作台） | coaches/coachDetail/... | Coaches/CoachDetail... | 未审计 |
| Escalations | escalations | EscalationsView | 未审计 |
| Membership/TokenCenter | membership/tokenCenter | MembershipView/TokenCenter | 未审计 |
| AvatarCrop | avatarCrop | AvatarView | 未审计 |
| Alert/Anomaly | familyAlerts/anomalyAlert | AlertsView | 未审计 |
| 其他（Backup/HealthConnect/LiveKit/WakeRobot 等） | 部分无 | 部分无 | 未审计 |

## 结论

- 真正逐页完成并验证的只有少数：智能穿戴（部分）、体质分析（部分）、首页（部分）。
- 其余大部分页面仍为“未审计/未对齐”。
- 剩余轮次不足，不能把整个目标标记完成。


## Round 19：我的页安全边界

- 鸿蒙「我的」新增「安全边界与能力说明」入口，弹窗内容对齐 Android：
  - AI 能做什么
  - AI 不做什么
  - 隐私与来源
  - 次按钮「隐私设置」→ 知情同意页
- 构建通过；未重新安装截图。
- 「我的」仍缺：复检计划、语音机器人、我的慢病策略；菜单顺序未完全对齐；iOS 我的页未逐项核对。


## Round 20：iOS 我的页安全边界

- iOS `ProfileTabView` 新增「安全边界与能力说明」入口 + 弹窗，内容对齐 Android（能力/不做什么/隐私与来源）。
- 注意：Android 的「隐私设置」次按钮在 iOS 弹窗中暂未实现（仅“知道了”）；未编译验证（Windows 无 Xcode）。
- 「我的」仍缺（iOS/Harmony）：复检计划、语音机器人、我的慢病策略、菜单顺序完全一致。

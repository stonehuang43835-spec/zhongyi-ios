# iOS 39 页组件采用与细节核对矩阵

统计方式：对 `Features/` 下 39 个页面源码做静态扫描，统计共享组件的实际使用次数。
颜色已由巡检确认 0 处裸色值；组件规格见 [ios-ui-parity-spec.md](ios-ui-parity-spec.md)。

| 页面 | HeroCard | PageHeader | PrimaryButton | GhostButton | Chip | InputField | IconCircle |
|---|---|---|---|---|---|---|---|
| `AboutView.swift` | 3 | 0 | 0 | 0 | 0 | 0 | 0 |
| `AlertsView.swift` | 2 | 1 | 0 | 0 | 1 | 0 | 0 |
| `ArchiveTabView.swift` | 9 | 0 | 0 | 0 | 1 | 0 | 2 |
| `AvatarView.swift` | 2 | 0 | 0 | 1 | 0 | 0 | 0 |
| `ChatTabView.swift` | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `ClinicalToolsView.swift` | 3 | 1 | 3 | 0 | 0 | 0 | 0 |
| `CoachConsultationsView.swift` | 2 | 0 | 0 | 0 | 1 | 0 | 0 |
| `CoachDetailView.swift` | 3 | 0 | 1 | 0 | 0 | 0 | 1 |
| `CoachesView.swift` | 2 | 0 | 0 | 0 | 0 | 0 | 1 |
| `ConsentView.swift` | 2 | 1 | 0 | 2 | 1 | 0 | 0 |
| `ConversationHistoryView.swift` | 2 | 1 | 0 | 0 | 1 | 0 | 0 |
| `DailyGuidanceView.swift` | 2 | 0 | 0 | 1 | 2 | 0 | 0 |
| `DailyReportView.swift` | 2 | 1 | 0 | 0 | 0 | 0 | 0 |
| `DevicesView.swift` | 5 | 0 | 0 | 1 | 1 | 1 | 1 |
| `EscalationsView.swift` | 3 | 0 | 0 | 0 | 1 | 0 | 0 |
| `FamilyView.swift` | 4 | 0 | 0 | 2 | 0 | 0 | 0 |
| `GoalsTasksView.swift` | 4 | 0 | 0 | 1 | 1 | 2 | 0 |
| `HealthArchiveView.swift` | 2 | 0 | 0 | 0 | 0 | 0 | 0 |
| `HealthStatusView.swift` | 6 | 0 | 0 | 2 | 2 | 0 | 0 |
| `HomeTabView.swift` | 2 | 0 | 0 | 0 | 0 | 0 | 0 |
| `InstallGuideView.swift` | 4 | 0 | 0 | 1 | 0 | 0 | 0 |
| `JoinFamilyView.swift` | 1 | 0 | 1 | 1 | 0 | 0 | 0 |
| `LegalView.swift` | 1 | 0 | 0 | 0 | 0 | 0 | 0 |
| `LoginView.swift` | 1 | 0 | 1 | 0 | 0 | 0 | 0 |
| `MembershipView.swift` | 2 | 0 | 0 | 1 | 1 | 0 | 0 |
| `MetricDetailView.swift` | 6 | 0 | 0 | 1 | 0 | 0 | 0 |
| `MonitorSettingsView.swift` | 1 | 1 | 0 | 0 | 0 | 0 | 0 |
| `MyCareView.swift` | 3 | 0 | 0 | 0 | 0 | 0 | 0 |
| `OnboardingView.swift` | 2 | 0 | 1 | 0 | 0 | 4 | 0 |
| `PrivacyView.swift` | 2 | 1 | 0 | 1 | 0 | 0 | 0 |
| `ProfileTabView.swift` | 1 | 0 | 0 | 0 | 0 | 0 | 1 |
| `RecordsCenterView.swift` | 3 | 0 | 0 | 1 | 2 | 0 | 0 |
| `ReferralView.swift` | 5 | 0 | 0 | 1 | 1 | 0 | 0 |
| `RegisterView.swift` | 1 | 0 | 1 | 0 | 0 | 3 | 0 |
| `ServiceHubView.swift` | 1 | 1 | 0 | 0 | 0 | 0 | 1 |
| `ShareCardView.swift` | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `TongueView.swift` | 3 | 0 | 0 | 0 | 1 | 0 | 0 |
| `VoiceCommandView.swift` | 2 | 0 | 1 | 1 | 2 | 0 | 0 |
| `VoiceSheet.swift` | 0 | 0 | 0 | 1 | 0 | 0 | 0 |
| `WomenHealthView.swift` | 4 | 1 | 0 | 0 | 1 | 0 | 0 |

## 结论与待办

- 共享组件（卡片/按钮/输入/chip/图标圆/页面头）规格已按 `NativeUi` 全量对齐；
- 页面内仍存在"手写 Text + system(size:)"的局部排版（Android 同样逐页手写 10–15sp），需要逐页比对；
- 已知功能缺口：今日情况上报表单、电量真实值、天气的城市定位；
- 下一批按流量排序核对：记录中心 → 设备与数据 → 我的 → 会员 → 家庭 → 教练 → 舌象。
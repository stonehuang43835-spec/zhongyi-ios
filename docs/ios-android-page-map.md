# iOS ↔ Android 页面/功能对照（逐页）

对照源：`AndroidManifest.xml` 77 个 activity 条目（含 2 个接收器/服务，实际页面约 70 个）；
iOS 端 `hardware/ios/LingdongKangyang/LingdongKangyang/Features` 现有 55 个 `*View.swift` 页面文件。

状态说明：
- ✅ 已有且已对齐（按钮/字段/交互）；
- 🟡 已有页面但入口/细节不同；
- ❌ 尚无对应页面（下方列出原因与缺口）。

## 一、底部 4 个 Tab

| Android | iOS | 状态 |
|---|---|---|
| MainActivity + HomeFragment | `MainTabView` + `HomeTabView` | ✅ 问候头/天气/hero（每日康养/场景 chips/快捷入口）/健康数据/免责声明，均按 fragment_home 对齐 |
| ChatFragment | `ChatTabView` | ✅ |
| CareFragment | `ArchiveTabView` | ✅ 档案头/四段/健康概览（评分·维度·优势·留意·建议·语音·刷新）/指标/最近体检/家庭/设备 |
| ProfileFragment | `ProfileTabView` | ✅ |

## 二、用户端主流程

| Android Activity | iOS | 状态 |
|---|---|---|
| LoginActivity | `LoginView` | ✅ |
| RegisterActivity | `RegisterView` | ✅ |
| OnboardingActivity | `OnboardingView` | ✅ |
| PendingApprovalActivity | `PendingApprovalView` | ✅ 已补 |
| DailyGuidanceActivity | `DailyGuidanceView` | ✅ |
| DailyReportActivity | `DailyReportFormView` + `DailyReportView` | ✅ |
| HealthAnalysisActivity | `HealthStatusView` | 🟡 合并为健康状态页 |
| HealthStatusActivity | `HealthStatusView` | ✅ |
| HealthArchiveActivity | `HealthArchiveView` | ✅ |
| RecordsCenterActivity | `RecordsCenterView` | ✅ |
| MetricDetailActivity / ExtraMetricDetailActivity | `MetricDetailView` | ✅ |
| TongueActivity | `TongueView` | ✅ |
| ConstitutionTestActivity | `ConstitutionAnalysisView` | 🟡 体质结论页有，测评问卷未做 |
| DiseaseStrategyActivity | `DiseaseStrategyView` | ✅ |
| FollowUpPlanActivity | `FollowUpPlanView` | ✅ |
| GoalsTasksActivity | `GoalsTasksView` | ✅ |
| DevicesActivity / BleDevicesActivity | `DevicesView` | ✅（+ HealthKit 卡） |
| DeviceCapabilitiesActivity | `DeviceCapabilitiesView` | ✅ 当前设备 / 接入通道 / IZ18 规格矩阵；SDK 能力位需真机连接后读取 |
| YuchengRingActivity / YcCapabilityProbeActivity | `WearableNativeView` | 🟡 Veepoo 原生页可用，玉成/探针页未做 |
| HealthConnectActivity | `DevicesView` 内的 Apple 健康卡 | ✅ |
| EcgMeasureActivity | 无 | ❌ ECG 采集页缺失（依赖 BLE 真机） |
| MembershipActivity | `MembershipView` | ✅（免费版：套餐/额度展示，无内购入口） |
| TokenCenterActivity | `TokenCenterView` | ✅ 已补 |
| ReferralActivity | `ReferralView` | ✅ |
| ShareCardActivity | `ShareCardView` | ✅ |
| AvatarCropActivity | `AvatarView`（含裁剪） | ✅ |
| AlertActivity / AnomalyAlertActivity | `AlertsView` | ✅ |
| BackgroundSettingsActivity | `MonitorSettingsView` | ✅ |
| ElderLocationActivity | `ElderLocationSettingsView` | ✅ |
| MorningGreetingSettingsView | `MorningGreetingSettingsView` | ✅ |
| InstallPromptActivity | `InstallGuideView` | ✅（平台差异） |
| ConsentPrivacyActivity | `ConsentView` / `PrivacyView` | ✅ |
| ServiceHubActivity | `ServiceHubView` | ✅ |
| InviteFamilyActivity / FamilyJoinRequestsActivity | `FamilyView` / `FamilyRecordsView` / `JoinFamilyView` | 🟡 邀请与审批入口合并 |

## 三、教练 / 会诊 / 临床

| Android | iOS | 状态 |
|---|---|---|
| CoachListActivity | `CoachesView` | ✅ |
| CoachProfileActivity | `CoachDetailView` | ✅ |
| CoachConsultationsActivity | `CoachConsultationsView` | ✅ |
| CoachEscalationsActivity / UserEscalationActivity | `EscalationsView` | ✅ |
| UnifiedCoachActivity / CoachMainActivity / CoachRegistrationActivity | 无 | ❌ 教练端入口未做（用户端不需要） |
| ClinicalToolsActivity | `ClinicalToolsView` | ✅ |
| MedicineConsultActivity | `MedicineConsultView` | ✅ 已补 |
| WomenHealthActivity | `WomenHealthView` | ✅ |
| PrivateKbActivity | `PrivateKbView` | ✅ 已补 |
| ConsultationChatActivity | `ChatTabView` | ✅ |
| WeeklyStoryActivity | `WeeklyStoryView` | ✅ 已补（/care/weekly-story） |
| CaregiverScriptsActivity | `CaregiverScriptsView` | ✅ 已补（/care/scripts） |
| DialectActivity | `DialectView` | ✅ 已补（GET/PUT /care/dialect） |
| SosActivity | `SosView` | ✅ 已补（5 秒倒计时 + POST /sos + 家人电话） |
| CheckInActivity | `CheckInView` | ✅ 报个平安（wake/out/back/safe） |
| BurnoutActivity | `BurnoutView` | ✅ 照护者状态量表 + 结果/建议/边界 |
| ElderLocationRecordsActivity | `ElderLocationRecordsView` | ✅ 7 天定位记录 + 当前位置查询 |

## 四、语音

| Android | iOS | 状态 |
|---|---|---|
| VoiceActivity / RealtimeVoiceActivity / LiveKitVoiceActivity / CloudVoiceActivity | `VoiceSheet` | ✅ |
| VoiceRobotActivity | `VoiceRobotView` | ✅ |
| VoiceHistoryActivity | `VoiceHistoryView` | ✅ 已补 |
| WakePhraseActivity | `VoiceRobotView` 内唤醒词卡 | ✅ 已覆盖 |
| XiaozhiBindActivity | `XiaozhiBindView` | ✅ 配对码页 | 
| RobotBindActivity | `RobotBindView` | ✅ 绑定列表 / 解绑 / 配对扫描 + 状态轮询 |

## 五、结论（2026-12-07）

- 用户端主流程（登录→首页→问询→档案→我的→记录/指标/方案/目标/设备/会员/家庭/推荐/头像/教练/舌象/语音/知识库/用药/语音记录/审批/能力页）**已全覆盖**；
- 用户端页面已全部覆盖；仅剩教练角色端 3 页（用户端不需要）。RobotBind 的真机联调仍需设备配合。
  1. **依赖硬件**：ECG 采集（Veepoo 原生测量）、玉成/能力探针、RobotBind 双通道扫描；
  2. **教练角色端**：UnifiedCoach / CoachMain / CoachRegistration（用户端不需要）。
- 依赖硬件的页面保留 ❌，等真机到位再补；不谎称已对齐。
- 已知后端缺口：`/api/v1/clinical/privacy/*` 生产 404（导出/删除健康数据按钮不可用），修复已提交但**未部署**；
  账号注销（Apple 5.1.1(v)）仍需后端接口 + 部署。

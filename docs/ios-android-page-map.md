# iOS ↔ Android 页面/功能对照（逐页）

对照源：`hardware/android/app/src/main/java` 下 65 个 Activity / 4 个 Fragment。
iOS 端 `hardware/ios/LingdongKangyang/LingdongKangyang/Features` 现有 50 个页面文件。

状态说明：
- ✅ 已有且已对齐（按钮/字段/交互）；
- 🟡 已有页面但入口/细节不同；
- ❌ 尚无对应页面（下方列出原因与缺口）。

## 一、底部 4 个 Tab

| Android | iOS | 状态 |
|---|---|---|
| MainActivity + HomeFragment | `MainTabView` + `HomeTabView` | ✅ 结构与 NativeUi 数值已对齐 |
| ChatFragment | `ChatTabView` | ✅ |
| CareFragment | `ArchiveTabView` | ✅ |
| ProfileFragment | `ProfileTabView` | ✅ |

## 二、用户端主流程

| Android Activity | iOS | 状态 |
|---|---|---|
| LoginActivity | `LoginView` | ✅ |
| RegisterActivity | `RegisterView` | ✅ |
| OnboardingActivity | `OnboardingView` | ✅ |
| PendingApprovalActivity | 无独立页 | ❌ 家庭审批等待页缺失（iOS 走接口报错提示） |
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
| DeviceCapabilitiesActivity | 无独立页 | ❌ 设备能力矩阵页缺失 |
| YuchengRingActivity / YcCapabilityProbeActivity | `WearableNativeView` | 🟡 Veepoo 原生页可用，玉成/探针页未做 |
| HealthConnectActivity | `DevicesView` 内的 Apple 健康卡 | ✅ |
| EcgMeasureActivity | 无 | ❌ ECG 采集页缺失（依赖 BLE 真机） |
| MembershipActivity | `MembershipView` | ✅（+ StoreKit 订阅卡） |
| TokenCenterActivity | 会员页内额度区 | 🟡 未做独立「额度中心」 |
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
| MedicineConsultActivity | 无 | ❌ 用药咨询独立页缺失 |
| WomenHealthActivity | `WomenHealthView` | ✅ |
| PrivateKbActivity | 无 | ❌ 私人知识库页缺失 |
| ConsultationChatActivity | `ChatTabView` | ✅ |

## 四、语音

| Android | iOS | 状态 |
|---|---|---|
| VoiceActivity / RealtimeVoiceActivity / LiveKitVoiceActivity / CloudVoiceActivity | `VoiceSheet` | ✅ |
| VoiceRobotActivity | `VoiceRobotView` | ✅ |
| VoiceHistoryActivity | 无独立页 | ❌ 语音历史页缺失 |
| WakePhraseActivity | 无 | ❌ 唤醒词设置页缺失（iOS 有 `WakeWordService`，无 UI） |
| XiaozhiBindActivity / RobotBindActivity | 无 | ❌ 小智语音设备绑定页缺失（涉及设备端配对） |

## 五、本轮结论

- 用户端主流程（登录→首页→问询→档案→我的→记录/指标/方案/目标/设备/会员/家庭/推荐/头像/教练/舌象/语音）**已全覆盖**；
- 仍缺 10 个页面，分为两类：
  1. **有明确业务价值、可独立补**：额度中心、语音历史、唤醒词设置、用药咨询、待审批页；
  2. **依赖硬件或教练端**：ECG 采集、设备能力、玉成/探针、小智绑定、教练注册页。
- 下一轮先补第 1 类（不依赖新硬件），第 2 类在真机/硬件到位后再补，并在清单保留 ❌ 标记，不谎称已对齐。

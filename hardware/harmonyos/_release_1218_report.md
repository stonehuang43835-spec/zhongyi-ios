# 鸿蒙 1.2.18 最终交付报告（2026-11-28）

## 版本
- versionName `1.2.18` / versionCode `1002018` / buildVersion `20`（AppScope/app.json5，未 bump）
- 构建：clean build → release assembleHap → `scripts/build-release-app.ps1` 签名 → hap-sign-tool verify-app
- 结果：`verify: Verify success` / `verify-app success`（日志 `_build_1218_final_clean.log`、`_build_1218_final_release.log`）

## 交付产物（hardware/harmonyos/）
| 文件 | 大小 | SHA256 |
|---|---|---|
| lingdong-kangyang-harmonyos-1.2.18.hap | 9,021,352 B | `699AEA9402151D9F02B0E9121EEC7079BB1EBDD9CAE3A7A4FE9BBC0A397454A1` |
| lingdong-kangyang-harmonyos-1.2.18.app | 3,003,735 B | `AAE7588140595C9310115BC48F7F82F7C5C764C27D887734854AB6D9377EF54A` |

- APP 内嵌 HAP 校验：`entry-default.hap` 9,021,352 B / SHA `699AEA94…54A1`，与独立签名 HAP **MATCH=True**。
- 构建校验日志：`_build_1218_final_clean.log`（clean BUILD SUCCESSFUL）、`_build_1218_final_release.log`（BUILD SUCCESSFUL + verify-app success）。

## 页面清单对照（Android 46 Activity + 4 Fragment）
鸿蒙 `Index.ets` 共 **65 个页面 View**（`_verify/views_1218.txt`）。逐项映射（节选关键）：
- 主容器/五 Tab：MainActivity/HomeFragment/ChatFragment/CareFragment/ProfileFragment → homeView/chatView/recordsView/meView
- 健康：HealthStatusActivity→healthStatusView；MetricDetail+ExtraMetricDetail→metricDetailView（合并等价）；RecordsCenterActivity→recordsView；HealthArchiveActivity→archiveView；DailyGuidanceActivity→guidanceView；DailyReportActivity→dailyReportView；TongueActivity→tongueView；Tongue datasets→tongueDatasetsView；GoalsTasksActivity→goalsView；Devices/DeviceCapabilities→devicesView/deviceCapabilitiesView
- 设备：YuchengRingActivity→ringView（C16/IZ18 已真机 PASS）
- 会员：MembershipActivity+TokenCenterActivity→membershipView（合并等价，TOKEN 真实接口）
- 语音/老人：VoiceActivity→voiceFullView；老人模式→elderHomeView
- 账号：Login/Register/Onboarding→loginView/registerView/onboardingView
- 家庭：InviteFamily/JoinFamily/FamilyJoinRequests→familyView/inviteJoinView/inviteReviewView；ReferralActivity→referralView
- 临床：ClinicalToolsActivity→clinicalToolsView；Clinical/SOAP/Mental/Women/ECG→clinicalView/soapView/mentalView/womenView/ecgView
- 专业服务：Coach 系列→coachesView/coachDetailView/coachConsultationsView/coachConsultationDetailView/coachRegistrationView；UnifiedCoach/UnifiedUser→unifiedCoachView/unifiedUserView；Escalations→escalationListView
- 统一服务：ServiceHubActivity→serviceHubView
- 隐私：ConsentPrivacyActivity→consentPrivacyView；AnomalyAlert→anomalyAlertView/familyAlertsView；BackgroundSettings→monitorView/morningSettingsView
- 其他：History→historyView；Timeline→timelineView；Trends→trendsView；InstallPrompt 等价→installHelpView；PendingApproval→pendingHomeView；AvatarCrop→avatarCropView；分享卡→shareCardView
- 说明：`BaseActivity` 为基类无页面；`ExtraMetricDetailActivity`/`TokenCenterActivity`/部分 User*/Consultation 页面为合并等价入口（功能在对应 View 内），**无缺页**（如后续发现差异单列）。

## 页面对应新增（本轮补缺 6 页）
avatarCropView（头像裁剪+真实上传）、clinicalToolsView（12 工具）、serviceHubView（6 组 27 入口）、coachRegistrationView（真实 /professional/profile）、escalationListView（真实 /clinical/escalations）、consentPrivacyView（真实同意历史/版本）、unifiedCoachView/unifiedUserView、shareCardView。

## 服务层交付清单
- `services/Api.ets`：DailyGuidance slot 字段
- `services/VoiceCommand.ets`：语音指令（mock 演示语义，真实接口待后端）
- `services/ConsentApi.ets`：同意版本/历史
- `services/AvatarApi.ets`：头像 multipart 上传
- `services/MembershipUi.ets`：会员权益卡 helper
- `services/ProfessionalApi.ets`：康养师注册/工单（PATCH 用 rcp）
- `services/RingAutoSync.ets`：自动同步门控/退避/handler
- `services/TokenApi.ets`：TOKEN 产品/状态/订单/支付/402 helper
- `services/PageCatalog.ets`：临床工具/服务入口静态清单

## 运行期证据状态
- **鸿蒙真机按用户要求断开**：本轮最终包未安装真机；运行期证据标「**待用户一次性验收**」。
- 已冻结的历史真机证据（1.2.18 早期包）：C16 数据链路 PASS（heart_rate=68/spo2=96/步数/距离/卡路里/睡眠入库；temperature 未返回；BP/HRV/压力/ECG unsupported；`_scratch/harmony_device_verify/c16/all_metrics/C16_SUPPORT_MATRIX.md`）、自动刷新/超额弹层/分享卡前的 UI 验证截图在 `_scratch/harmony_device_verify/evidence/`。
- 头像/教练/工单/TOKEN/同意历史/语音等新页运行期**未装真机验证**，代码编译通过、接口路径为真实后端契约，待一次性验收。

## 约束遵守
- 只改 HarmonyOS；未改 Android/后端；未 bump 版本；未安装真机；未登出/未清数据；未发布线上清单。

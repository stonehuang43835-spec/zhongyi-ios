# 逐页一致性审计（Android ↔ Harmony，2026-12-12 v3）

> 基准 Android `1.5.474 / 507`；比对范围 = **整个鸿蒙 ets 源码树**（不只 Index.ets）。
> v1 直接比字面中文得 28.5%，**该数字不代表不一致**：大量差异属合理平台差异（Android「自启动/电池不优化」在 HarmonyOS 无对应机制）。
> v3 把差异分三类：**功能性动作缺失（真实缺口）** / 运行时提示差异 / 说明文案差异。

## 总览

- 参与比对页面：**84**
- **真实缺口（功能动作缺失 ≥2 或无对应页）：38**
- 仅运行时提示差异：29（各端措辞可不同，不算缺口）
- 其余为说明文案差异

## 真实缺口

| 页面 | 路由 | Harmony view | 缺失功能项 |
|---|---|---|---|
| BaseActivity | - | **(无)** | 开始授权、授权康养功能权限 |
| CareFragment | - | **(无)** | 停止解读、查看完整档案、查看提醒、查看设备与数据、选择文档类型 |
| ChatFragment | - | **(无)** | - |
| ClinicalToolsActivity | clinicalTools | clinicalToolsView | 查看结果、生成记录、重新填写、重新提交 |
| CloudVoiceActivity | voiceFull | voiceFullView | 停止唤醒、去确认、开启“小安”唤醒 |
| CoachEscalationsActivity | escalations | escalationListView | 保存备注、关闭后该工单不再计入待处理；可写一条处理结论。、开始处理、添加处理备注 |
| CoachListActivity | coaches | coachesView | 提交并开始沟通、选择一位康养师，写下你想了解的情况。、重新加载 |
| CoachProfileActivity | coachDetail | coachDetailView | 开启后会在工作台显示在线状态、提交认证前请填写个人简介、提交认证前请填写从业年限（至少 1 年）、提交认证前请填写手机号、提交认证前请填写擅长领域 |
| CommunicationRecordsActivity | communication | communicationView | 分享沟通记录、分享这段沟通 |
| ConsentPrivacyActivity | consentPrivacy | consentPrivacyView | 删除健康数据、删除结果、删除请求已完成、删除请求已完成。、导出已完成 |
| ConstitutionTestActivity | constitutionTest | constitutionTestView | 查看分析、重新填写 |
| DevicesActivity | devices | devicesView | 去完善资料、添加新设备、解绑后这台设备将不再向「、解绑并清除历史数据、重新加载 |
| EcgMeasureActivity | ecg | ecgView | 分享/保存图片、分享心电图报告、重新测量、重新生成 AI 解读 |
| FirstCheckActivity | firstCheck | firstCheckView | 开始首检、重新开始 |
| GoalsTasksActivity | goals | goalsView | 保存目标、去完善资料、重新加载 |
| HealthAnalysisActivity | constitutionAnalysis | constitutionAnalysisView | 去上报今天的情况、去测体质、查看今日方案、重新测体质 |
| HealthArchiveActivity | archive | archiveView | 去完善档案、查看今日明细、查看明细 |
| HistoryActivity | voiceHistory | voiceHistoryView | 删除问询记录、重新加载 |
| HomeFragment | home | **(无)** | 删除这条提醒？、同步 %1$s、同步中，请稍候…、查看今日方案、添加提醒 |
| InstallPromptActivity | installHelp | installHelpView | 去授权、立即安装 |
| InviteFamilyActivity | inviteJoin | inviteJoinView | 分享邀请、去完善资料、生成邀请码、重新加载 |
| MainActivity | home | **(无)** | 去开启 |
| MembershipActivity | membership | membershipView | 查看套餐额度使用、TOKEN 余额与购买记录、重新加载 |
| MetricDetailActivity | metricDetail | metricDetailView | 保存校准、重新校准 |
| OnboardingActivity | onboarding | onboardingView | 恢复中、重新加载 |
| PermissionSetupActivity | PLATFORM | **(无)** | - |
| PrivateKbActivity | privateKb | privateKbView | 上传资料、分享文件、删除私库资料 |
| ProfileFragment | me | **(无)** | 关闭语音播报、开启语音播报、查看会员套餐与剩余额度、生成每日/每周健康成果卡，保存或分享给家人 |
| RecordsCenterActivity | familyRecords | familyRecordsView | 上传体检报告或手工录入体检、上传健康档案、上传报告 / 病历、上传病历、检查单、报告等、下载 App： |
| ReferralActivity | referralPack | referralPackView | 分享就医转介单、分享给家人或医生 |
| RobotBindActivity | robotBind | robotBindView | 解绑灵动机器人、重新加载、重新扫码 |
| UnifiedCoachActivity | unifiedCoach | unifiedCoachView | 查看用户咨询、进入会话与给出建议、重新加载 |
| UnifiedUserActivity | unifiedUser | unifiedUserView | 上传体检 / 检查报告、保存并进入康养空间、删除申请已处理、导出一份不含 token 的数据副本。、导出我的数据 |
| UserConsultationsActivity | coachConsultations | coachConsultationsView | 去看康养师、查看进展与回复、重新加载 |
| VoiceRobotActivity | voiceRobot | voiceRobotView | 下载离线语音包（约 121MB）、停止唤醒、关闭离线语音、开启“小安”唤醒、开启后到点播报 2 次；关闭只发通知，不播报。 |
| XiaozhiBindActivity | robotBind | robotBindView | 绑定模式、选择家庭成员、重新加载 |
| YcCapabilityProbeActivity | PLATFORM | **(无)** | 重新连接并读取 |
| YuchengRingActivity | ring | ringView | 同步不及时、立即读取并同步、解绑旧设备、解绑智能穿戴设备（释放给其他账户）、选择要绑定的智能穿戴设备 |

### BaseActivity → `` / `无页`

缺失功能项：
- 开始授权
- 授权康养功能权限

### CareFragment → `` / `无页`

缺失功能项：
- 停止解读
- 查看完整档案
- 查看提醒
- 查看设备与数据
- 选择文档类型

### ChatFragment → `` / `无页`

### ClinicalToolsActivity → `clinicalTools` / `clinicalToolsView`

缺失功能项：
- 查看结果
- 生成记录
- 重新填写
- 重新提交

### CloudVoiceActivity → `voiceFull` / `voiceFullView`

缺失功能项：
- 停止唤醒
- 去确认
- 开启“小安”唤醒

### CoachEscalationsActivity → `escalations` / `escalationListView`

缺失功能项：
- 保存备注
- 关闭后该工单不再计入待处理；可写一条处理结论。
- 开始处理
- 添加处理备注

### CoachListActivity → `coaches` / `coachesView`

缺失功能项：
- 提交并开始沟通
- 选择一位康养师，写下你想了解的情况。
- 重新加载

### CoachProfileActivity → `coachDetail` / `coachDetailView`

缺失功能项：
- 开启后会在工作台显示在线状态
- 提交认证前请填写个人简介
- 提交认证前请填写从业年限（至少 1 年）
- 提交认证前请填写手机号
- 提交认证前请填写擅长领域
- 提交认证前请至少填写一个服务案例
- 提交认证前请至少填写一条从业经历
- 提交认证前请至少填写一条荣誉
- 重新提交认证

### CommunicationRecordsActivity → `communication` / `communicationView`

缺失功能项：
- 分享沟通记录
- 分享这段沟通

### ConsentPrivacyActivity → `consentPrivacy` / `consentPrivacyView`

缺失功能项：
- 删除健康数据
- 删除结果
- 删除请求已完成
- 删除请求已完成。
- 导出已完成
- 导出我的数据
- 导出结果
- 重新加载
- 重新同意

### ConstitutionTestActivity → `constitutionTest` / `constitutionTestView`

缺失功能项：
- 查看分析
- 重新填写

### DevicesActivity → `devices` / `devicesView`

缺失功能项：
- 去完善资料
- 添加新设备
- 解绑后这台设备将不再向「
- 解绑并清除历史数据
- 重新加载

### EcgMeasureActivity → `ecg` / `ecgView`

缺失功能项：
- 分享/保存图片
- 分享心电图报告
- 重新测量
- 重新生成 AI 解读

### FirstCheckActivity → `firstCheck` / `firstCheckView`

缺失功能项：
- 开始首检
- 重新开始

### GoalsTasksActivity → `goals` / `goalsView`

缺失功能项：
- 保存目标
- 去完善资料
- 重新加载

### HealthAnalysisActivity → `constitutionAnalysis` / `constitutionAnalysisView`

缺失功能项：
- 去上报今天的情况
- 去测体质
- 查看今日方案
- 重新测体质

### HealthArchiveActivity → `archive` / `archiveView`

缺失功能项：
- 去完善档案
- 查看今日明细
- 查看明细

### HistoryActivity → `voiceHistory` / `voiceHistoryView`

缺失功能项：
- 删除问询记录
- 重新加载

### HomeFragment → `home` / `无页`

缺失功能项：
- 删除这条提醒？
- 同步 %1$s
- 同步中，请稍候…
- 查看今日方案
- 添加提醒

### InstallPromptActivity → `installHelp` / `installHelpView`

缺失功能项：
- 去授权
- 立即安装

### InviteFamilyActivity → `inviteJoin` / `inviteJoinView`

缺失功能项：
- 分享邀请
- 去完善资料
- 生成邀请码
- 重新加载

### MainActivity → `home` / `无页`

缺失功能项：
- 去开启

### MembershipActivity → `membership` / `membershipView`

缺失功能项：
- 查看套餐额度使用、TOKEN 余额与购买记录
- 重新加载

### MetricDetailActivity → `metricDetail` / `metricDetailView`

缺失功能项：
- 保存校准
- 重新校准

### OnboardingActivity → `onboarding` / `onboardingView`

缺失功能项：
- 恢复中
- 重新加载

### PermissionSetupActivity → `PLATFORM` / `无页`

### PrivateKbActivity → `privateKb` / `privateKbView`

缺失功能项：
- 上传资料
- 分享文件
- 删除私库资料

### ProfileFragment → `me` / `无页`

缺失功能项：
- 关闭语音播报
- 开启语音播报
- 查看会员套餐与剩余额度
- 生成每日/每周健康成果卡，保存或分享给家人

### RecordsCenterActivity → `familyRecords` / `familyRecordsView`

缺失功能项：
- 上传体检报告或手工录入体检
- 上传健康档案
- 上传报告 / 病历
- 上传病历、检查单、报告等
- 下载 App：
- 分享健康档案
- 分享这份健康档案
- 去完善资料
- 查看完整报告原文（已随档案保存）
- 添加家庭成员
- 选择文件类型
- 重新加载
- 重新解析这份报告

### ReferralActivity → `referralPack` / `referralPackView`

缺失功能项：
- 分享就医转介单
- 分享给家人或医生

### RobotBindActivity → `robotBind` / `robotBindView`

缺失功能项：
- 解绑灵动机器人
- 重新加载
- 重新扫码

### UnifiedCoachActivity → `unifiedCoach` / `unifiedCoachView`

缺失功能项：
- 查看用户咨询、进入会话与给出建议
- 重新加载

### UnifiedUserActivity → `unifiedUser` / `unifiedUserView`

缺失功能项：
- 上传体检 / 检查报告
- 保存并进入康养空间
- 删除申请已处理
- 导出一份不含 token 的数据副本。
- 导出我的数据
- 开始 GAD-7
- 开始 PHQ-9
- 查看预防保健建议
- 添加家庭成员
- 选择这个套餐
- 重新加载

### UserConsultationsActivity → `coachConsultations` / `coachConsultationsView`

缺失功能项：
- 去看康养师
- 查看进展与回复
- 重新加载

### VoiceRobotActivity → `voiceRobot` / `voiceRobotView`

缺失功能项：
- 下载离线语音包（约 121MB）
- 停止唤醒
- 关闭离线语音
- 开启“小安”唤醒
- 开启后到点播报 2 次；关闭只发通知，不播报。

### XiaozhiBindActivity → `robotBind` / `robotBindView`

缺失功能项：
- 绑定模式
- 选择家庭成员
- 重新加载

### YcCapabilityProbeActivity → `PLATFORM` / `无页`

缺失功能项：
- 重新连接并读取

### YuchengRingActivity → `ring` / `ringView`

缺失功能项：
- 同步不及时
- 立即读取并同步
- 解绑旧设备
- 解绑智能穿戴设备（释放给其他账户）
- 选择要绑定的智能穿戴设备

## 仅运行时提示差异（参考，不需要改）

- `AvatarCropActivity`：2 条提示语措辞不同，例如 保存裁剪结果失败：、读取图片失败：
- `BurnoutActivity`：4 条提示语措辞不同，例如 正在读取题目…、计算失败：、题目读取失败，稍后再试。
- `CaregiverScriptsActivity`：3 条提示语措辞不同，例如 正在读取话术…、话术暂时读取失败，稍后再试。、话术读取失败：
- `CheckInActivity`：1 条提示语措辞不同，例如 正在告诉家人…
- `CoachConsultationsActivity`：7 条提示语措辞不同，例如 咨询会话模块正在接入，请稍后重试、咨询加载失败、咨询已结束，最终建议已保存
- `DailyGuidanceActivity`：4 条提示语措辞不同，例如 你正在用药（、分析失败，请稍后重试、打开问询失败，请返回首页重试
- `DailyReportActivity`：5 条提示语措辞不同，例如 已保存 · 今天饮食提醒、正在准备… %1$d%%、正在编辑今日上报。
- `DeviceCapabilitiesActivity`：1 条提示语措辞不同，例如 支持的功能才会显示对应入口，避免把不支持的功能写死在页面里。
- `DevicePwdSetupActivity`：2 条提示语措辞不同，例如 写入设备失败：、正在写入设备，请保持设备靠近…
- `ElderLocationActivity`：3 条提示语措辞不同，例如 关闭后停止本机记录，不再提醒家人；已保存的历史移动记录仍保留，可联系管理员删除。、正在读取家庭成员…、读取成员失败：
- `ElderLocationRecordsActivity`：2 条提示语措辞不同，例如 正在读取外出记录…、读取外出记录失败：{e}
- `ExtraMetricDetailActivity`：2 条提示语措辞不同，例如 未登录，无法读取指标、正在加载… %1$d%%
- `FamilyCareActivity`：2 条提示语措辞不同，例如 留言读取失败：、节日读取失败：
- `FamilyJoinRequestsActivity`：1 条提示语措辞不同，例如 正在读取申请…
- `GeofenceActivity`：3 条提示语措辞不同，例如 围栏读取失败：、正在读取围栏…、添加失败：
- `HealthStatusActivity`：6 条提示语措辞不同，例如 AI 正在综合档案、体检与可穿戴数据… %1$d%%、分析失败，请稍后重试、刷新失败，已保留最近一次记录
- `JoinFamilyActivity`：5 条提示语措辞不同，例如 加入失败：、已提交加入「、正在提交申请…
- `LiveLocationActivity`：6 条提示语措辞不同，例如 实时查询失败：、成员读取失败：、正在请求
- `LoginActivity`：5 条提示语措辞不同，例如 康养师登录失败：服务未返回登录凭证、登录信息格式有误、登录失败，请稍后重试
- `MedicineConsultActivity`：4 条提示语措辞不同，例如 例如：这个药有什么用处？适合我现在的情况吗？能和正在吃的药一起吃吗？、暂时没有生成建议，请稍后再试。、正在识别药盒/说明书并核对档案…
- `PendingApprovalActivity`：3 条提示语措辞不同，例如 你通过家庭邀请注册，加入申请已提交。家庭创建者审核通过前，首页功能暂不可用；审核结果会自动检测。、状态查询失败：、状态：审核已通过，正在进入首页…
- `PrivacyActivity`：2 条提示语措辞不同，例如 状态读取失败，稍后再试。、状态读取失败：
- `RealtimeVoiceActivity`：3 条提示语措辞不同，例如 实时语音连接失败，请稍后重试、正在实时收音。说完一句会自动理解并回答；再次唤醒或关闭页面结束。、正在连接实时语音…
- `RegisterActivity`：9 条提示语措辞不同，例如 提交信息格式有误、正在创建…、正在校验家庭邀请…
- `ShareCardActivity`：3 条提示语措辞不同，例如 保存或分享失败，请稍后重试、图片已保存到相册、正在生成分享卡…

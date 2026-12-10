# HarmonyOS ↔ Android 全页面/UI/功能 Parity 梳理（2026-11-29）

> 目标：HarmonyOS 所有页面、入口、按钮、字段、空态/错误态、文案、语言与 Android 100% 一致。
> 本表先做“程序/入口级”梳理；视觉像素级 parity 必须逐页真机并排截图后勾选，当前仅部分页面完成真机验收。

## 1. 梳理方法

- Android 页面来源：`hardware/android/app/src/main/AndroidManifest.xml` 的 Activity 清单。
- HarmonyOS 页面来源：`entry/src/main/ets/pages/Index.ets` 的 `page === '...'` 路由与对应 `@Builder View()`。
- 状态定义：
  - ✅ 入口/核心功能已在 Harmony 实现并有真机或代码验证；
  - 🟡 入口存在，但布局/字段/空错态或交互未逐项对齐；
  - ❌ Android 有、Harmony 无独立实现（可能被合并到其它页）；
  - ⚪ Android 专属（安装/系统级页面），Harmony 不适用。

## 2. 页面映射矩阵

| Android Activity | Harmony 路由 | 状态 | 差异/待办 |
|---|---|---|---|
| LoginActivity | login | 🟡 | 登录/连接设置入口存在；逐字段、错误态待并排 |
| RegisterActivity | register | 🟡 | 注册/邀请码/家庭模式待逐字段比对 |
| MainActivity（首页/问询/档案/我的） | home/chat/records/me | 🟡 | 四 tab 有；首页卡片顺序、字体/间距/按钮待像素级对齐 |
| VoiceActivity | voiceFull | 🟡 | 语音页有；按住说话/文字提问/结果卡待对齐 |
| ServiceHubActivity | serviceHub | ✅/🟡 | 1.2.33 起“全部服务”跳 serviceHub；1.2.37 分组/入口按 Android 重构（我的康养/问询与康养/健康管理/安全与隐私/康养师工作台）；待设备重连复测 |
| OnboardingActivity | onboarding | ✅ | 四步向导已完成真机提交闭环；字段布局待并排 |
| RecordsCenterActivity | records | 🟡 | 体检/文档/历史/目标/时间线/趋势入口存在；概览卡样式待对齐 |
| GoalsTasksActivity | goals | 🟡 | 入口有；任务/目标字段/空态待逐项 |
| BleDevicesActivity/DevicesActivity | devices/ring | 🟡 | 设备/戒指页有；BLE 扫描/连接按钮文案待对齐 |
| HealthConnectActivity | devices/serviceHub | ❌/🟡 | 无独立 Health Connect 页；需确认是否合并 |
| InviteFamilyActivity/JoinFamilyActivity | inviteJoin/inviteLanding | 🟡 | 邀请加入入口有；邀请码/家庭模式字段待比对 |
| FamilyJoinRequestsActivity | inviteReview | 🟡 | 加入申请审核页有；列表字段/操作待比对 |
| MembershipActivity | membership | 🟡 | 会员中心有；套餐卡/额度/购买按钮布局待像素级 |
| TokenCenterActivity | tokenCenter | ✅/🟡 | 1.2.36 新增独立 TOKEN 中心（余额/5 档/流水/刷新），真机验证；Android 入口路径需继续对齐 |
| CoachListActivity | coaches | 🟡 | 康养师列表有；筛选/详情入口待对齐 |
| UserConsultationsActivity/ConsultationChatActivity | coachConsultations/consultationDetail | 🟡 | 咨询列表/详情有；聊天 UI/状态待对齐 |
| ClinicalToolsActivity | clinicalTools | 🟡 | 入口有；工具表单字段待对齐 |
| HistoryActivity | history | 🟡 | 历史记录页有；分页/筛选待对齐 |
| ConsentPrivacyActivity | consentPrivacy | ✅ | 已修复“我的→知情同意与安全”误跳关于页；状态/同意/撤销真机可见 |
| CoachEscalationsActivity | escalations | 🟡 | 升级工单页有；角色/操作待对齐 |
| CoachProfileActivity | coachDetail | 🟡 | 康养师详情有；资料字段待对齐 |
| CoachRegistrationActivity | coachRegistration | ✅/🟡 | 页面有；403 错误已改友好提示；表单字段待对齐 |
| CoachConsultationsActivity | coachConsultations/coachConsultationPro | 🟡 | 用户咨询列表已有；1.2.42 专业端列表/详情/回复/结束软件级实现，真机未连运行期未验证 |
| TongueActivity | tongue | 🟡 | 舌象观察入口有；页面因早晨弹窗未进入，待真机复测 |
| HealthArchiveActivity | archive | ✅ | P0 闪退已修复；评分/统计/空态真机通过 |
| UserEscalationActivity | escalations | 🟡 | 用户升级工单需独立入口/字段确认 |
| UnifiedUserActivity | unifiedUser | 🟡 | 入口有；字段/权限待对齐 |
| UnifiedCoachActivity | unifiedCoach | 🟡 | 入口有；专业端功能待对齐 |
| CoachMainActivity（专业端主界面） | coachMain | 🟡 | 1.2.39 新增软件级工作台（身份/认证/咨询统计/工单统计/入口）；1.2.40 康养师身份登录直达；真机未连运行期未验证；专业端咨询详情/工单操作待补齐 |
| YuchengRingActivity | ring | 🟡 | 戒指页有；BLE 连接/静息测量按钮待逐项 |
| HealthStatusActivity | healthStatus | ✅ | 真机综合分/维度/空态通过；布局待像素级 |
| DeviceCapabilitiesActivity | deviceCaps | 🟡 | 入口有；能力位展示待对齐 |
| WomenHealthActivity | women | 🟡 | 入口有；周期/预测字段待对齐 |
| EcgMeasureActivity | ecg | 🟡 | 入口有；测量流程待对齐 |
| MetricDetailActivity/ExtraMetricDetailActivity | metricDetail | 🟡 | 血压/睡眠真机空态通过；周月分析/AI 追问待逐项 |
| DailyReportActivity | dailyReport | 🟡 | 今日上报页有；字段/保存态待对齐 |
| InstallPromptActivity | installHelp | ⚪/🟡 | Android 升级提示页；Harmony 安装帮助不等价 |
| AnomalyAlertActivity | anomalyAlert | 🟡 | 健康预警页有；规则/详情待对齐 |
| BackgroundSettingsActivity | monitor | 🟡 | 后台监测入口有；开关/权限说明待对齐 |
| DailyGuidanceActivity | guidance | 🟡 | 完整准则页有；排版/轮播待对齐 |
| AvatarCropActivity | avatarCrop | 🟡 | 头像裁剪页有；选择/旋转/保存待对齐 |
| ReferralActivity | referral | 🟡 | 推荐有礼页有；邀请码/积分字段待对齐 |
| PendingApprovalActivity | pendingHome | 🟡 | 待审核首页有；状态/返回逻辑待对齐 |
| ShareCardActivity | shareCard | ✅/🟡 | 分享卡真机页面通过；生成图片/保存/分享行为待逐项 |
| CloudVoiceActivity | voiceFull | 🟡 | 云语音页有；权限/Battery 提示/录音链路待对齐 |
| WakePhraseActivity | wakePhrase | ✅ | 真机默认值/两行输入/保存/恢复默认/云端同步通过 |
| VoiceHistoryActivity | voiceHistory | ✅ | 真机页面/空态/接口调用通过；列表字段待丰富 |
| — | family/familyAlerts/shareCard/trends/history 等 | ✅/🟡 | Harmony 额外页面；部分真机通过 |
| — | installHelp | ⚪ | Harmony 安装帮助，Android 无对应/或仅升级引导 |
| — | modelSettings/settings | 🟡 | Harmony 设置页承载语言/戒指/提醒/模型/检查更新；Android 分散在 My 菜单，需统一入口策略 |

## 3. 已修复的明确差异（本轮及近期）

1. 历史健康档案 `risk_cap=null` → `TypeError: Cannot read property level of null` 闪退（1.2.28）。
2. 四步向导空身高/体重提交 422；修复后 completed=true、member 落库（1.2.30）。
3. 康养师注册普通用户显示原始 HTTP 403 JSON；改为友好提示（1.2.31）。
4. 我的→知情同意与安全 误跳“关于”页；改为 consentPrivacy 并刷新状态（1.2.32）。
5. “全部服务”误跳 settings；改为 serviceHub，真机通过“全部服务/健康服务”页（1.2.33）。
6. “我的”菜单顺序/多余行修正：移除分享/语音记录独立行，顺序对齐 Android；分享入口移至首页 hero，语音记录移至语音问询页（1.2.34 真机验证）。
6. 自定义唤醒词云同步、语音记录历史、VoiceCommand 真实 API、`/sync` 轮询已补齐。

## 4. 当前明确未对齐（优先修）

### P0/P1
- Harmony 无专业端（CoachMain/CoachProfile/CoachConsultations/CoachEscalations 专业侧登录与工作台）。
- TokenCenter 独立页缺失（Android 我的→会员→TOKEN 中心可直达）。
- “我的”菜单顺序已按 Android 对齐：会员/历史健康档案/记录/每日问候/唤醒词/推荐/知情同意/设备/戒指/全部服务/语言/关于/退出；分享健康成果移到首页 hero，语音记录移到语音问询页右上角（1.2.34 真机验证）。
- “全部服务”在 Android 打开 ServiceHubActivity，Harmony 当前跳 settings，需统一为服务中台或确认两者合并。
- HealthConnect/BackgroundSettings/InstallPrompt/ExtraMetricDetail 等 Android 页在 Harmony 是否合并需产品确认并落地。

### P1 UI/字段
- 首页、问询、档案、我的、会员、指标详情、健康状态、家庭/分享、语音页的间距/字号/卡片顺序/按钮文案尚未逐页像素级并排。
- 各页空态/错误态文案需 10 语言对齐。

## 5. 下一步执行顺序

1. 先做“我的”菜单顺序/入口与 Android 一致（含 TokenCenter/全部服务）；
2. 补专业端登录/工作台或明确 Harmony 不支持并产品确认；
3. 逐页真机并排截图，按本矩阵把 🟡 改为 ✅ 或 ❌ 并修复；
4. 全部文案同步 Harmony base+9 语言、Android 11 目录、Web 10 语言、后端语音文案；
5. 全端 P0 清零、发布清单签字。

> 本矩阵不宣称 100% 一致；未并排验收的页面均不得标 ✅。

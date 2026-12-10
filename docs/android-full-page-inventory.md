# Android 全页面清单与 100% 一致性门禁（Android / HarmonyOS / Web / iOS）

> 用户强制要求（2026-11-28）：“不仅仅是自动更新，是**全页面、全功能、全布局 100% 和安卓一样**，将来 iOS 也是如此。”
> 本文件是唯一页面清单与发布门禁；Android 当前实现（1.5.188/222）为参考基准。任何页面/功能/布局/文案/交互在其它端必须同构，不允许“少做一点/先做简版”。

## 1. 页面清单（Android 46 Activity + 4 Fragment，按优先级）

### P0 核心用户路径（必须 100% 对齐，P0 未清零禁止宣称一致/发布）
| Android 页面 | 功能 | Harmony 现状 | Web 现状 | iOS 规范 |
|---|---|---|---|---|
| MainActivity（4 Tab 容器） | 今日/问询/档案/我的 + 中央语音 | 已 | 已 | 待接 |
| HomeFragment（今日） | 问候/Hero 准则/快捷入口/健康数据 10 卡/今日上报/陪伴/行动卡 | 1:1 已做，自动刷新收尾 | 同 IA | 待接 |
| ChatFragment（问询） | 默认问题/气泡/语音/附件/历史/402 引导 | 1:1 已做 | 同 IA | 待接 |
| CareFragment（档案） | 账号 hero/综合概览/4 Tab/三小卡/最近体检/家庭/设备/更多入口 | 1:1 已做，overview 回填复测 | 13 Tab 同 IA | 待接 |
| ProfileFragment（我的） | 账号/家庭/会员/服务菜单/智能穿戴/全部服务/语言/退出 | 1:1 已做 | 同 IA | 待接 |
| HealthStatusActivity | 健康分/风险/维度/AI 解读/光电免责 | 部分（档案概览含） | 已 | 待接 |
| MetricDetailActivity | 10 指标详情/日周月/图表/分析/AI 追问 | 部分 | 部分 | 待接 |
| ExtraMetricDetailActivity | 扩展指标详情 | 待核 | 待核 | 待接 |
| RecordsCenterActivity | 体检/文档/时间线/待确认 | 部分 | 已 | 待接 |
| HealthArchiveActivity | 档案完整页/时间线/自动归档 | 部分 | 已 | 待接 |
| DailyGuidanceActivity | 时段准则完整页（slot/依据/三餐/避讳/关注/下次更新） | 待 slot 字段 | 已 | 待接 |
| DailyReportActivity | 日报/语音播报/分享 | 部分 | 部分 | 待接 |
| TongueActivity | 舌象拍摄/分析/历史 | 部分 | 已 | 待接 |
| GoalsTasksActivity | 健康目标/任务 | 部分 | 已 | 待接 |
| DevicesActivity / DeviceCapabilitiesActivity | 设备与数据/能力 | 部分 | 已 | 待接 |
| YuchengRingActivity | 智能穿戴设备连接/同步/电量/手动测量 | 已（C16 链路 PASS） | 已 | 待接 |
| MembershipActivity + TokenCenterActivity | 会员/额度/TOKEN 包/订单/流水 | token UI mock 完成 | 已 | 待接 |
| DailyReport/DailyGuidance 分享卡 | 每日/周分享、邀请卡 | 待开发 | 待开发 | 待接 |
| VoiceActivity | 语音问询/兜底/上报 | 已部分 | 已 | 待接 |
| LoginActivity/RegisterActivity/OnboardingActivity | 登录/注册/引导 | 登录 1:1 已做 | 已 | 待接 |
| InviteFamilyActivity/JoinFamilyActivity/FamilyJoinRequestsActivity | 家庭邀请/加入/审批 | 部分 | 已 | 待接 |
| AnomalyAlertActivity/BackgroundSettingsActivity/ConsentPrivacyActivity | 预警/后台监测/知情同意 | 待核 | 部分 | 待接 |

### P1 专业/辅助页面（同样必须实现，不允许缺）
CoachMainActivity、CoachListActivity、CoachProfileActivity、CoachRegistrationActivity、CoachConsultationsActivity、CoachEscalationsActivity、UnifiedCoachActivity、UnifiedUserActivity、UserConsultationsActivity、UserEscalationActivity、ConsultationChatActivity、ServiceHubActivity、ClinicalToolsActivity、WomenHealthActivity、EcgMeasureActivity、HistoryActivity、ReferralActivity、PendingApprovalActivity、InstallPromptActivity（平台等价物）。

### P2 内部/平台页面
BaseActivity、AvatarCropActivity（头像上传/裁剪：Harmony/iOS 需等价实现，不能直接缺省）、InstallPrompt（平台更新方案需等价）。

## 2. 每页“100% 一致”的判定项（逐页 checklist）
1) **入口与位置**：从哪个 Tab/页面/按钮进入，返回路径一致；
2) **布局结构**：区块顺序、卡片形式、字段、单位、空值策略（`--`）、按钮位置、底部导航/悬浮按钮；
3) **功能**：数据加载/提交/保存/删除/分享/语音/权限/错误/断网/加载/空态全部存在且行为一致；
4) **文案**：所有用户可见文本走 i18n，Android 11 语言 / Harmony 10 语言 / Web 10 语言 key 语义一致，非中文无 CJK；
5) **设计 tokens**：care_* 色板、字号、圆角、间距、图标语义一致（响应式仅允许宽度/导航布局差异）；
6) **数据口径**：同一 member/同一设备/同一时间口径；不得用不同账号数据对比；
7) **设备相关**：智能穿戴名称/电量/连接态/自动同步/手动同步/绑定安全一致（见 `docs/cross-platform-ui-parity.md` §6 自动更新规范）；
8) **真机证据**：Android 参考截图 + 各端同宽截图 + 交互日志/接口证据，缺一不通过。

## 3. 发布门禁（强制）
- 每次发版前由 cross-tester 产出 **全页面 parity matrix**（P0/P1/P2），P0 必须=0；P1 允许有明确说明的排期但不能影响核心路径；
- 任何新功能/文案/布局改动：**同一轮**更新 Android/Harmony/Web（iOS 有工程后加入）+ 三端截图 + 测试证据；禁止先上一端；
- 新增页面：先在本文档登记，再实现三端；iOS 按同一清单实现，不允许另起设计；
- 未达到上述门禁，不得对外宣称“100% 一致/全端同步”。

## 4. 当前基线与下一步
- Android 参考：线上 **1.5.188/222**（自动同步 RingAutoSync、Profile 自动匹配、TOKEN 包、语音兜底、下载安装提示等）。
- Harmony 1.2.18/1002018 开发中：登录/首页/我的/问询/档案已 1:1；AutoSync/自动刷新接入中；会员中心 UI mock 完成；C16 心率 68/血氧 96 已入库（体温待验证）。
- Web：问询/档案/会员 TOKEN 等已对齐；全页面 IA 矩阵在补。
- iOS：无工程，本文档 + `docs/cross-platform-ui-parity.md` + `docs/wearable-device-registry.md` + API 契约为接入规范。
- **下一步优先级**：首页/问询/档案/我的四主 Tab P0 清零 → P0 子页（健康状态、指标详情、设备、会员、准则/日报、舌象、目标、家庭）→ P1（教练/女性/ECG/历史/推荐等）→ 全量矩阵 + iOS 规范。

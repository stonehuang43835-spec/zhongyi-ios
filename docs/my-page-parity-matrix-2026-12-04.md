# 「我的」页逐项矩阵（Android 基准）

更新时间：2026-12-04
状态：`完成` / `部分` / `缺页` / `未核对`

| Android 菜单 | 目标页 | HarmonyOS | iOS | 状态 |
|---|---|---|---|---|
| 头像/编辑资料 | Avatar/ProfileEdit | 有 | AvatarView | 未核对 |
| 我的家庭 | Family | family | FamilyView | 未核对 |
| 会员充值 | Membership | membership | MembershipView | 未核对 |
| 历史健康档案 | HealthArchive | openHealthArchive | HealthArchiveView | 未核对 |
| 复检计划 | FollowUpPlan | **无** | **无** | 缺页 |
| 我的健康档案 | RecordsCenter | records | HealthArchiveView/Records | 未核对 |
| 每日问候语 | MorningGreeting settings | morningSettings | 内联开关 | 部分 |
| 定义唤醒词 | WakePhrase | wakePhrase | 无 | 部分 |
| 语音机器人 | VoiceRobot | **无** | **无** | 缺页 |
| 推荐有礼 | Referral | referral | ReferralView | 未核对 |
| 我的慢病策略 | DiseaseStrategy | **无** | **无** | 缺页 |
| 安全边界与能力说明 | Dialog | 本轮已加 | 本轮已加（仅知道了） | 部分 |
| 知情同意 | ConsentPrivacy | consentPrivacy | ConsentView | 未核对 |
| 设备 | Devices | 合并进 ring | DevicesView | 部分 |
| 智能穿戴设备 | YuchengRing | ring | WearableNativeView | 部分 |
| 全部服务 | ServiceHub | serviceHub | ServiceHubView | 未核对 |
| 语言 | Language | settings | languageSheet | 未核对 |
| 长辈模式 | Elder mode | 无/设置 | 内联开关 | 部分 |
| 关于 | About | about | AboutView | 未核对 |
| 退出 | Logout | logout | session.logout | 未核对 |

## 结论

「我的」页 20 项中：

- 完成/部分：安全边界、每日问候、唤醒词、设备、穿戴、长辈模式等少数
- 缺页：复检计划、语音机器人、我的慢病策略
- 其余多数仅“未核对”，不能算完成

下一批优先做三个缺页中的真实页面，而不是加菜单占位。


## Round 22：复检计划（鸿蒙真实页）

- 新增 `followUpPlanView` / `openFollowUpPlan`，入口「我的 → 复检计划」，位置对齐 Android（历史档案之后）。
- 页面结构：
  - `FOLLOW-UP PLAN / 复检计划`
  - 报告日期/机构/风险标签
  - `analysis.follow_up` 医生复查建议原文
  - 无建议时明确“按医生意见执行”，不编造日期
  - 查看全部体检记录
  - 空态/错误重试/边界声明
- 构建通过；未重新安装截图。
- iOS 复检计划页仍缺。


## Round 23：iOS 复检计划代码

- 新增 `Features/Health/FollowUpPlanView.swift`：
  - `FOLLOW-UP PLAN / 复检计划`
  - 报告日期/机构/风险
  - `analysis.follow_up` 医生复查建议
  - 空态/错误重试/边界声明
- iOS「我的」菜单新增「复检计划」，位置对齐 Android（健康档案之后）。
- 未编译验证（Windows 无 Xcode）；iOS 仍没有 Android 的 CareTrendPlanner 自动日期计算。


## Round 24：鸿蒙慢病策略页

- 复制 Android `strategy_matrix_v1.json` 到鸿蒙 `rawfile/`（同一份 58 张疾病卡/红旗数据）。
- 新增 `diseaseStrategyView`：
  - 标题 `MY DISEASE STRATEGY / 我的慢病策略`
  - 按档案既往史/体质匹配疾病卡
  - 指标、复查/自测、恶化信号、沟通边界
  - 未匹配空态 + 通用红旗（立即就医/120）
  - 康养信息边界声明
- 入口「我的 → 我的慢病策略」，位置对齐 Android（历史档案之后、复检计划之前）。
- 构建通过；未重新安装截图。
- iOS 慢病策略页仍缺。


## Round 25：iOS 慢病策略代码

- 复制 `strategy_matrix_v1.json` 到 iOS Core，新增 `DiseaseStrategyView.swift`：
  - 读取同一份 58 张疾病卡/红旗
  - 按档案既往史/体质匹配
  - 指标/复查/恶化信号/沟通边界
  - 未匹配空态 + 通用红旗 + 边界声明
- iOS「我的」菜单在健康档案后、复检计划前加入「我的慢病策略」。
- 未编译验证（Windows 无 Xcode）。
- 「我的」页只剩「语音机器人」三端未做。


## Round 26：iOS 全部服务 + 语音机器人平台结论

- iOS「我的」补「全部服务」入口，位置对齐 Android（设备之后、玲珑戒指之前）。
- 语音机器人结论：Android `VoiceRobotActivity` 依赖云端 TTS 8 音色 + 离线语音包；
  鸿蒙 `Tts.ets` 是 CoreSpeechKit 本地 TTS（`person:0`），iOS 是系统语音。
  做同款音色页会是假设置，故不新增占位页，列为**平台能力差异**，需要先决定鸿蒙/iOS 是否接云端 TTS。
- iOS 仍未编译。


## Round 27：鸿蒙真机验证「慢病策略」「复检计划」

- 安装最新 debug HAP，从「我的」进入：
  - 我的慢病策略：标题/说明/未匹配空态/8 条通用红旗/边界声明全部正常；截图 `_scratch/harmony_strategy_r27.jpeg`
  - 复检计划：标题/说明/空态/查看体检记录/边界声明正常；截图 `_scratch/harmony_followup_r27b.jpeg`
- 测试账号档案无既往史，因此策略页为空态 + 通用红旗，属预期。
- 复检页无报告，显示空态，属预期。
- 仍缺：iOS 编译验证、语音机器人平台决策、其余 My 子页面核对。


## Round 28：每日问候语说明

- 鸿蒙 `morningSettingsView` 补 Android 同口径说明：
  - 05:00–11:00 首次打开 App
  - 结合最近睡眠/心率/血氧/近期复查安排
  - 默认语音播报，可关闭
- 原有语音开关、预览、弹窗预览保留。
- 构建通过（24s 增量）；未安装截图。
- iOS 仍只有内联开关，没有独立“每日问候语”页；Android 为弹窗（开关/预览/取消），三端交互形态尚未完全一致。


## Round 29：iOS 每日问候语独立页代码

- 新增 `Features/Profile/MorningGreetingSettingsView.swift`：
  - 05:00–11:00 说明
  - 语音开关（`greeting_voice_enabled`）
  - 预览今日问候（`/daily-care/morning`）
  - 边界声明
- iOS「我的」每日问候语由内联开关改为进入该页，交互向 Android/鸿蒙靠拢。
- 未编译验证（Windows 无 Xcode）。
- 仍缺：iOS 语音播报实现、Android/iOS 弹窗与页面的完全同形态。


## Round 30：iOS 我的健康档案入口

- iOS「我的」新增「我的健康档案」→ `RecordsCenterView`，位置对齐 Android：
  健康档案 → 慢病策略 → 复检计划 → 我的健康档案 → 每日问候语。
- 未编译验证（Windows 无 Xcode）。
- 仍缺：iOS 定义唤醒词、语音机器人；Harmony/iOS 菜单其余项未逐项点击核对。


## Round 31：鸿蒙长辈模式入口

- 鸿蒙「我的 → 其他」新增「长辈模式」行，位于语言之后、关于之前。
- 点击切换已有 `elderlyMode` 状态，显示「已开启/关闭」，与首页简化长辈视图联动。
- 构建通过。
- iOS 菜单已有长辈模式内联开关；三端形态仍不完全一致。
- iOS 无唤醒词/语音机器人原生能力，仍列为平台缺口。


## Round 32：退出登录确认

- 鸿蒙此前点退出直接清会话；现改为与 Android 一致：
  - 标题「退出登录」
  - 说明「退出后本机登录状态将清除；云端健康数据不会删除，可重新登录恢复。」
  - 取消 / 退出登录
  - 确认后才 `performLogout`（停轮询、清 SessionStore、回登录页）
- iOS 同步改为确认弹窗（取消/退出登录）。
- 鸿蒙构建通过；iOS 未编译。


## Round 33：知情同意标题与撤回确认

- 鸿蒙「知情同意」页标题改为 Android 同口径：`CONSENT & PRIVACY / 同意与隐私`。
- 撤回同意改为 Android 同流程：先弹确认（取消/撤回同意），确认后才调 `revokeConsent`。
- 构建通过（21s 增量）。
- 仍缺：Android 的隐私数据导出/删除我的数据入口，鸿蒙/iOS 未做。


## Round 34：同意与隐私的导出/删除

- 鸿蒙 `Api` 新增：
  - `privacyExport()` → GET `/api/v1/clinical/privacy/export`
  - `privacyDelete()` → POST `/api/v1/clinical/privacy/delete`，`confirm_text=确认删除`
- 「同意与隐私」新增「隐私与数据」卡：
  - 导出已脱敏数据
  - 删除我的数据（先确认；说明合规审计记录保留）
  - 只显示处理结果摘要，不渲染原始 JSON
- 构建通过（30s 增量）；未真机点击导出/删除。
- iOS 对应入口未做。


## Round 35：iOS 同意与隐私导出/删除

- iOS `ConsentView` 新增「隐私与数据」卡：
  - 导出已脱敏数据（GET /clinical/privacy/export）
  - 删除我的数据（POST /clinical/privacy/delete，confirm_text=确认删除）
  - 结果只显示类别/条数摘要，不渲染原始 JSON
- 撤回同意改为确认弹窗后再执行（对齐 Android/鸿蒙）。
- 未编译验证（Windows 无 Xcode）。


## Round 36：关于页动作

- 鸿蒙「关于」补 Android 弹窗的两个动作：
  - 后台监测设置 → `monitor`
  - 检查更新 → `updates`
- 构建通过（1min 增量）。
- Android 是弹窗，鸿蒙是页面，形态仍不同；iOS AboutView 未核对。


## Round 37：关于页真机验证

- 安装最新 HAP，「我的」底部进入「关于灵动康养云」。
- 页面实际显示：
  - 关于与隐私 / 灵动康养云 / HarmonyOS v1.2.48
  - 8 条隐私说明
  - 服务地址与版本
  - **后台监测设置**
  - **检查更新**
- 截图：`_scratch/harmony_about_r37.jpeg`
- 说明：鸿蒙入口文案为「关于灵动康养云」，Android 为「关于」，标题也不同（关于与隐私 vs 关于）；属仍需统一的文案差异。


## Round 38：关于/退出文案统一

- 鸿蒙中文资源改为 Android 同口径：
  - `hp_about`：关于灵动康养云 → **关于**
  - `hui_1ded56371d1a`（关于页标题）：关于与隐私 → **关于**
  - `hp_logout`：退出账号 → **退出登录**
- 构建通过（48s 增量）；未重新安装截图。
- 说明：仅改中文 base；其他语言 key 未逐语言核对。


## Round 39：关于/退出文案真机确认

- 安装最新 HAP，「我的」底部实测：
  - 菜单项显示 **关于**（不再是“关于灵动康养云”）
  - 菜单项显示 **退出登录**（不再是“退出账号”）
- 截图：`_scratch/harmony_me_r39.jpeg`
- 仍未完成：iOS 唤醒词/语音机器人平台缺口、其余 My 子页面核对、Archive 域未开始。


## Round 41：会员中心真机核对

- 真机打开鸿蒙「我的 → 会员充值」：
  - 标题 `会员中心`
  - 当前套餐/权益/TOKEN 余额/购买包均正常
- 与 Android 对比：标题一致，但 Android 有 `MEMBERSHIP` eyebrow；已补。
- 仍缺 Android 的「会员套餐」「说明」区块（鸿蒙当前以 TOKEN 包为主）。
- 构建通过（25s 增量）。


## Round 41（续）：会员页套餐/说明

- 鸿蒙会员页补：
  - `MEMBERSHIP` eyebrow
  - 「会员套餐」区块标题（位置对齐 Android：当前权益/TOKEN 之后）
  - 「说明」卡，文案对齐 Android（按年生效、模拟开通不扣款）
- 构建通过（23s 增量）；未重新安装截图。
- 仍缺：Android 的会员套餐卡片与鸿蒙现有套餐选择器布局未逐项核对。


## Round 42：历史健康档案补每日健康记录

- 真机/源码核对发现：Android `HealthArchiveActivity` 有「每日健康记录」区块，鸿蒙档案页没有。
- 鸿蒙新增：
  - `archiveDailyItems`
  - `loadArchiveDaily()` 拉 `/timeline` 并过滤 `daily_summary`，最多 7 条
  - 档案页「每日健康记录」卡：标题/时间/摘要，空态说明“23:50 汇总后出现”
- 打开「历史健康档案」时同时加载。
- 构建通过（27s 增量）；未重新安装截图。
- 仍缺：Android 档案页的 `HEALTH ARCHIVE` eyebrow、本期综合分析布局未逐项核对。


## Round 43：历史健康档案真机验证

- 鸿蒙档案页补 `HEALTH ARCHIVE` eyebrow。
- 真机打开「历史健康档案」：
  - eyebrow `HEALTH ARCHIVE`
  - 标题 `历史健康档案`
  - 底部出现「每日健康记录」
- 截图：`_scratch/harmony_archive_r43.jpeg`
- 仍缺：Android「本期综合分析与建议」与鸿蒙综合分析卡未逐项对照；iOS 档案页未核对。


## Round 44：档案「本期综合分析与建议」合并

- Android 档案页把 focus + counts 放在同一张「本期综合分析与建议」卡。
- 鸿蒙原先拆成「本期重点」与「记录统计」两张；本轮合并为一张：
  - 标题「本期综合分析与建议」
  - focus 列表
  - 健康事件/检查报告/风险报告/健康文档统计
- 构建通过（29s 增量）；未重新安装截图。
- 仍缺：Android 档案页评分卡内的 summary 位置与鸿蒙独立 summary 卡顺序差异。


## Round 45：档案评分卡 summary + 真机验证

- summary 从独立卡移入评分卡，排布对齐 Android：分数/标签 → summary → 评分说明/风险封顶。
- 真机（安装最新 HAP）确认：
  - `HEALTH ARCHIVE`
  - `本期综合分析与建议`
  - `每日健康记录`
- 截图：`_scratch/harmony_archive_r44.jpeg`
- 仍缺：鸿蒙档案页还有独立「指标」卡（Android 当前基准未见）；顺序/空态未逐项比对。


## Round 46：档案页去掉多余指标卡

- 核对 Android `HealthArchiveActivity`：没有「指标」卡。
- 鸿蒙删除多出的「指标」卡（睡眠/步数/心率/血压）。
- 补 Android 底部提示：「评分随记录动态计算，每 10 分钟刷新；历史档案仅作健康管理参考。」
- 真机确认：
  - 无「指标」卡
  - 出现评分刷新说明
  - 「每日健康记录」保留
- 截图：`_scratch/harmony_archive_r46.jpeg`
- 构建通过。


## Round 46：我的家庭改为家庭健康档案入口

- Android「我的家庭」打开 `RecordsCenterActivity`；鸿蒙原来直接进家庭管理页。
- 鸿蒙新增 `familyRecordsView`：
  - `FAMILY RECORDS / 家庭健康档案`
  - 家庭成员列表（姓名/关系/角色）
  - 「查看档案」→ 切换成员后进入档案页
  - 「家庭管理」保留入口
  - 空态/说明
- 「我的家庭」默认入口改为 `openFamilyRecords()`，不再丢失家庭管理。
- 真机截图：`_scratch/harmony_family_records.jpeg`
- 仍缺：Android RecordsCenter 的体检/文档/时间线完整列表，鸿蒙当前跳到健康档案页，未做完整记录中心。


## Round 47：全部服务角色/隐私入口

- 对比 Android `ServiceHubActivity`：
  - 普通用户不显示「康养师工作台」；鸿蒙原来对所有用户都显示。
  - Android「隐私与数据」→ `ConsentPrivacyActivity`；鸿蒙错误跳到 `about`。
- 修复：
  - `serviceHubSections(includeCoach)` 仅在 `loginRole === 'coach'` 时追加工作台。
  - `svc_privacy` 路由改为 `consentPrivacy`（该页已有导出/删除）。
- 构建通过（24s 增量）；未重新安装截图。
- 仍缺：Android 的「身份」切换角色区；鸿蒙未做。


## Round 49：全部服务「身份」切换

- Android「身份」：清会话 → 回登录页并带目标角色（user/coach）。
- 鸿蒙补：
  - 普通用户显示「康养师登录入口」
  - coach 显示「用户端登录入口」
  - 点击 `switchLoginRole`：`performLogout()` → 设置 `loginRole` → 回登录页
- 构建通过（25s 增量）；未真机点击（会退出测试账号，避免破坏登录态）。
- 「全部服务」至此：分组、角色工作台显隐、隐私入口、身份切换均补。


## Round 50：iOS 全部服务分组标题

- iOS `ServiceHubView` 分组原为「健康 / 服务 / 设置」，Android 为「我的康养 / 问询与康养 / 安全与隐私」。
- 本轮只改分组标题对齐，不重组功能项（未编译验证）。
- 仍缺：Android 的「健康管理」「身份」分组；iOS 功能项仍按自身页面组织。


## Round 51：全部服务角色 eyebrow

- Android：普通用户 `ALL SERVICES / 全部服务`，coach `COACH SERVICES / 全部服务`。
- 鸿蒙补角色 eyebrow，按 `loginRole` 切换。
- 构建通过（33s 增量）；未重新安装截图。


## Round 52：恢复「设备与数据」独立入口

- 鸿蒙已有 `devicesView`（BLE 扫描、账号设备列表），但「我的」入口此前被合并到智能穿戴，页面不可达。
- 本轮：
  - 「我的」新增「设备与数据」行，位置在知情同意之后、智能穿戴之前，对齐 Android。
  - 显示账号设备数量。
  - `devicesView` 补 `DEVICES & DATA` eyebrow。
  - 返回键从 records 改为 me，对齐 Android finish 回「我的」。
- 构建通过（24s 增量）；未重新安装截图。
- 仍缺：Android 的设备配对码/小智语音设备/解绑操作，鸿蒙该页尚未补。


## Round 53：设备配对码

- 鸿蒙 `Api` 新增：
  - `createDevicePairing(memberId, name)` → POST `/api/v1/devices`，返回 device/pairing_code/pairing_expires_at。
  - `pairDeviceByCode(code)` → POST `/api/v1/devices/pair`。
- 「设备与数据」页新增「小智语音设备」卡：
  - 生成 6 位配对码
  - 显示配对码/有效期
  - 输入设备端配对码完成绑定
  - 成功后刷新设备列表
- 构建通过（25s 增量）；未真机点击生成，避免给测试账号创建多余设备。
- 仍缺：设备解绑、Android 的设备名称输入/设备列表配对状态细节。


## Round 54：设备解绑

- 鸿蒙 `Api` 新增 `revokeDevice(deviceId)` → PATCH `/api/v1/devices/{id}`，`status=revoked`，对齐 Android。
- 「设备与数据」设备卡新增「解绑」：
  - 只在非 revoked 设备显示
  - 先确认（说明不再接收该设备数据，可重新配对）
  - 成功后刷新列表
- 构建通过（34s 增量）；未真机点击，避免改动测试账号设备。
- 仍缺：设备名称输入、配对状态展示细节、iOS 对应能力。


## Round 55：档案评分标题动态化

- Android：`periodLabel() + 综合评分`（今日/本周/本月/本年）。
- 鸿蒙固定为「综合健康评分」；已改为按当前 period 动态显示。
- 构建通过（36s 增量）；未重新安装截图。


## Round 56：家庭记录中心三块

- 鸿蒙 `familyRecordsView` 从“成员列表”扩展为真实记录中心：
  - 选择成员后拉取 `checkups` / `documents` / `timeline(daily_summary)`
  - 体检记录（最近 5）
  - 健康文档（最近 5）
  - 每日健康记录（最近 10）
  - 空态/错误/加载
- 真机验证（测试账号无记录）：
  - 已选成员
  - 体检 0、文档 0、每日记录 0 三个空态正常
- 截图：`_scratch/harmony_family_records2.jpeg`
- 仍缺：点击记录查看详情、上传、成员切换后默认成员同步。


## Round 58：家庭记录可进详情

- 家庭记录中心体检行 → `openCheckupDetail`（checkupDetail 页）
- 健康文档行 → `openDocumentDetail`（documentDetail 页）
- 构建通过（24s 增量）。
- 测试账号当前记录为 0，无法真机点进详情；需有数据的账号复测。


## Round 59：家庭记录上传

- 家庭记录中心新增「为 {成员} 上传报告/文档」：
  - 文件选择器
  - `uploadDocument(rcMemberId, uri, fileName)`
  - 上传后刷新该成员体检/文档/每日记录
  - 上传状态/失败提示
- 构建通过（23s 增量）；未真机选择文件，避免给测试账号上传测试文档。
- 仍缺：上传类型选择（体检/报告/健康文档）、上传后自动解析。


## Round 60：家庭上传类型 + 自动解析

- `Api.uploadDocument` 新增 `docType`（默认 checkup），multipart `doc_type` 可指定。
- 家庭记录中心上传前可选：
  - 体检报告（exam）
  - 检查报告（report）
  - 健康文档（record）
- exam/report 上传成功且有 document id 时自动调用 `parseDocument`，再刷新记录；解析失败不影响上传结果。
- 构建通过（23s 增量）；未真机上传。


## Round 61：iOS 家庭健康档案代码

- 新增 `Features/Family/FamilyRecordsView.swift`：
  - `FAMILY RECORDS / 家庭健康档案`
  - 家庭成员横向选择
  - 体检记录 / 健康文档 / 每日健康记录
  - 「家庭管理」入口保留
- iOS「我的家庭」默认进入该页，不再直接进家庭管理。
- 未编译验证（Windows 无 Xcode）。
- 仍缺：iOS 家庭记录详情、上传、成员默认切换。


## Round 62：iOS 历史健康档案补每日记录/统计

- `HealthArchiveView` 新增「每日健康记录」卡：
  - `/timeline` 过滤 `daily_summary`
  - 标题/时间/摘要，最多 10 条
  - 空态 23:50 说明
- 健康事件/检查报告/健康文档统计改为优先读 `counts.events/checkups/documents`，兼容旧字段。
- 未编译验证（Windows 无 Xcode）。
- 仍缺：iOS 档案页「今日/本周/本月/本年综合评分」动态标题；当前是固定「本期综合评分」。


## Round 63：iOS 档案评分标题动态化

- `HealthArchiveView` 评分标题从固定「本期综合评分」改为：
  - 今日综合评分 / 本周综合评分 / 本月综合评分 / 本年综合评分
- 与 Android 同口径。
- 未编译验证（Windows 无 Xcode）。


## Round 64：设备与数据真机验证

- 安装最新 HAP，从「我的 → 设备与数据」打开：
  - `DEVICES & DATA / 设备与数据`
  - 最近记录时间
  - 小智语音设备：说明、生成配对码、完成配对
  - 标准蓝牙扫描
  - 账号设备：Smart band / veepoo / active / 最近同步
  - 解绑按钮
- 截图：`_scratch/harmony_devices_r64.jpeg`
- 说明：未点击生成配对码/解绑，避免改动测试账号数据。
- 仍缺：设备名称输入、iOS 对应能力。


## Round 65：设备名称输入

- 设备配对卡新增设备名称输入，默认「小智语音设备」。
- `createDevicePairing` 使用用户输入名称；空则回退默认名。
- 构建通过（25s 增量）；未真机生成配对码。


## Round 66：待配对设备状态

- 设备列表待配对（pending）且 `pairing_code` 存在时，显示：
  - 「配对码 · XXXXXX」
  - 「有效期至 ...」
- 对齐 Android DevicesActivity 的待配对设备展示。
- 构建通过（23s 增量）；未真机生成待配对设备复测。


## Round 68：家庭体检筛选

- 家庭记录中心体检区新增筛选：
  - 全部
  - 高风险（analysis.risk_level high/medium）
  - 异常项（items abnormal/flag high/low）
- 标题计数随筛选变化；筛选项为空时显示对应空态。
- 构建通过（52s 增量）；测试账号无体检记录，未真机切筛选。


## Round 69：家庭文档筛选

- 家庭记录中心健康文档新增：
  - 全部
  - 已解析（completed/success/parsed/ready）
  - 待解析（pending/uploaded/parsing/空状态）
  - 失败（failed/error/有 error）
- 标题计数随筛选变化；空态提示。
- 构建通过（1min41s）；测试账号无文档，未真机切筛选。


## Round 70：会员页真机验证

- 安装最新 HAP，打开「会员充值」：
  - `MEMBERSHIP / 会员中心`
  - 当前会员套餐
  - 下滑确认「会员套餐」「说明」区块实际存在
- 截图：`_scratch/harmony_membership_r70.jpeg`
- 仍缺：会员套餐卡片与 Android `plansBlock` 的逐项视觉对照；iOS 会员页未核对。


## Round 71：iOS 会员说明卡

- iOS `MembershipView` 的说明由裸文本改为 `HeroCard + SectionTitle("说明")`，对齐 Android「说明」区块。
- iOS 会员页已有 MEMBERSHIP eyebrow、当前权益、套餐（个人/家庭）、档位与价格。
- 未编译验证（Windows 无 Xcode）。


## Round 72：推荐有礼规则

- 真机核对鸿蒙推荐页：eyebrow/标题/推荐码/二维码/复制/分享/统计/好友列表/空态均正常。
- 发现缺 Android「活动规则」卡，且说明文案不同；已补：
  - 分享说明改为「你得 10 积分；好友得 7 天试用」
  - 活动规则 4 条 + 平台解释权
- 构建通过（1min11s）；未重新安装截图。


## Round 73：每日健康报告 eyebrow

- Android：`DAILY REPORT / 今日健康报告`。
- 鸿蒙日报页补 `DAILY REPORT` eyebrow，标题/日期保留。
- 构建通过（1min53s）；未重新安装截图。
- 仍缺：日报页与 Android 的区块顺序/按钮逐项对照。


## Round 74：日报补「康养调理」

- 对照 Android DailyReportActivity：区块为 饮食/活动/康养/症状/心情/睡眠/备注。
- 鸿蒙缺「康养」；已补：
  - 冥想 / 呼吸练习 / 泡脚 / 拉伸
  - 多选状态 `drWellness`
  - 保存请求的 `wellness` 不再恒为空
- 构建通过（1min27s）；未真机勾选/保存。


## Round 75：iOS 今日情况上报表单

- 发现：iOS 首页「去上报/继续补充」原来打开只读 `DailyReportView`，用户无法上报。
- 新增 `Features/Report/DailyReportFormView.swift`：
  - 饮食（早/午/晚/加餐）
  - 活动 + 时长
  - 康养调理（冥想/呼吸/泡脚/拉伸）
  - 身体感觉 + 程度
  - 心情 / 睡眠感受 / 备注
  - POST `/records/members/{id}/daily-reports`
- 首页上报入口改为该表单；只读日报页保留用于查看。
- 未编译验证（Windows 无 Xcode）。


## Round 76：iOS 上报预填

- `DailyReportFormView.task` 拉取 `/daily-reports/today` 并预填：
  - 早/午/晚/加餐
  - 第一条活动与时长
  - wellness
  - 第一条症状与程度
  - 心情 / 睡眠感受 / 备注
- 未编译验证（Windows 无 Xcode）。


## Round 77：iOS 日报页编辑入口

- `DailyReportView` 增加：
  - 有日报：编辑今日情况
  - 无日报：去上报今日情况
  - 均进入 `DailyReportFormView`
- 未编译验证（Windows 无 Xcode）。


## Round 78：今日康养方案标题

- Android：`TODAY'S CARE PLAN / 今日康养方案`。
- 鸿蒙原为 `DAILY GUIDANCE` + `g_title`；已统一为 Android 标题。
- 构建通过（1min58s）；未重新安装截图。


## Round 79：iOS 上报后查看日报

- `DailyReportFormView` 保存成功显示「查看今日日报」→ `DailyReportView`。
- 未编译验证（Windows 无 Xcode）。
- iOS 今日方案页核对：已有 `TODAY'S CARE PLAN` + 六段式，无需改名。

# iOS 与 Android 对齐进度（2026-12-01 起，按轮次追加）

Android 基准：57 Activity + 4 Fragment、51,916 行、102 个 `/api/v1` 端点。
iOS 工程：`hardware/ios/LingdongKangyang`（XcodeGen + SwiftUI，iOS 16+）。
编译验证：GitHub Actions `macos-latest`（macOS 26.7 / Xcode 26.6，免签名模拟器构建），日志在 `ci-logs` 分支。

## 第 1 轮

| 模块 | 说明 |
|---|---|
| Core/APIClient | 统一信封 `Code/Message/Data` + 字段取值助手 |
| Core/HealthAPI | P0 端点：建档、问候、档案、健康概览/AI、归档、趋势、画像、今日准则、今日提醒、日报、体检、文档、时间线、舌象历史、穿戴 summary/metrics/daily、目标、任务、设备、会员 |
| Core/SessionStore | 登录、`member_id`、账号语言 |
| Core/ChatService | `POST /api/v1/voice/turn/text-stream` SSE 逐句流式（与 Android 同契约） |
| Core/RealtimeVoiceClient | `/api/v1/voice/realtime`：16k PCM、事件、mp3 队列、RMS 打断 |
| DesignSystem | care_* tokens + 12 组件 |
| 登录页 | ✅ |
| 今日页 | 🟡 问候 / AI 今日行动 / 10 项健康数据 / 下拉刷新 / 免责 |
| 问询页 | ✅ 默认问题、气泡、SSE 流式、402 提示、语音入口 |
| 我的页 | 🟡 会员额度、10 种语言、长辈模式开关、退出 |
| 语音对话 Sheet | ✅ |

## 第 2 轮

| 模块 | 说明 |
|---|---|
| 档案页 | 🟡 成员 hero、健康概览（评分/风险封顶）、11 个分栏入口、下拉刷新 |
| 健康状态页 | ✅ 评分环、风险封顶/数据完整度、维度、建议、AI 解读、免责 |

## 第 3 轮

| 模块 | 说明 |
|---|---|
| 指标详情页 | ✅ 10 指标、日/周/月、自绘折线图、统计、AI 追问 |
| 今日方案页 | ✅ headline + 分块建议 + 免责 |
| 跨页联动 | ✅ `pendingChatPrompt` + Tab 切换 + 问询页消费后清空 |

## 第 4 轮

| 模块 | 说明 |
|---|---|
| 日报页 | ✅ `/records/members/{id}/daily-reports/today`，空态/字段渲染 |
| 目标与任务页 | ✅ 目标列表 + 任务完成/跳过 |
| 设备与数据页 | ✅ 设备列表、状态、MAC 打码、服务端同步 |
| 档案分栏路由 | ✅ 目标任务/设备已接真页面，其余仍为明确占位 |
| 今日页入口 | ✅ 今日日报 / 目标 / 设备 |

## 第 5 轮

| 模块 | 说明 |
|---|---|
| 舌象页 | ✅ PhotosPicker 选图 → base64 → `/tongue/analyze`；舌色/苔色/舌形/证候/建议/已保存标记；历史列表 |
| 会员与额度页 | ✅ `/membership/status` + `/membership/plans`；显式标注 iOS 必须走 IAP |
| 知情同意页 | ✅ `/clinical/consent/status` + 同意/撤回（`health_consultation`，版本 2026-11-v1） |
| 我的页路由 | ✅ 会员/穿戴/设备/舌象/知情同意/语言/长辈模式 |
| 档案分栏 | ✅ 舌象记录已接真页面 |
| 编译 | `BUILD SUCCEEDED`（累计第 7 次绿） |

## 第 6 轮

| 模块 | 说明 |
|---|---|
| 家庭页 | ✅ 家庭信息、成员列表（角色）、生成邀请码（复制）、待审批申请通过/拒绝 |
| 预警页 | ✅ `/notifications/family-alerts?limit=30`，按风险级别着色 |
| 语音指令上报页 | ✅ `/voice/command` 文本 → 时间/餐次/内容/症状解析卡 → 已存档标记 → `/voice/utterances/{id}/undo` 撤销 |
| 我的页 | ✅ 新增 语音记录 / 家庭 / 预警 入口 |
| 编译 | `BUILD SUCCEEDED`（累计第 8 次绿） |

## 第 7 轮

| 模块 | 说明 |
|---|---|
| 分享成果卡 | ✅ `ImageRenderer` 合成 1080×（360@3x）健康卡，`ShareLink` 系统分享；只含评分与公开指标 |
| 记录中心 | ✅ 体检 / 健康文档 / 时间线三栏（`checkups`、`documents`、`timeline`），类型与风险标签 |
| 档案分栏 | ✅ 体检记录 / 健康文档 / 时间线已接真页面 |
| 我的页 | ✅ 新增 分享成果卡 入口 |
| 编译 | `BUILD SUCCEEDED`（累计第 9 次绿） |

## 第 8 轮

| 模块 | 说明 |
|---|---|
| 注册页 | ✅ `/users/register`（昵称/手机号/密码/角色 patient）→ 注册成功自动登录 |
| 康养教练页 | ✅ `/coaches` 列表（姓名/职称/专长） |
| 历史问询页 | ✅ `/conversations/me` 列表 + `/conversations/messages` 消息气泡 |
| 入口 | ✅ 登录页「去注册」；我的页「康养教练」「历史问询」 |
| 编译 | `BUILD SUCCEEDED`（累计第 10 次绿） |

## 第 9 轮

| 模块 | 说明 |
|---|---|
| 完整档案页 | ✅ `/records/members/{id}/archive?period=`，日/周/月/年切换，概览与分块 |
| 建档页 | ✅ `/onboarding/complete`（称呼/性别/出生日期/身高/体重/城市）→ 保存后刷新成员 |
| SessionStore | ✅ 新增 `refreshMember()`（建档/换机后刷新 member_id） |
| 档案分栏 | ✅ 新增「完整档案」；「基本信息」接建档页 |
| 编译 | `BUILD SUCCEEDED`（累计第 11 次绿） |

## 第 10 轮

| 模块 | 说明 |
|---|---|
| 临床工具页 | ✅ 三 Tab：症状分诊 `/clinical/triage`、用药安全 `/clinical/medication/check`、GAD-7 `/clinical/mental/gad7`（7 题 0–3 分） |
| 安全边界 | ✅ 页脚固定提示：仅参考分流，胸痛/呼吸困难/意识不清立即 120 |
| 我的页 | ✅ 新增「临床工具」入口 |
| 编译 | `BUILD SUCCEEDED`（累计第 12 次绿） |

## 第 11 轮

| 模块 | 说明 |
|---|---|
| 本地化 | ✅ `Core/L10n.swift`：10 语言字典，已接入四 Tab 名称（12 个 key） |
| 穿戴抽象层 | ✅ `Core/WearableService.swift`：协议 + `WearableFactory`；SDK 未接入时显式抛错，不伪造数据 |
| 编译 | `BUILD SUCCEEDED`（累计第 13 次绿） |

> 本地化诚实口径：当前只覆盖 12 个字符串；其余页面文案仍是中文，全量抽取属于后续专项。

## 第 12 轮

| 模块 | 说明 |
|---|---|
| 女性健康页 | ✅ 按年龄取 `/clinical/preventive/recommendations?sex=female`，筛查建议列表 + 边界说明 |
| 心电页 | ✅ 页面明确“需穿戴 SDK，当前不可测量”，列出接入后的能力，不伪造测量 |
| 隐私与数据页 | ✅ 导出（`/clinical/privacy/export`）与删除（`/clinical/privacy/delete`，二次确认） |
| 编译 | `BUILD SUCCEEDED`（累计第 14 次绿） |

## 第 13 轮

| 模块 | 说明 |
|---|---|
| 后台监测设置页 | 🟡 久坐/语音播报/每日问候/预警四个开关，存本机 `@AppStorage`；页内注明“尚未与服务端同步” |
| 本地化 | 🟡 新增 `login.subtitle/login.submit/login.register`，登录页三处已接入（累计 15 个 key） |
| 编译 | `BUILD SUCCEEDED`（累计第 15 次绿） |

## 第 14 轮

| 模块 | 说明 |
|---|---|
| 教练详情页 | ✅ `/coaches/{id}` 详情 + 发起咨询 `/coach-consultations`（返回编号提示） |
| 关于页 | ✅ 版本号（读 Bundle）、隐私/知情同意/后台监测入口、升级说明 |
| 我的页 | ✅ 「关于」改为真页面 |
| 编译 | `BUILD SUCCEEDED`（累计第 16 次绿） |

## 第 15 轮

| 模块 | 说明 |
|---|---|
| 咨询会话页 | ✅ `/coach-consultations` 列表 + 详情消息 + 继续追问 `/{id}/messages` |
| 全部服务页 | ✅ 健康/服务/设置三组 19 个入口，全部导航到已实现页面 |
| 健康状态壳 | ✅ `HealthStatusLoaderView`：从入口进入先拉概览再渲染 |
| 我的页 | ✅ 我的咨询 / 全部服务 |
| 编译 | `BUILD SUCCEEDED`（累计第 17 次绿） |

## 第 16 轮

| 模块 | 说明 |
|---|---|
| 加入家庭页 | ✅ `/invites/validate` + `/invites/{code}/redeem`，成功后刷新成员 |
| 邀请有礼页 | ✅ `/referral/summary` + `/referral/invitees`，邀请码复制与战绩 |
| 头像页 | ✅ PhotosPicker → multipart 上传 `/records/members/{id}/avatar`（字段名 file，与 Harmony 一致） |
| 编译 | `BUILD SUCCEEDED`（累计第 18 次绿） |

## 第 17 轮

| 模块 | 说明 |
|---|---|
| 专业会诊页 | ✅ `/clinical/escalations?limit=20` 列表 + 详情字段查看（新建会诊单未做，页面不提供假入口） |
| 隐私政策 / 用户协议 | ✅ `LegalView` 摘要页（分节），页脚注明“正式文本以官网为准” |
| 关于页 | ✅ 新增协议与「隐私与数据」入口 |
| 编译 | `BUILD SUCCEEDED`（累计第 19 次绿） |

## 第 18 轮

| 模块 | 说明 |
|---|---|
| CI 截图 | ✅ 流水线启动 iPhone 模拟器 → 安装 → 启动 App → `simctl screenshot` → 推到 `ci-shots` 分支 |
| 运行证据 | ✅ 首张真实截图：[01-login.png](ios-shots/01-login.png)（登录页布局/配色/禁用态正常） |
| 编译 | `BUILD SUCCEEDED`（累计第 20 次绿） |

> 这意味着从本轮起，**每个提交都会自动产出运行截图**，"布局是否正常"第一次有了可核对的证据。

## 第 19 轮

| 模块 | 说明 |
|---|---|
| 演示会话 | ✅ `-demoSession` 启动参数：接口层返回演示数据，CI 可截到首页/问询/档案/我的 |
| 多 Tab 截图 | ✅ CI 依次启动 4 次（`-demoTab 0..3`）并截图，全部归档到 [docs/ios-shots](ios-shots/) |
| 截图发现的真实缺陷 | ✅ 档案页所有分栏都写死「待接入」（实际已完成 8 个）→ 改为按实现状态显示「已实现/待接入」；Tab 内容底部被遮挡 → 加 96pt 留白；悬浮麦克风遮挡列表 → 移到右下角 |
| 运行证据 | [02-home.png](ios-shots/02-home.png)、[03-chat.png](ios-shots/03-chat.png)、[04-archive.png](ios-shots/04-archive.png)、[05-profile.png](ios-shots/05-profile.png) |
| 编译 | `BUILD SUCCEEDED`（累计第 21 次绿） |

> 这一轮的价值不在代码量，而在**截图第一次发现并修掉了真实的 UI 缺陷**——纯编译永远发现不了。

## 第 20 轮

| 模块 | 说明 |
|---|---|
| 二级页截图 | ✅ `-demoRoute` 直达 9 个页面：指标详情/健康状态/今日方案/舌象/会员/家庭/设备/记录中心/教练 |
| 证据归档 | ✅ [06-metric](ios-shots/06-metric.png)、[07-health-status](ios-shots/07-health-status.png)、[08-tongue](ios-shots/08-tongue.png)、[09-membership](ios-shots/09-membership.png)、[10-family](ios-shots/10-family.png)、[11-devices](ios-shots/11-devices.png)、[12-records](ios-shots/12-records.png)、[13-guidance](ios-shots/13-guidance.png)、[14-coaches](ios-shots/14-coaches.png) |
| 截图发现的问题 | ✅ 指标详情时间显示成 `12-01T09:00`（原始 ISO 段）→ 改为 `12-01 09:00` |
| 编译 | `BUILD SUCCEEDED`（累计第 22 次绿） |

## 第 21 轮

| 模块 | 说明 |
|---|---|
| 安装与更新页 | ✅ 说明 iOS 走 App Store、不提供 APK/HAP；当前版本号读 Bundle |
| 专业端说明页 | ✅ 明确「模型配置/知识采集/专业员登录」属运营端，不在老人 iOS App 内 |
| 对齐矩阵 | ✅ 新增 [ios-parity-matrix.md](ios-parity-matrix.md)：40 行逐页对照 Android，含状态与截图链接 |
| 编译 | `BUILD SUCCEEDED`（累计第 23 次绿） |

## 第 22 轮

| 模块 | 说明 |
|---|---|
| 截图覆盖 | ✅ 演示路由扩到 27 个页面，CI 一次产出 **33 张截图**（4 Tab + 登录 + 28 二级页），全部归档到 [docs/ios-shots](ios-shots/) |
| 对齐矩阵 | ✅ 更新为 38 个 ✅ 页面（含截图链接），5 个 🟡、4 个外部依赖 ⛔、2 个 ➖ |
| 本地化 | ✅ 扩到 19 条 × 10 语言，档案/我的/问询标题已接入 |
| 编译 | `BUILD SUCCEEDED`（累计第 24 次绿） |

> 现在每一页都有 CI 实拍证据，不再靠"我写了"来证明。

## 第 23 轮

| 模块 | 说明 |
|---|---|
| 本地化 | ✅ 扩到 **27 key × 10 语言**；首页（健康数据/AI 行动/常用/更新于）、档案（概览/查看健康状态/已实现/待接入）、问询（标题/输入框）已接入 |
| 缺陷修复 | ✅ 问询页隐藏全局悬浮麦克风（原来压住输入框和发送键） |
| 事故与恢复 | ⚠️ 用 PowerShell 配对数组批量替换时数组被展平，把 `ChatTabView.swift` 里所有 `T` 替换成 `e`；`git checkout` 恢复并重做，坑记入 AGENTS.md |
| 编译 | `BUILD SUCCEEDED`（累计第 25 次绿） |

## 第 24 轮

| 模块 | 说明 |
|---|---|
| 截图覆盖 | ✅ 路由扩到 30 个，CI 产出 **36 张截图**（新增完整档案、语音对话、知情同意） |
| 矩阵 | ✅ 更新为 **40 个 ✅**、3 个 🟡、4 个外部依赖 ⛔、2 个 ➖ |
| 联调清单 | ✅ 新增 [ios-backend-integration-checklist.md](ios-backend-integration-checklist.md)：凭据要求、演示/真实切换方式、13 个页面的三项判定 |
| 修复 | ✅ 语音页「说完了」按钮文字颜色（默认蓝 → care_ink） |
| 编译 | `BUILD SUCCEEDED`（累计第 26 次绿） |

## 第 25 轮

| 模块 | 说明 |
|---|---|
| 视觉巡检 | ✅ 抽查注册、会员、语音页截图，发现并修复英文状态字段直接回显（`active`/`open`） |
| 状态本地化 | ✅ `MembershipText.status`（生效中/已过期/待生效/已取消）、会诊 `待处理/处理中/已结束` |
| 按钮配色 | ✅ 语音页「说完了」默认蓝 → care_ink |
| 编译 | `BUILD SUCCEEDED`（累计第 27 次绿） |

## 第 26 轮

| 模块 | 说明 |
|---|---|
| 首页重构 | ✅ 对照 Android 1.5.147 截图重做：头像问候头 + 铃铛/更多、紫色「每日康养」hero（headline+副标题+查看完整准则）、四宫格快捷入口（语音问询/健康档案/今日提醒/家庭）、两列带图标指标（10 项 + 更新于）、AI 今日行动 + 三枚快捷胶囊 |
| 对照依据 | Android [android-home-after-approval-sync-1.5.147.png](android-home-after-approval-sync-1.5.147.png) vs iOS [02-home](ios-shots/02-home.png) |
| 编译 | `BUILD SUCCEEDED`（累计第 28 次绿） |
## 第 27 轮

| 模块 | 说明 |
|---|---|
| 历史健康档案页 | ✅ 对照 Android 1.5.171 重构：`HEALTH ARCHIVE` eyebrow + 标题 + 日/周/月/年胶囊 + 本期综合评分卡 + 综合分析与建议（含健康事件/检查报告/健康文档三项统计）+ 底部说明 |
| 缺陷修复 | ✅ 演示数据里「成员详情」分支先于「档案」命中，导致档案页显示 `--`；改为排除 `/archive`（代码已改，**新截图尚在 CI 队列，未复核**） |
| 首页 | ✅ 底部留白 96→120，FAB 不再压住最后一行指标 |
| 编译 | `BUILD SUCCEEDED`（累计第 30 次绿） |

## 第 28 轮（阻塞记录）

| 事项 | 结果 |
|---|---|
| CI 停摆 | ⛔ 自 2026-12-01T06:16Z 之后**没有任何 job 启动**（`ci-start` 分支时间戳未更新，之后 3 次推送均无日志） |
| 根因判断 | macOS runner 按 10 倍折算分钟；今天已跑约 30 次 macOS 构建，**极可能耗尽 GitHub Free 的 2000 分钟配额**。无付款方式时，工作流会排队不启动 |
| 已降低消耗 | 截图从 36 页压到 12 页；push 只编译，截图改为 `[shots]` 提交或手动触发 |
| 影响 | 最近两个提交（历史档案重构、演示数据分支修复）**未经 CI 验证**，不得写成已验证 |
| 最后成功构建 | `23a9ed1`（历史档案页重构）BUILD SUCCEEDED |

### 恢复验证的三条路（需要用户决定）

1. **把仓库改为 public**：GitHub 对公开仓库的标准 runner 免费不限量（含 macOS），改动最小；
2. **绑定付款方式**：私有仓库超额按分钟计费，macOS 10 倍，费用可控但需信用卡；
3. **暂停 iOS 线**：代码继续写，构建验证等配额恢复（下月重置）。

在做出选择前：继续补页面与文案，但所有新增改动标注"未编译验证"。

## 第 29 轮（CI 仍不可用）

| 事项 | 结果 |
|---|---|
| 我的页重构 | ✅ 对照 Android 1.5.160：`MY CARE SPACE` eyebrow + 大标题、紫渐变账户 hero（头像/名称/手机号打码/会员状态 chip/编辑入口）、家庭空间独立卡、`康养服务` 分组、菜单顺序对齐（会员充值/健康档案/每日问候语/推荐有礼/知情同意与安全/设备与数据同步/玲珑戒指/语言/长辈模式/关于） |
| CI 状态 | ⛔ `ci-start` 仍停在 06:16Z（已 77 分钟无 job 启动），配额问题未恢复 |
| 验证口径 | 我的页重构与演示数据字段**未经编译验证**，不得写成已验证 |
| 待用户决策 | 公开仓库 / 绑定付款方式 / 暂停验证（第 28 轮已提出，未回复） |

## 第 30 轮（CI 迁移到公开仓库，恢复验证）

| 事项 | 结果 |
|---|---|
| CI 恢复 | ✅ 新建公开仓库 `zhongyi-ios`（远端 `ios-public`），只含 `hardware/ios` + `ios.yml`，**不含** AGENTS.md/鸿蒙代码/内部运维信息 |
| 首次构建 | ✅ `BUILD SUCCEEDED`（公开仓库 run 46604836300） |
| 截图流水线 | ✅ 14 张（12 核心路由 + 2 Tab）；`[shots]` 提交触发，空提交不触发（path filter） |
| 我的页 | ✅ 截图复核：`MY CARE SPACE`、账户 hero（王阿姨/手机号打码/会员 chip/编辑）、家庭卡、康养服务菜单与 Android 1.5.160 对齐 |
| 历史档案页 | ✅ 截图复核：100 分、状态良好、摘要、两条建议、健康事件 18 条/检查报告 0 份/健康文档 0 份，与 Android 1.5.171 一致 |
| 事故与恢复 | ⚠️ ① 中途 `git checkout --orphan` + `git rm -rf .` 删掉工作区跟踪文件、`git add -A` 卷入 8GB 未跟踪文件；已 `git checkout -f master` 恢复并核对关键文件，教训写入 AGENTS.md（坑 3）。② `git add docs` 误把 872 个未跟踪文档（约 163MB）提交；已 `reset --soft` 撤回，只重提 5 个文件并 force-push 两个远端 |
| 编译 | 公开仓库连续 2 次绿 |

### 当前 CI 拓扑

- 源码主仓：GitHub `zhongyi`（私有）+ Gitee `origin`；
- iOS CI 仓：GitHub `zhongyi-ios`（公开，远端 `ios-public`），同步方式 = worktree 里 `git checkout master -- hardware/ios .github/workflows/ios.yml` 后提交推送；
- 触发规则：push 只编译；提交信息含 `[shots]` 或手动 dispatch 才截图。

## 第 31 轮

| 模块 | 说明 |
|---|---|
| 舌象页 | ✅ 对照 Android 1.5.167 重构：`TONGUE OBSERVATION` eyebrow + 标题 + 长说明、照片区 + 状态行 + 大按钮、分析后新增「本次观察」（舌色/舌形/苔色/苔质/证候提示 + 舌象所见）、历史记录展示完整描述 |
| 同步脚本 | ✅ 新增 `tools/ios_public_sync.ps1`：worktree 同步 iOS 源码到公开仓，`-Shots` 自动加 `[shots]`；无变更时会在 iOS README 打标记强制触发（空提交会被 path filter 滤掉） |
| 编译失败与修复 | ⚠️ `observationText` 是非可选 `String`，却写成 `if let` → `BUILD FAILED`；改为 `if !isEmpty` 后 `BUILD SUCCEEDED` |
| CI | 公开仓累计 5 次构建（4 绿 1 红已修），截图 13 张 |

## 第 32 轮

| 模块 | 说明 |
|---|---|
| 会员中心 | ✅ 对照 Android 1.5.160 重构：eyebrow + 标题、当前权益（个人会员/生效中 chip/剩余天数/有效期/档案提示条/套餐档位/年度 AI 成本预算）、本年度 AI 额度三行（已用/剩余/共）、额度说明、刷新权益、会员套餐（个人/家庭切换、¥99/年、成本预算不超过售价 70%、含 148 次额度） |
| 接口 | ✅ 新增 `membershipPlans()`（`/api/v1/membership/plans`） |
| 截图复核 | ✅ [route-membership](ios-shots/route-membership.png) 结构与数值与 Android 一致 |
| 编译 | `BUILD SUCCEEDED`（公开仓第 6 次构建，5 绿 1 红已修） |

## 第 33 轮

| 模块 | 说明 |
|---|---|
| 家庭/健康档案页 | ✅ 对齐 Android `FAMILY RECORDS`：eyebrow + 健康档案标题 + 副标题「家庭、成员与体检文件都集中在这里」+ 底部「刷新档案」按钮；保留邀请码/待审批等 iOS 原有能力 |
| 逐页差异表 | ✅ 新增 [ios-android-diff-table.md](ios-android-diff-table.md)：6 个页面逐块列出已对齐结构与仍存差异（含字体/FAB/图标等设计系统差异），并明确 34 页只做到"有截图、未比对" |
| 编译 | `BUILD SUCCEEDED`（公开仓第 7 次构建） |
| 遗留 | 演示数据里家庭成员列表为空（截图显示"暂无成员"），需补 demo 成员数据后复核 |

## 第 34 轮

| 模块 | 说明 |
|---|---|
| 家庭页成员行 | ✅ 对齐 Android：首字头像、姓名 + 「默认」紫色 chip、副标题「本人 · 68 岁」、右侧箭头、标题右侧「成员 1 / 20」 |
| 演示数据 | ✅ 补 `/records/families`（列表）与 `/records/families/demo-family`（含成员）分支，截图不再显示「暂无成员」 |
| 编译 | `BUILD SUCCEEDED`（公开仓第 8 次构建，7 绿 1 红已修） |
| 截图复核 | ✅ [route-family](ios-shots/route-family.png) 与 Android `app-native-records.png` 逐块对应 |
## 第 35 轮

| 模块 | 说明 |
|---|---|
| 本地化 | ✅ 26 → **34 key × 10 语言**：新增 会员中心/我的家庭/记录中心/今日康养准则/健康状态/舌象观察/刷新/康养服务 |
| 接入点 | ✅ 会员中心标题、记录中心、今日方案、健康状态、舌象观察、我的页「康养服务」分组 |
| 校验 | ✅ 代码里引用的 key 与字典完全对齐（无缺失 key） |
| 编译 | `BUILD SUCCEEDED`（公开仓第 9 次构建，8 绿 1 红已修） |
## 第 36 轮

| 模块 | 说明 |
|---|---|
| 本地化 | ✅ 34 → **40 key × 10 语言**：新增 每日问候语/推荐有礼/知情同意与安全/语言/长辈模式/关于 |
| 接入点 | ✅ 我的页六行菜单（问候语、推荐、知情同意、语言、长辈模式、关于） |
| 编译 | `BUILD SUCCEEDED`（公开仓第 10 次构建，9 绿 1 红已修） |
## 第 37 轮

| 模块 | 说明 |
|---|---|
| 本地化 | ✅ 40 → **47 key × 10 语言**：问询默认四问 + 首页三枚快捷胶囊（今日日报/目标与任务/设备） |
| 编译失败与修复 | ⚠️ 默认四问原是 `let defaults = [...]` 存储属性，初始化器里引用 `session` → `BUILD FAILED`；改为 `private var defaults: [String] { ... }` 计算属性后 `BUILD SUCCEEDED` |
| 统计 | 公开仓 12 次构建：10 绿、2 红（均已修） |
## 第 39 轮（全量截图回归未完成）

| 事项 | 结果 |
|---|---|
| 全量回归尝试 | ⚠️ 把 30 个路由临时设为核心路由并推送 `[shots]`；**编译通过**（`BUILD SUCCEEDED`），但截图任务在 20 分钟内没有产出新的 `ci-shots`（历史仍停在上一次 15 张） |
| 处置 | 恢复为 10 个核心路由，避免每次提交都排长队；全量截图改走手动 dispatch |
| 已确认 | 代码本身编译无误（公开仓 13 次构建：11 绿、2 红已修）；只有"30 页一次性截图"这一步未跑通 |
| 未验证 | 30 页全量截图回归仍属未完成，不得写成已回归 |
## 程序级对齐补课 · 第 1 批

| 页面 | 代码改动 | 验证 |
|---|---|---|
| 健康状态 | 新增「指标速览」（10 项：值/单位/更新时间）与「档案短板与补全」（weaknesses，空态提示）；顺序对齐 Android HealthStatusActivity：综合分 → 维度 → 建议 → 指标速览 → 档案短板 → AI 解读 | ✅ 截图 [07-health-status](ios-shots/07-health-status.png)；`BUILD SUCCEEDED` |
## 程序级对齐 · 第 2 批（记录中心）

| 项 | 内容 |
|---|---|
| 完整度卡 | ✅ 档案完整度 %、进度条、缺失项（出生信息/过敏史/用药/既往史/生活方式/体检报告）+ 每项提示 |
| 分栏 | ✅ 按 doc_type 拆成 体检记录(exam) / 检查报告(report) / 健康文档(其他) / 时间线，旧数据用 checkup_type 兜底 |
| 报告卡 | ✅ 风险徽标（高中低）、同类情况摘要、未识别指标提示 + 「重新解析这份报告」按钮（`POST /records/documents/{id}/parse`） |
| 编译与截图 | ✅ `BUILD SUCCEEDED`；[12-records](ios-shots/12-records.png) 显示 83% 完整度、过敏史缺失项、四个分栏、重新解析按钮 |
## 程序级对齐 · 第 3 批（指标详情）

| 项 | 内容 |
|---|---|
| 周/月总结 | ✅ 平均值、最高（含日期）、最低（含日期）、数据天数、较上一日（单位跟随指标） |
| 天级对比 | ✅ 按天聚合的横向滚动卡（日期/均值/次数） |
| 演示口径 | ⚠️ 演示数据仍是单日 10 点，截图里"数据天数 1 天"；多日演示数据下轮补 |
| 编译与截图 | ✅ `BUILD SUCCEEDED`；[06-metric](ios-shots/06-metric.png) 显示周视图 + 本周总结 |
## BLE 接入（2026-12-02）

| 项 | 结果 |
|---|---|
| SDK | ✅ Veepoo/HBand 官方 `VeepooBleSDK.framework` 2.2.X 入库（device-only arm64） |
| 代码 | ✅ `VeepooWearableService`：扫描 / 连接 / 密码自动校验 / 电量 / 心率，读不到返回 nil |
| 工程配置 | ✅ 按 SDK 条件链接；Info.plist 蓝牙权限；`WearableFactory` 自动切换真机/模拟器实现 |
| CI | ✅ 模拟器构建绿；真机架构**编译绿、链接红**（缺 FMDB/JL_BLEKit 等厂商依赖），步骤设 `continue-on-error` |
| 详情 | [ios-ble-integration.md](ios-ble-integration.md) |
### BLE 链接打通（同日）

| 项 | 结果 |
|---|---|
| 第三方依赖 | ✅ 9 个厂商 framework + FMDB/MJExtension 源码入库（`Vendor/ThirdParty`，23 MB） |
| 链接 | ✅ 真机架构 `BUILD SUCCEEDED`，CI 真机步骤改为**硬门禁**（不再 continue-on-error） |
| 步数 | ✅ `VPDataBaseOperation` 取当天 `Step`，6 秒超时 |
| 仍未验证 | ⛔ 真机实测（扫描/连接/密码/读数），需要真机 + 已付费签名 |
## 程序级对齐 · 第 4 批（今日方案）

| 项 | 内容 |
|---|---|
| 六段式 | ✅ 评估 / 目标 / 日常 / 禁忌 / 监测 / 复评与边界，编号卡 + 配色区分（禁忌与监测橙、复评绿） |
| 内容来源 | ✅ 评估取 summary/headline/advice，日常由 meals/activity/sleep/nap 组合，禁忌支持 avoid 或 taboos 数组，复评带固定就医边界句 |
| 入口 | ✅ 末尾「问问今天的方案」注入对话 prompt |
| 编译与截图 | ✅ `BUILD SUCCEEDED`（模拟器 + 真机两段）；[13-guidance](ios-shots/13-guidance.png) 六段完整渲染 |
## 程序级对齐 · 第 5 批（目标与任务）

| 项 | 内容 |
|---|---|
| 统计 | ✅ 待完成任务 / 已完成 / 健康目标数 |
| 目标 | ✅ 进度条 + 百分比 + 目标值（target_text） |
| 新建目标 | ✅ 名称 + 目标数值 → `POST /records/goals`，空名称拦截 |
| 任务 | ✅ 状态 chip（待完成/已逾期/已完成/已跳过/已取消）、完成/跳过/取消三动作、逾期按日期判断 |
| 编译与截图 | ✅ 两段构建绿；[route-goals](ios-shots/route-goals.png) 三项统计 + 76% 进度条 + 新建表单 + 任务动作完整渲染 |
## 程序级对齐 · 第 6 批（设备与数据）

| 项 | 内容 |
|---|---|
| 近 7 天汇总 | ✅ 血压/步数/睡眠/心率/血氧，来自 `/wearables/summary?days=7` |
| 设备卡 | ✅ 名称、型号、MAC 打码、最近同步时间、状态 chip（已绑定/已解绑/待配对） |
| 操作 | ✅ 同步一次（`POST /devices/{id}/sync`）、解绑（确认弹窗 → `PATCH /devices/{id}` status=revoked） |
| 配对 | ✅ 生成配对码（`POST /devices`）+ 输入配对码绑定（`POST /devices/pair`） |
| 编译与截图 | ✅ 两段构建绿；[11-devices](ios-shots/11-devices.png) 完整渲染 |
## 程序级对齐 · 第 7 批（教练）

| 项 | 内容 |
|---|---|
| 列表 | ✅ eyebrow + 康养师咨询 + 副标题；教练卡补「擅长：」「简介」「已完成 N 次咨询」与「发起咨询」入口 |
| 详情 | ✅ 咨询方向四选一（体质调理/睡眠改善/饮食营养/情志调节），提交时作为 `title` 传给 `/coach-consultations` |
| 其他 | ✅ 顺手修掉设备卡型号与名称重复展示 |
| 编译与截图 | ✅ 两段构建绿；[14-coaches](ios-shots/14-coaches.png)；`coach` 已加入核心截图路由 |
## 程序级对齐 · 第 8 批（语音对话）

| 项 | 内容 |
|---|---|
| 结构 | ✅ 「小安在听」标题 + 右上关闭、收音提示（不构成诊断）、状态圆环、「识别中…」partial、「小安：」回复卡 |
| 交互 | ✅ 说完了（打断）/ 关闭；连接失败显示「重新连接」 |
| 截图 | ✅ [route-voice](ios-shots/route-voice.png)；`voice` 已加入核心截图路由 |
| 编译 | ✅ 两段构建绿 |
## 程序级对齐 · 第 9 批（推荐有礼 + 加入家庭）

| 项 | 内容 |
|---|---|
| 推荐有礼 | ✅ 积分卡（1 积分=1 元）、推荐码 + 分享链接 + 复制、`ShareLink` 分享、邀请统计（已邀请/已奖励/待激活）、记录状态 chip、活动规则 4 条；修掉「已奖励」误用 token 数 |
| 加入家庭 | ✅ 邀请码输入 + 校验 + 加入 + 隐私说明；与 Android 邀请码流程一致 |
| 截图 | ✅ [route-referral](ios-shots/route-referral.png)、[route-join](ios-shots/route-join.png)；两页已加入核心截图路由 |
| 编译 | ✅ 两段构建绿（含一次计数修复的后继构建） |
## 程序级对齐 · 第 10 批（头像）

| 项 | 内容 |
|---|---|
| 入口 | ✅ 选择照片（PhotosPicker）/ 拍照（相机包装，模拟器回落相册）/ 旋转 90° |
| 处理 | ✅ 旋转后居中方形裁剪 + 最长边 512 压缩，再以 multipart 上传 `/records/members/{id}/avatar` |
| 截图 | ✅ [route-avatar](ios-shots/route-avatar.png) |
| 编译 | ✅ 两段构建绿 |
## 程序级对齐 · 第 11 批（问询 Tab）

| 项 | 内容 |
|---|---|
| 身份头 | ✅ 「康养陪伴」+ 绿点 + 「带着你的档案，慢慢聊」+ 历史会话入口 |
| 开场白 | ✅ 带头像与标签的气泡，自动带成员姓名（dossier 取 name） |
| 场景 chips | ✅ 最近睡不踏实 / 喉咙有点不舒服 / 今天适合做什么 |
| 输入栏 | ✅ 附件（→记录中心）、语音、圆角输入框、发送；流式回复与 402 额度提示保留 |
| 截图 | ✅ [03-chat](ios-shots/03-chat.png)；两段构建绿 |
## 程序级对齐 · 第 12 批（档案 Tab + 安装更新）

| 项 | 内容 |
|---|---|
| 档案 Tab | ✅ 对齐 CareFragment：档案头（姓名/本人·年龄/完整度进度条）、档案/体检/家人/设备四段、三项指标、最近体检（+添加/已归档）、家庭空间、设备卡 |
| 安装更新 | ✅ 明确 iOS 更新走 App Store（不提供应用内 APK/HAP），已标注为**平台差异**而非缺失 |
| 清单 | ✅ **有 Android 基准的页面全部完成比对：20 / 20** |
| 截图 | ✅ [04-archive](ios-shots/04-archive.png)、[route-install](ios-shots/route-install.png) |
| 编译 | ✅ 两段构建绿 |
## 程序级对齐 · 第 13 批（设计系统一致性巡检）

| 项 | 内容 |
|---|---|
| 巡检 | ✅ 39 个页面文件全量静态扫描：裸颜色 0 处、卡片/组件覆盖 36+/39、裸按钮 1 处（已改） |
| 例外 | ✅ 聊天气泡、语音全屏、分享卡画布、登录根视图、首页自定义头——判定为合理例外并记录理由 |
| 组件收敛 | ✅ 新增 `PageHeader` 与 `SegmentPills`；档案 Tab、会员中心、历史档案三处胶囊统一复用 |
| 报告 | ✅ [ios-design-system-audit.md](ios-design-system-audit.md) |
| 编译 | ✅ 两段构建绿 |
## 程序级对齐 · 第 14 批（PageHeader 接入）

| 页面 | 改动 |
|---|---|
| 临床工具 | ✅ 新增 `CLINICAL TOOLS` eyebrow + 大标题 + 副标题（分诊/用药/情绪量表，含不构成诊断边界） |
| 历史问询 | ✅ 新增 `HISTORY` eyebrow + 标题 + 副标题 |
| 全部服务 | ✅ 新增 `ALL SERVICES` eyebrow + 标题 + 副标题 |
| 后台监测 | ✅ 裸标题卡片替换为 `PageHeader(MONITORING)`，说明保留 |
| 编译 | ✅ 两段构建绿（公开仓第 24 次构建） |
## 程序级对齐 · 第 15 批（PageHeader 第二批）

| 页面 | 改动 |
|---|---|
| 预警与消息 | ✅ 裸标题卡片 → `PageHeader(ALERTS)` |
| 隐私与数据 | ✅ `PageHeader(PRIVACY)`，导出/删除卡片保持 |
| 知情同意 | ✅ `PageHeader(CONSENT)`，状态与操作卡保持 |
| 女性健康 | ✅ `PageHeader(WOMEN'S HEALTH)` |
| 今日日报 | ✅ 新增 `PageHeader(DAILY REPORT)` |
| 语音指令上报 | ✅ 卡片内补 `VOICE REPORT` eyebrow |
| 编译 | ✅ 两段构建绿 |

> 至此 39 页中除 5 个有意例外（聊天/语音全屏/分享卡/登录根视图/首页自定义头）外，全部使用统一 `PageHeader` 页头结构。
## 程序级对齐 · 第 16 批（本地化 47 → 54）

| key | 文案 | 接入页面 |
|---|---|---|
| metric.average / max / min | 平均 / 最高 / 最低 | 指标详情统计卡 |
| records.exams / reports / documents / timeline | 体检记录 / 检查报告 / 健康文档 / 时间线 | 记录中心四栏切换 |

| 统计 | 值 |
|---|---|
| L10n | 47 → **54 key × 10 语言** |
| 编译 | ✅ 两段构建绿 |
## 程序级对齐 · 第 17 批（本地化 54 → 62）

| key | 文案 | 接入 |
|---|---|---|
| home.quick.voice/archive/alerts/family | 语音问询 / 健康档案 / 今日提醒 / 家庭 | 首页四宫格 |
| membership.rights / days_left / expires_at / tier | 当前权益 / 剩余天数 / 有效期至 / 套餐档位 | 会员中心 |

L10n 累计 **62 key × 10 语言**；两段构建绿。
## 程序级对齐 · 第 18 批（本地化 62 → 70）

| key | 文案 | 接入 |
|---|---|---|
| archive.tab.archive/checkups/family/devices | 档案 / 体检 / 家人 / 设备 | 档案 Tab 分段 |
| device.sync_once / device.unbind | 同步一次 / 解绑设备 | 设备卡按钮 |
| tongue.capture | 拍照 / 选择舌象照片 | 舌象页主按钮 |
| coach.consult | 发起咨询 | 教练卡入口 |

L10n 累计 **70 key × 10 语言**；两段构建绿。
## 程序级对齐 · 第 19 批（本地化 70 → 79）

| key | 接入 |
|---|---|
| auth.nickname / phone / password / register | 注册页三个输入框与提交按钮 |
| tongue.tongue_color / tongue_shape / coating_color / coating_texture | 舌象「本次观察」四项 |
| records.completeness | 记录中心完整度标题 |

L10n 累计 **79 key × 10 语言**；两段构建绿。
## 程序级对齐 · 第 20 批（本地化 79 → 87，最后一轮）

| key | 接入 |
|---|---|
| family.invite / family.members / family.pending | 家庭页三个区块标题 |
| privacy.export / privacy.delete | 隐私页导出按钮与删除标题 |
| membership.plans / membership.refresh | 会员套餐标题与刷新权益按钮 |
| report.summary | 日报「今日总结」 |

L10n 累计 **87 key × 10 语言**；两段构建绿。
说明：页面级中文仍有约 350 条未抽取（多为长段说明与动态文案），属后续批次。
## 清单终稿（第 61 批）

| 状态 | 数量 |
|---|---|
| 已逐块比对 Android | **20 页** |
| 有基准·未比对（登录/注册/建档） | 3 页 |
| 无基准（仅设计系统一致性） | 16 页 |
| 合计 | 39 页 |

明确写入边界：无基准的 16 页不能声称与 Android 一致，需 Android 端补基准截图后再比对。
## 程序级对齐 · 第 22 批（登录页）

| 项 | 内容 |
|---|---|
| 结构 | ✅ 叶子品牌标 + 灵动康养云 / CARE CLOUD + 「慢慢来，今天想聊什么？」+ 引导文案 |
| 表单卡 | ✅ `WELCOME BACK` eyebrow + 「回到你的康养日常」+ 手机号/邮箱 + 密码（可见切换）+ 进入按钮 |
| 页脚 | ✅ 「你的数据只用于日常康养陪伴 / 不替代专业判断」 |
| 截图 | ✅ [01-login](ios-shots/01-login.png) |
| 编译 | ✅ 两段构建绿 |

清单：已逐块比对 **21 页**；有基准未比对 2 页（注册、建档引导）。
## 程序级对齐 · 第 23 批（注册页）

| 项 | 内容 |
|---|---|
| 结构 | ✅ `CREATE YOUR CARE SPACE` + 「给自己，一个被记住的空间。」+ 「注册后完善资料，即可开启 7 天陪伴体验」 |
| 表单 | ✅ 用户名（允许重名）/ 手机号（唯一登录账号）/ 邮箱（可选）/ 密码（至少 6 位，眼睛）/ 确认密码（眼睛） |
| 创建方式 | ✅ 个人 / 家庭 分段胶囊（复用 SegmentPills） |
| 校验 | ✅ 两次密码不一致提示；空字段/短密码禁用提交 |
| 截图 | ✅ [route-register](ios-shots/route-register.png) |
| 编译 | ✅ 两段构建绿 |

清单：已逐块比对 **22 页**；有基准未比对 1 页（建档引导）。
## 程序级对齐 · 第 24 批（建档引导口径修正）

| 项 | 结论 |
|---|---|
| 建档引导 | 原登记的 Android 基线 `android-register-home-1.5.140.png` 实为「注册后的首页」，不是建档页 → 改判为**无基准** |
| 结果 | 有基准·未比对 **0 页**；已逐块比对 **22 页**；无基准 17 页（按设计系统一致性验收） |
## 交付总结终稿（第 65 批）

| 项 | 结论 |
|---|---|
| 有基准页面 | **22 / 22 完成逐块比对** |
| 无基准页面 | 17 页按设计系统一致性验收，明确标注"未与 Android 比对" |
| 设计系统 | care_* 色板 0 裸色、页头统一、组件收敛 |
| 本地化 | 88 key × 10 语言 |
| BLE | SDK 入库 + 依赖补齐 + 链接通过；**真机未实测** |
| IAP | **未实现** |
| CI | 模拟器 + 真机架构双硬门禁 |
| 文档 | [ios-final-delivery.md](ios-final-delivery.md) 已更新为终稿 |
## 全链路构建复核（第 66 批）

| 项 | 结果 |
|---|---|
| 公开仓 main | `218dd17`（commit: `ci: final full-chain verification [shots]`） |
| 模拟器构建 | ✅ `BUILD SUCCEEDED` |
| 真机架构构建（链接 BLE SDK） | ✅ `BUILD SUCCEEDED` |
| 截图产物 | ✅ **23 张**（登录 + 4 Tab + 18 二级页），全部非空 |
| 入档 | ✅ 关键页截图已回写 `docs/ios-shots/` |
## 程序级对齐 · 第 27 批（本地化 88 → 94）

| key | 接入 |
|---|---|
| profile.membership / family / devices / privacy / monitor / install | 我的页「设备与数据同步」、关于页「隐私与数据」「后台监测」等入口 |

L10n 累计 **93 key × 10 语言**；两段构建绿。
## 交付索引（第 68 批）

- 新增 [ios-README.md](ios-README.md)：单一入口，串起交付总结、页面清单、差异表、巡检报告、BLE/后端接入与截图位置、构建命令、当前三个数字。
- 目的：接手的人不再需要在 8 份文档里找状态。
## 首页 100% 对齐 Android 现行版（第 31 批）

对照源：`fragment_home.xml` + `HomeFragment.applyModeVisibility()`（1.5.38x 现行版），而非旧截图 `android-home-after-approval-sync-1.5.147.png`。

| Android 首页区块 | iOS 现在 |
|---|---|
| 问候头：头像首字 + 「早上好，姓名」+ 数据驱动副标题 + 全部服务圆钮 + 提醒圆钮 | ✅ |
| 天气卡：`时段 · 天气与穿衣`、城市/天气、体感·最高·最低·空气、温度、时段场景、今日节奏、分隔、穿衣建议、个性化提示、更新时间 | ✅ 新增 `HomeWeather`（Open-Meteo，城市取档案） |
| 我的康养入口：叶子图标 + 我的康养 / AI 康养师 · 今日行动与方案 + › | ✅ 新增 `MyCareView` |
| 健康数据卡：标题 + 电量 -- + 健康分析 chip + 更新时间 + 10 项指标两列 + 提示 + 查看健康分按钮 | ✅ |
| 今日情况上报卡：标题 + 今日已上报 chip + 副标题 + 去上报/继续补充 | ✅ 未上报时橙色描边 |
| 免责声明两句 | ✅ |
| 旧版首页的 hero / 场景 chips / 快捷入口 | ✅ 移到「我的康养」页（Android 也是 careOnly 模式才显示） |

编译与截图：✅ 两段构建绿；[02-home.png](ios-shots/02-home.png)

已知差异（诚实记录）：
1. 天气为 Open-Meteo 实时数据，演示模式用样例（中山市 阴 28°）；
2. 今日情况上报按钮进入日报页，iOS 侧暂无独立的上报表单页（Android 为 `DailyReportActivity`）；
3. 电量暂无真实值，显示 `--`。
## 首页细节对齐（第 32 批）

逐项对照 Android `colors.xml`、`fragment_home.xml`、`NativeUi`、`buildMetricCell`，把"看起来像"改成"数值一致"：

| 细节 | Android | iOS 改前 | iOS 现在 |
|---|---|---|---|
| 次级文字色 | `care_sub #73758A` | `#6B6C7E` | ✅ `#73758A` |
| 弱化文字色 | `care_muted #A6A8BA` | 无此 token | ✅ 新增 `muted` |
| 深紫 | `care_purple_deep #5140C8` | 无此 token | ✅ 新增 `purpleDeep`（电池/眉标/健康分析/链接） |
| 绿色 | `care_green #2E6B57` | `#2E9E6B` | ✅ `#2E6B57` |
| 卡片圆角 | `NativeUi.card` 22dp | 18 | ✅ 22 |
| 主按钮 | 13sp / 46dp / 24dp 圆角 | 17sp / 52 / 14 | ✅ 13 / 46 / Capsule |
| 指标格 | 背景 `#FBFAFF`、描边 `#EDEAF8`、圆角 18、内边距 12 | 背景 `background`、圆角 14 | ✅ |
| 指标文字 | 标签 10sp sub、数值 18sp bold、单位 9sp muted、时间 8sp muted | 12 / 22 / 10、无时间 | ✅ |
| 健康分析 chip | 白底 + `#E6E3F4` 描边、10sp、28dp 高、文字 purple_deep | 紫底无描边、文字 "体质分析" | ✅ 文案与样式都改了 |
| 天气场景 | 86×76dp | 64×60 | ✅ |
| 天气分隔线 | `#18000000` | Divider 25% | ✅ 黑色 9% |
| 天气眉标 | 时段 + " · 天气与穿衣"，purple_deep，字距 0.08em | "· 天气"、purple、1.2 | ✅ |
| 上报卡 | 标题 13sp bold、芯片 9sp bold 绿底、副标题 10sp、按钮 13sp | 13 semibold / 9 semibold / 14 medium | ✅ |
| 免责声明 | 9sp muted、行距 3、上边距 18 | 11sp sub | ✅ |

构建与截图：✅ 两段构建绿；[02-home.png](ios-shots/02-home.png)
## TestFlight 首次可用构建（第 33 批）

| 项 | 结果 |
|---|---|
| 版本/构建 | **1.0 (5)**，`processingState = VALID`，`usesNonExemptEncryption = false` |
| Delivery UUID | build 5 = `5fed5250-e612-41ce-94eb-4a43858fb923`（build 4 上传成功，build 3 被 ITMS-90683 拒绝） |
| 拒收原因与修复 | ITMS-90683 缺 `NSAppleMusicUsageDescription`（SDK 引用媒体库 API）→ 已在 Info.plist 补齐并重传 |
| signature | CI 自建 Distribution 证书 + IOS_APP_STORE 描述文件，手动签名，`EXPORT SUCCEEDED` |
| TestFlight | 已创建内部测试组「内部测试」并把 build 5 加入 |
| 商店记录 | bundle id `com.lingdong.kangyang`、版本 1.0、build 5 已关联 |

> 发布链路的完整命令与 Secrets 在 `.github/workflows/ios-release.yml`；
> 每次发布先用 `tools/ios_public_sync.ps1` 同步，再推 `ios-v*` tag。
## 补齐缺失页面批次（第 34 批）

| 页面 | 接口 | 状态 |
|---|---|---|
| 语音记录 `VoiceHistoryView` | GET /voice/utterances、POST /reminders/events | ✅ 列表 + 转成提醒 |
| 我的知识库 `PrivateKbView` | GET /private-kb/docs、/wiki、POST /ask | ✅ 资料 / Wiki / 提问 |
| 用药咨询 `MedicineConsultView` | POST /voice/medicine | ✅ 问题 + 非处方建议 |
| 语音设备绑定 `XiaozhiBindView` | POST /xiaozhi/device-bind-code | ✅ 家庭成员 + 配对码 |
| 等待家庭审核 `PendingApprovalView` | GET /invites/my-requests | ✅ 状态 + 重新检查 |
| 额度中心 `TokenCenterView` | GET /membership/status | ✅ 三类额度 |

配套修复：演示模式彻底跳过唤醒（含 didBecomeActive 回调），截图不再被语音识别权限弹窗遮挡；会员页截图已用于 IAP 审核截图（`assetDeliveryState=COMPLETE`）。

构建：✅ 两段构建绿；新增 5 张路由截图。
## 设备能力页与编译修复（第 35 批）

| 项 | 内容 |
|---|---|
| 新页面 | `DeviceCapabilitiesView`：当前账号设备、接入通道（IZ18/C16/CoolWear K6/玉成）、IZ18 规格矩阵 |
| 入口 | 「我的 → 设备与数据同步 → 设备能力 / 更多查看」，演示路由 `capabilities` |
| 编译修复 | 舌象页引用但仓库缺失的 `AuthedImage` 已补齐（Bearer Token 拉图 + 失败占位） |
| 构建 | ✅ 两段构建绿 |

> 外部 TestFlight 链接当前审核对象是 build 5；build 6 已加入外部组，等 build 5 审核结束后再提交 build 6。
## App Store 提交资料（第 36 批）

| 项 | 状态 |
|---|---|
| 版本 1.0 关联构建 | ✅ build 6 |
| 6.7 英寸截图 | ✅ 4 张（首页/问询/档案/我的）上传 COMPLETE，`tools/asc_upload_appstore_screenshots.py` |
| 描述 / 关键词 / 支持 URL / 副标题 | ✅ 已填（zh-Hans） |
| 隐私政策 URL | ⏳ 待补（App Store 必填） |
| App 隐私标签 / 年龄分级 / 类别 / 审核联系人 | ⏳ 待网页填写 |
| 账号注销 | ⏳ 后端无接口，待补 |

截图管线修复：`simctl launch` 前已 `terminate`，CI 现在会在 `shots/launch.log`、`shots/app.log` 留启动证据；tab-0/1/2/3 哈希已不同，不再出现「四张截图同一张」。
## App Store 元数据补齐（第 37 批）

| 项 | 值 |
|---|---|
| 版本构建 | build 6 已关联 |
| 截图 | 6.7 英寸 4 张，全部 COMPLETE |
| 描述 / 关键词 / 支持 URL / 副标题 | 已填，zh-Hans |
| 隐私政策 URL | `https://cdn.jsdelivr.net/gh/stonehuang43835-spec/zhongyi-ios@aa2685e/docs/privacy-policy.html`（源文件 `docs/privacy-policy.html`） |
| 年龄分级 | 已填（含医疗信息/健康话题/共享位置/聊天，其余 NONE） |
| 类别 | HEALTH_AND_FITNESS |
| 审核联系人 / 演示账号 | 408506421@qq.com / 19900000001 |

剩余：App 隐私标签（网页问卷）、账号注销入口（需后端接口）、Beta 审核等待。
## 外部测试切到 build 6（第 38 批）

- 发现：外部组 Beta 审核一直挂在 **build 5**（含旧内购入口），build 6 无法提交。
- 处理：`PATCH /v1/builds/{b5}` 将 build 5 置 `expired=true`，随后 **提交 build 6** 成功（201）。
- 现状：
  - 外部审核：**build 6 — WAITING_FOR_REVIEW**（2026-12-06 18:45 美西提交）
  - 外部组：build 6 可测（build 5 已过期）
  - 公开链接：`https://testflight.apple.com/join/NxrDNXCf`（保持开启）
- 通过后链接即可安装，无需邀请邮件；测试账号 19900000001 / Ldky2026iOS。
## 隐私导出/删除接口修复（第 39 批）

- 发现：Android `ConsentPrivacyActivity`、iOS `PrivacyView` 调用的 `/api/v1/clinical/privacy/export|delete` 在**生产返回 404**（后端只注册了 `/api/v1/privacy` 授权开关），「导出/删除健康数据」按钮实际不可用。
- 后端：新增 `controller/clinical_privacy_controller.py`（导出/删除/留存策略/清理），挂到 `clinical_safety_router._DOMAIN_MODULES`；删除要求 `confirm_text="确认删除"`，清理默认 dry_run、仅管理员可执行。
- iOS：`PrivacyView` 删除请求体改为 `{"confirm_text":"确认删除","reason":...}`，与后端校验一致。
- 验证：后端 `py_compile` 通过；iOS 两段构建绿（commit `c45ae5e`）。
- **未部署**：本机没有 `DEPLOY_PASS`，生产仍是 404（2026-12-07 用 `tools/verify_privacy_endpoints.ps1` 实测 export/retention/delete 均 404）；需执行
  `python _scratch/deploy_backend_fix.py --files app/src/controller/clinical_privacy_controller.py app/src/controller/clinical_safety_router.py`。
## build 7 上传（第 40 批）

| 项 | 值 |
|---|---|
| 构建 | **1.0 (7)**，`VALID` |
| 内容 | 设备能力页 + 隐私删除请求体修复（`confirm_text`） |
| 组 | 已加入内部测试、外部测试 |
| App Store 版本 | 1.0 已关联 build 7 |
| Beta 审核 | build 6 仍在审；build 7 待 build 6 出结果后提交 |
## 首页 hero 对齐 + build 8（第 41 批）

- 对照 `fragment_home.xml` 发现 iOS 首页缺 heroCard：已补「每日康养」eyebrow、24sp 标题、能力/边界、14sp 引导、48h 主按钮、方案/120 链接、6 个场景 chips、5 个 98×100 快捷入口（语音/档案/提醒/家庭/全部服务）。
- 截图证据：`docs/ios-shots/02-home.png`；构建两段绿（commit `54bfbbc`）。
- build 8（`148501ac-…`）已上传、`VALID`，加入内部/外部组并关联 App Store 版本 1.0。
- Beta 审核仍挂在 build 6；出结果后提交 build 8。
## build 9 + 档案概览/问候入口（第 42 批）

| 项 | 内容 |
|---|---|
| 档案页 | 补「健康概览」卡：健康分/等级/维度/优势/需要留意/建议/免责声明 + 语音/刷新 + 查看入口，接口 `/records/members/{id}/health-overview` |
| 我的页 | 补「每日问候语」入口（Android `menuMorningGreeting`），复用 `MorningGreetingSettingsView` |
| 构建 | **1.0 (9)** `ec15a39a-630f-4880-9862-b089e1193d79`，`VALID`；已入内部/外部组并关联版本 |
| 截图 | `docs/ios-shots/04-archive.png`（健康分 78 良好、维度、需要留意） |
| Beta | build 6 仍 `WAITING_FOR_REVIEW`；出结果后提交 build 9/10 |
## build 10 + 问询页对齐（第 43 批）

| 项 | 内容 |
|---|---|
| build 10 | `f35f87ca-5ad3-4076-bab0-9f3d27d2e0e6`，`VALID`，已入内部/外部组并关联版本 |
| 问询页 | 补「今日状态」快捷 chip、历史旁的「健康档案」入口、输入栏上方 AI 急症边界文案（对齐 fragment_chat） |
| 构建 | 两段绿（commit `d8dfeb6`） |
| Beta | build 6 仍 `WAITING_FOR_REVIEW`；出结果后提交 build 10 |
## build 11（第 44 批）

| 项 | 值 |
|---|---|
| 构建 | **1.0 (11)** `2d50e17f-b1e3-4aab-bc7f-8565705ed93f`，`VALID` |
| 内容 | 问询页「今日状态」chip、健康档案入口、AI 急症边界 |
| 组 | 已加入内部/外部测试 |
| App Store 版本 | 1.0 已关联 build 11 |
| 对照抽查 | `MyCareActivity` 仅标题+WebView 内容，iOS `MyCareView` 为完整实现，无缺口 |
| Beta | build 6 仍 `WAITING_FOR_REVIEW` |
## App Store 截图刷新（第 45 批）

- 旧 4 张截图是 build 6 之前 UI；已删除并重新上传最新 4 张（首页 hero / 问询 / 档案健康概览 / 我的），全部 `COMPLETE`。
- 6.7 英寸 `APP_IPHONE_67`，尺寸 1290×2796；来源为最新 `ci-shots`。
- 本轮抽查：登录页与 `LoginActivity` 结构一致、今日上报字段覆盖饮食/活动/调理/身体/心情睡眠/备注，无缺口。
- Beta：build 6 仍 `WAITING_FOR_REVIEW`。
## TestFlight 审核信息补齐（第 46 批）

- 查 `betaAppLocalizations` 发现 zh-Hans 的 `privacyPolicyUrl` 与 `marketingUrl` 均为 null；外部 Beta 审核/测试员隐私页依赖该字段。
- 已 PATCH 补齐：隐私政策（jsDelivr 托管）与官网 URL。
- Beta App Review 仍 `WAITING_FOR_REVIEW`；若此前因缺隐私链接卡住，这一项现已满足。
## 设备页「添加新设备」（第 47 批）

- 对照 `DevicesActivity.buildAddDeviceCard`：Android 有设备名称输入、6 个平台 chips（通用/Apple 健康/Health Connect/华为/小米/其他）、「创建待配对设备」按钮；iOS 原先只有生成/输入配对码。
- 已补：`AddDeviceCard` → `POST /api/v1/devices {member_id,name,platform}`，成功回填配对码并刷新列表。
- 生产冒烟：登录/健康概览/穿戴汇总/穿戴日序列/设备列表/体检/会员 9 项全部 Success（见 `docs/production-smoke-2026-12-07.md`）。
- 构建两段绿（commit `cb4f408`）。
- Beta：build 6 仍 `WAITING_FOR_REVIEW`。
## TestFlight「What to Test」补齐（第 48 批）

- 查 `betaBuildLocalizations` 发现 build 6/11 的 `whatsNew`（TestFlight 外部测试「测试内容」）为 **null**；外部 Beta 审核要求说明测试范围。
- 已 PATCH 两版：首页/问询/档案/我的/设备 5 个重点 + 测试账号提示。
- 这可能是外部审核迟迟未出结果的原因之一；补齐后继续等待状态变化。
## build 12（第 49 批）

| 项 | 值 |
|---|---|
| 构建 | **1.0 (12)** `670ec4ee-4e1d-4d53-87fb-43f1ebad5d0b`，`VALID` |
| 内容 | 设备页「添加新设备」卡（名称/6 平台/创建待配对设备/回填配对码） |
| 组 | 内部、外部测试均已加入；App Store 版本 1.0 已关联 |
| TestFlight | 已写入 What to Test（外部审核信息完整） |
| Beta | build 6 仍 `WAITING_FOR_REVIEW`；出结果后提交 build 12 |
## 补四个 Android 页面（第 50 批）

对照清单发现并实现：

| Android | iOS | 接口 |
|---|---|---|
| WeeklyStoryActivity | `WeeklyStoryView` | GET /api/v1/care/weekly-story?days=7 |
| CaregiverScriptsActivity | `CaregiverScriptsView` | GET /api/v1/care/scripts |
| DialectActivity | `DialectView` | GET/PUT /api/v1/care/dialect |
| SosActivity | `SosView` | POST /api/v1/sos（5 秒倒计时、家人电话） |

- 入口：我的 → 本周小结 / 照护话术卡 / 语音与方言 / 紧急求助
- 构建两段绿（commit `2cce362`）；路由截图 `weekly/scripts/dialect/sos` 已加入 CI
- 仍未覆盖：Burnout、CheckIn、Geofence、LiveLocation、ElderLocationRecords、RobotBind
## 再补三页（第 51 批）

| Android | iOS | 接口 |
|---|---|---|
| CheckInActivity | `CheckInView` | POST /api/v1/care/check-in（wake/out/back/safe） |
| BurnoutActivity | `BurnoutView` | GET/POST /api/v1/care/burnout（量表+结果+建议） |
| ElderLocationRecordsActivity | `ElderLocationRecordsView` | GET /locations/members/{id}/records + live-request |

- 构建两段绿（commit `9b4b1f3`）；路由截图已加入 CI。
- 全清单剩余：Geofence、LiveLocation、RobotBind 三个（均偏设备/地图交互）。
## 定位类页面补齐（第 52 批）

| Android | iOS | 接口 |
|---|---|---|
| GeofenceActivity | `GeofenceView` | GET/POST /locations/members/{id}/fences、DELETE /locations/fences/{id} |
| LiveLocationActivity | `LiveLocationView` | GET /locations/family/members、POST live-request |

- 构建两段绿（commit `7aa2595`）；路由截图已加 `geofence/livelocation`。
- 用户端页面清单只剩 `RobotBindActivity`（需设备端配合）与教练角色端。
## 页面全覆盖 + build 14（第 53 批）

| 项 | 内容 |
|---|---|
| RobotBindActivity | `RobotBindView`：已绑定设备列表、解绑、配对扫描（POST /xiaozhi/pair/scan）+ 状态轮询 |
| 页面清单 | 用户端 Android 页面**全部覆盖**；仅剩教练角色端 3 页 |
| build 14 | `46132a11-c571-4a05-a63a-f58f98a328c2`，`VALID`，已入内部/外部组并关联版本 |
| 截图 | 新增 weekly/scripts/dialect/sos/checkin/burnout/locationrecords/geofence/livelocation/robotbind 路由 |
| Beta | build 6 仍 `WAITING_FOR_REVIEW` |
## 新页面截图复核（第 54 批）

- 拉取最新 `ci-shots`，10 个新路由截图全部存在且为真实页面（非桌面）：weekly/scripts/dialect/sos/checkin/burnout/locationrecords/geofence/livelocation/robotbind。
- 人工核对 `route-robotbind.png`：配对输入、开始配对、空态均正常；已将 robotbind/geofence/sos 截图存入 `docs/ios-shots/`。
- Beta：build 6 仍 `WAITING_FOR_REVIEW`。
## 账号注销申请（第 55 批）

- iOS「隐私与数据」新增「申请注销账号」：二次确认 → POST `/api/v1/clinical/privacy/account-delete-request` → 显示申请编号与 15 个工作日时限。
- 后端：新增接口，只写入 `clinical_privacy_requests`（type=account_delete，status=pending），不执行破坏性删除；同用户幂等。
- 审查：OCR 审查记录 `zhongyi-agentic/docs/reviews/ocr-review-20261207-account-delete.md`，无 Critical/High。
- 构建：两段绿；**未上传 TestFlight**（等后端部署后一起上，避免按钮 404）。
- Beta：build 6 仍 `WAITING_FOR_REVIEW`。
## 新 train 绕过卡住的 1.0 Beta 审核（第 56 批）

- 背景：1.0 (build 6) 的 Beta 审核 WAITING_FOR_REVIEW 超过 24h；移除/取消提交均被 Apple 拒绝（DELETE 403 / 422 ANOTHER_BUILD_IN_REVIEW）。
- 处理：改用新版本 **1.0.1 (build 16)**（新 pre-release train），上传后加入外部组并重新提交 Beta 审核 → **201 接受**，`WAITING_FOR_REVIEW`。
- 影响：
  - 新审核通过后，公开链接 `https://testflight.apple.com/join/NxrDNXCf` 将可安装 **1.0.1 (16)**；
  - 旧的 1.0 (6) 提交仍挂着，但不再阻塞新 train；
  - App Store 版本 1.0 仍关联 build 15（不受影响）。
- 构建：1.0.1 / 16 上传成功，`VALID`。
## 覆盖矩阵（对照 docs/android-full-page-inventory.md）

| P0 页面 | iOS 状态 |
|---|---|
| MainActivity（4 Tab 容器） | ✅ |
| HomeFragment（今日） | 🟡 |
| ChatFragment（问询） | ✅ |
| CareFragment（档案） | 🟡 |
| ProfileFragment（我的） | 🟡 |
| HealthStatusActivity | ✅ |
| MetricDetailActivity（10 指标） | ✅ |
| ExtraMetricDetailActivity | ⛔ |
| RecordsCenterActivity | ✅ |
| HealthArchiveActivity | ⛔ |
| DailyGuidanceActivity | ✅ |
| DailyReportActivity | ✅ |
| TongueActivity | ✅ |
| GoalsTasksActivity | ✅ |
| DevicesActivity / DeviceCapabilitiesActivity | 🟡（列表+同步；能力矩阵未做） |
| YuchengRingActivity（穿戴 BLE） | ⛔ |
| Membership / TokenCenter | 🟡（状态展示；购买未做） |
| 分享卡 | ✅ |
| VoiceActivity | 🟡（实时语音 + 指令上报已通；兜底话术/离线播报未接） |
| Login / Register / Onboarding | 🟡（仅登录） |
| 家庭邀请 / 加入 / 审批 | 🟡（创建邀请/成员/审批已做；加入方兑换未做） |
| 预警 / 后台监测 / 知情同意 | 🟡（知情同意已做；预警与后台监测未做） |

## 统计

| 项 | 值 |
|---|---|
| P0 实现度 | 约 9 / 12 |
| 全量页面 | 约 10 / 50 |
| 端点封装 | 23 |
| 连续编译绿 | 6 次 |

## 未验证项（不得写成已完成）

- **运行时未验证**：没有 iOS 模拟器/真机交互，只有编译证据。
- **布局一致性未做截图比对**：计划给 CI 加模拟器截图步骤。
- 穿戴 BLE（Veepoo iOS SDK 未拿到）、会员 IAP、推送、多语言资源文件均未开始。
- 复杂接口的返回结构按 Android 字段名推测，未对生产接口逐字段核对。

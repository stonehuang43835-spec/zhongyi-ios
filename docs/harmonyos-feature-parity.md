# 鸿蒙端与 PC 用户端功能对齐清单

基准：`zhongyi-agentic/frontend/src/router/index.tsx` + `src/views`。
目标：HarmonyOS 原生 ArkUI，不使用 WebView；后端 API 与 PC 共用。
当前版本：`hardware/harmonyos/LingdongKangyang`，debug 自动签名 HAP。

状态说明：✅ 已一致；⚠️ 部分实现；❌ 未实现。

## 账号与入口

| 功能 | PC 路由/页面 | 鸿蒙状态 |
|---|---|---|
| 用户登录 | `/login/public` | ✅ |
| 用户注册 | `/register/public` | ⚠️ 已实现，待真机验证 |
| 用户协议/隐私同意 | 注册/登录组件 | ⚠️ 注册协议勾选+健康咨询知情同意已实现 |
| 邀请落地页 | `/invite` | ❌ |
| 关于页 | `/about` | ⚠️ 关于/隐私说明已实现 |
| 会员/付费墙 | `/membership`, `PaywallModal` | ⚠️ 状态/套餐/开通下单+mock 支付已实现；华为支付待接 |

## 引导与档案

| 功能 | PC 页面 | 鸿蒙状态 |
|---|---|---|
| 首次引导 | `/onboarding` | ⚠️ 已实现基础字段，待真机验证 |
| 档案首页 | `/records` | ⚠️ 仅汇总 |
| 成员档案 | `/records/member/:id` | ⚠️ 仅摘要 |
| 基本信息编辑 | `BasicInfoEditor` | ⚠️ 姓名/性别/生日/身高/体重/地址/体质/备注 |
| 健康资料编辑（过敏/用药/既往/家族/手术/疫苗/生活方式/补充剂/备注） | `ProfileEditor` | ⚠️ 过敏/用药/既往/家族/手术/疫苗/补充剂/备注已实现追加；编辑删除待补 |
| 家庭/成员切换 | `RecordsHome` | ❌ |
| 体检列表/详情/指标 | `CheckupsPanel` | ⚠️ 列表+指标详情已实现，待验证 |
| 文档列表/上传/解析进度/原文 | `DocumentsPanel` | ⚠️ 列表/上传/解析/原文详情已实现，待验证 |
| 目标与任务 | `GoalsTasksPanel` | ⚠️ 列表+新建+进度+完成/跳过/取消/删除已实现 |
| 设备与数据 | `DevicesPanel` | ⚠️ BLE 心率/血压/血氧/体重/体温/血糖解析+同步已实现 |
| 康养画像 | `PersonaPanel` | ❌ |
| 时间线 | `TimelinePanel` | ⚠️ 时间线+待确认更新应用已实现 |
| 趋势 | `TrendsPanel` | ⚠️ 异常数/指标/建议列表已实现，图表待补 |
| 更新记录 | `UpdatesPanel` | ❌ |
| 历史记录 | `/records/history` | ⚠️ 已实现列表，待真机验证 |

## 问询

| 功能 | PC 组件 | 鸿蒙状态 |
|---|---|---|
| 文本问询 | `PublicPortal` / `PortalComposer` | ✅ 流式逐句回复 |
| 流式回复 | SSE/流式接口 | ⚠️ 已接入 `/voice/turn/text-stream`，待真机验证 |
| 历史会话/消息 | `PortalSidebar` | ❌ |
| 附件上传 | `PortalComposer` | ⚠️ 图片选择/预览/base64 随流式请求发送 + 后端透传已部署 |
| 舌象分析 | `Tongue` | ⚠️ 选图/上传/分析结果+问询自动提交已实现 |
| 知情同意 | `PortalConsentModal` | ⚠️ 问询前同意/状态已实现，撤回/版本升级待补 |
| 风险/安全提示 | `PortalSafetyBanner` | ⚠️ 回复中急症/心理危机/用药安全标记已提示 |
| 用药安全卡 | `PortalMedicationSafetyCard` | ⚠️ 问询回复用药安全标记已提示 |
| 升级工单 | `PortalEscalationModal` | ❌ |
| 右侧信息面板 | `PortalRightPanel` | ❌ |
| 模型管理 | `/public/models` | ⚠️ 供应商/模型列表+选择+模型指定已实现；API Key 验证/增删待补 |

## 临床工具（用户端）

| 功能 | 路由 | 鸿蒙状态 |
|---|---|---|
| 结构化问询 | `/clinical/consultation` | ⚠️ 症状分级/用药检查/SOAP 记录已实现 |
| 预防保健 | `/clinical/preventive` | ⚠️ 已实现建议列表 |
| 心理量表 | `/clinical/mental` | ⚠️ PHQ-9/GAD-7 已实现，历史记录待补 |

## 康养师与专业端

| 功能 | 路由 | 鸿蒙状态 |
|---|---|---|
| 康养师列表 | `/coaches` | ⚠️ 列表+详情+发起咨询+消息会话已实现 |
| 康养师主页 | `/coach/profile` | ❌ |
| 用户咨询列表 | `/coach-consultations` | ❌ |
| 专业端登录/门户 | `/login/professional`, `/professional` | ❌（PC 角色端，建议保留 PC） |
| 升级工单工作台 | `/professional/escalations` | ❌（PC 角色端） |
| 管理端登录/门户 | `/login/admin`, `/admin` | ❌（PC 角色端） |
| 知识采集/设置 | `/admin/knowledge`, `/admin/settings` | ❌（PC 角色端） |

## 真机验证（2026-11-24）

附加：
- 知情同意版本 bug 已修（`2026-11-v1`），后端接受成功；
- 问询回填已修复：ForEach key 加入消息文本，真机验证回复正常显示；截图 `docs/harmony-chat-keyfix.jpeg`。

- HDC 已连接 HUAWEI Mate 70（3AP0224B08082037）
- 安装 `entry-default-signed.hap`：成功
- 启动 EntryAbility：成功
- 新账号注册/登录：成功
- 首次引导提交：成功
- 首页真实数据：成功（鸿蒙测试，完整度 8%）
- 健康档案页：成功（真实档案摘要 + 功能入口）
- 截图：`docs/harmony-verified-home3.jpeg`、`docs/harmony-verified-records.jpeg`

## 第 47 轮接口验证

- 测试账号 `13900000001` 上传文档：HTTP 200，生成文档 `ddf1943d...`；
- `POST /clinical/triage`、`medication/check`、`mental/phq9`、`consultations` 均 200；
- 目标创建/更新/删除 200；
- 所有用户端 GET 接口 200。

## 第 46 轮真机补充

- 鸿蒙键盘避让已验证；
- BLE 扫描 401 已修，真机发现 18 台 BLE 设备；
- 健康工具页面打开正常（症状分级/舌象/SOAP/量表/用药/预防）。

## 键盘遮挡修复（第 42 轮）

- Android 1.3.1/16 构建并上传在线更新；
- HarmonyOS 真机键盘避让验证通过；
- 鸿蒙 BLE 扫描已修复：过滤器改用 `[{}]`，真机发现 18 台 BLE 设备；截图 `docs/harmony-ble-scan3.jpeg`。


- HarmonyOS：EntryAbility 设置 KeyboardAvoidMode.RESIZE；
- Android：ChatFragment/ConsultationChatActivity/ClinicalToolsActivity/LoginActivity 应用 IME insets 底部避让；
- HarmonyOS 真机截图：`docs/harmony-keyboard-fix.jpeg`；
- Android 1.3.1/16 构建成功并已上传在线更新。

## 第 41 轮真机修复

- 问询回复卡“…”根因：ForEach key 只用 role+index，文本更新不复用；
- key 改为含文本长度/前 8 字，真机验证正常显示完整回复；
- 知情同意、登录、引导、首页、档案真机通过。

## 第 39 轮真机调试

- 已验证安装/启动/登录/首次引导/首页/健康档案；
- 修复知情同意版本 `2026-11-v1`；
- 问询后端返回 200，但 HarmonyOS 客户端 await 不返回，AI 一直“…”；http/RCP + 超时均未解决，仍待定位。

## 第 35 轮进展

- 问询选图后自动调用舌象分析；
- 分析结果随流式问询 `tongue_analysis` 提交；
- 发送后清理附件与舌象上下文；
- 签名 HAP 重新打包。

## 第 34 轮进展

- 鸿蒙端用户功能开发达到可联调里程碑；
- 已打包 `hardware/harmonyos/lingdong-kangyang-harmonyos-1.0.0.hap`；
- 全 ETS 无 WebView/ArkWeb；
- 设备仍未连接，真机验证待进行。

## 第 33 轮进展

- 模型设置页读取内置供应商/模型列表；
- 支持点击模型自动填充 Provider/Model ID/Name；
- 模型配置随流式问询发送；
- 签名 HAP 构建成功。

## 第 32 轮进展

- 我的新增「模型」设置页；
- 可指定 Provider ID / Model ID / Model Name；
- 设置随流式问询发送 `model_configuration`；
- 签名 HAP 构建成功。

## 第 31 轮进展

- 目标支持删除归档；
- 任务支持取消；
- 操作后自动刷新；
- 签名 HAP 构建成功。

## 第 30 轮进展

- 后端 VoiceTurnRequest 附件/舌象透传已部署到测试服；
- 后端容器重启后健康检查正常；
- 签名 HAP 构建保持成功；设备未连接。

## 第 29 轮进展

- 问询支持选图、预览、移除；
- 图片压缩为 base64 data URL 随流式问询发送；
- 后端 VoiceTurnRequest 增加 attachments/tongue_analysis 透传字段；
- 签名 HAP 构建成功；后端改动待部署验证。

## 第 28 轮进展

- 健康工具新增舌象分析；
- 系统图片选择器选舌象照片；
- 图片转 base64 上传 `/tongue/analyze`；
- 展示舌色/舌形/苔色/苔质/分析/证候提示；
- 签名 HAP 构建成功。

## 第 27 轮进展

- BLE 新增体重 2A9D、体温 2A1C、血糖 2A18 解析；
- 支持英制/摄氏/华氏/血糖单位换算；
- 六类标准指标均可同步到档案；
- 签名 HAP 构建成功。

## 第 26 轮进展

- BLE 新增标准血压 2A35、血氧 2A5E/2A5F 解析；
- 血压/血氧自动同步到设备档案；
- 统一 BLE 指标同步方法；
- 签名 HAP 构建成功。

## 第 25 轮进展

- BLE 心率每 5 秒同步到后端设备；
- 首次读取自动创建设备记录；
- 显示“已同步到健康档案”；
- 接入 `/devices`、`/devices/{id}/sync`；
- 签名 HAP 构建成功。

## 第 24 轮进展

- BLE 设备可点击连接；
- 连接后读取 GATT 服务；
- 查找标准心率服务并开启通知；
- 实时解析并显示心率；
- 签名 HAP 构建成功。

## 第 23 轮进展

- 鸿蒙设备页增加标准 BLE 扫描；
- 申请 ACCESS_BLUETOOTH 权限；
- 展示设备名、服务标签、信号、设备 ID；
- 支持停止扫描；
- 签名 HAP 构建成功。

## 第 22 轮进展

- 目标支持「记录进度」并 PATCH current_value；
- 进度更新后自动刷新；
- 签名 HAP 构建成功。

## 第 21 轮进展

- 问询改为流式逐句回复；
- 使用 `http.requestInStream` 消费 `/voice/turn/text-stream`；
- 逐句更新 AI 消息，完成后落全文；
- 安全提示仍生效；
- 签名 HAP 构建成功。

## 第 20 轮进展

- 问询回复自动识别急症预警/心理危机/立即就医/120/用药安全标记；
- 显示红色安全提示条，可关闭；
- 签名 HAP 构建成功。

## 第 19 轮进展

- 会员套餐支持「开通」；
- 创建订单 + mock 支付，成功后刷新会员状态；
- 接入 `/membership/orders`、`/membership/orders/{id}/pay`；
- 签名 HAP 构建成功。

## 第 18 轮进展

- 目标页支持新建目标（标题/目标值/单位）；
- 任务页支持新建任务；
- 新建后自动刷新；
- 签名 HAP 构建成功。

## 第 17 轮进展

- 新增「我的康养咨询」列表；
- 新增咨询详情与消息会话；
- 支持发送补充消息、展示康养师建议；
- 接入 `/coach-consultations` 列表/详情/消息；
- 签名 HAP 构建成功。

## 第 16 轮进展

- 康养师列表可进入详情；
- 详情展示城市/年限/评分/咨询次数/擅长/简介；
- 支持提交康养咨询问题；
- 接入 `/coaches/{id}`、`/coach-consultations`；
- 签名 HAP 构建成功。

## 第 15 轮进展

- 新增 SOAP 咨询记录页：主诉/现病史/既往史/家族史/年龄/性别；
- 生成 Subjective/Objective/Assessment/Plan；
- 历史咨询记录列表；
- 接入 `/clinical/consultations` 创建/列表；
- 签名 HAP 构建成功。

## 第 14 轮进展

- 注册页增加用户协议/隐私政策勾选，未勾选不能注册；
- 协议页复用关于与隐私；
- 签名 HAP 构建成功。

## 第 13 轮进展

- 新增「关于与隐私」页：版本、定位、隐私说明、服务地址；
- 修复登录页应用图标缺失；
- 签名 HAP 构建成功。

## 第 12 轮进展

- 新增 PHQ-9 / GAD-7 心理量表；
- 支持题目作答、提交计算、得分/程度/建议展示；
- 接入 `/clinical/mental/phq9|gad7`；
- 签名 HAP 构建成功。

## 第 11 轮进展

- 首页新增「健康工具」入口；
- 症状分级：调用 `/clinical/triage`，展示分级/建议/行动；
- 用药安全：多药检查，展示风险/建议；
- 预防保健：按年龄/性别读取建议列表；
- 签名 HAP 构建成功。

## 第 10 轮进展

- 问询页增加健康咨询知情同意卡；
- 未同意时禁止发送，同意后写入后端；
- 接入 consent status/accept API；
- 签名 HAP 构建成功。

## 第 9 轮进展

- 任务支持完成/跳过；
- 待确认档案更新支持一键应用；
- 签名 HAP 构建成功。

## 第 8 轮进展

- 新增会员中心：会员状态、套餐、到期、剩余天数；
- 新增康养师列表：城市、年限、介绍、评分、在线状态；
- 「我的」页增加会员/康养师入口；
- 签名 HAP 构建成功；继续开发，未连接设备。

## 第 7 轮进展

- 新增体检趋势页：异常指标数、指标数据点分析、生活方式建议；
- 新增设备列表页：读取后端已登记设备、平台/型号/状态/最近同步；
- 签名 HAP 构建成功；按用户要求继续开发，暂不连接设备。

## 第 6 轮进展

- 新增目标与任务页（GET goals/tasks）；
- 新增健康时间线页，附带待确认更新数量；
- 签名 HAP 构建成功；按用户要求先完成开发，暂不连接设备。

## 第 5 轮进展

- 档案编辑补齐 7 类资料：过敏、用药、既往史、家族史、手术史、疫苗接种、补充剂（按行追加）；
- 原有体质/备注/基础信息保留；
- 签名 HAP 构建成功；设备仍未连接。

## 第 4 轮进展

- 新增体检详情页：展示体检指标、参考范围、异常标记；
- 新增文档详情页：展示状态、错误和解析原文，可触发解析；
- 文档列表点击改为打开详情；
- 签名 HAP 构建成功；设备仍断开。

## 第 3 轮进展

- 新增文档上传：DocumentViewPicker 选文件 + RCP MultipartForm 上传；
- 新增文档解析触发（点击文档项）；
- 注册、Onboarding、历史代码继续保留；
- 签名 HAP 构建成功；设备仍未连接，未做真机验证。

## 第 2 轮进展

- 新增注册页，注册后自动登录；
- 新增首次引导页（姓名/性别/生日/身高/体重/城市），完成后回到首页；
- 新增历史记录列表页；
- 注册、Onboarding、历史 API 已接入；
- 签名 HAP 构建成功；设备再次断开，未完成真机安装。

## 第 1 轮进展

- 已接 `PATCH /records/members/{id}` 和 `PATCH /records/members/{id}/profile`（HarmonyOS HTTP 不支持 PATCH，改用 RCP）；
- 新增档案编辑页：姓名、性别、出生日期、身高、体重、地址、体质、备注；
- 新增体检列表页、健康文档列表页，真实调用后端；
- 签名 HAP 构建通过；真机安装验证时设备断开，待重连。

## 结论与顺序

当前鸿蒙端只完成登录、首页、基础问询、档案摘要、我的，**尚未达到 PC 用户端一致**。

P0：注册/协议 → 引导 → 档案资料编辑 → 体检详情 → 文档上传/详情 → 历史。
P1：问询流式/附件/舌象/同意/安全提示 → 临床三页 → 会员 → 康养师。
P2：目标/设备/时间线/趋势/更新/画像 → 模型管理 → 关于/隐私。
专业端和管理端属于 PC 角色工作台，默认不放进手机用户端；如果要求移动化，单独立项。

每完成一项，必须：原生 ArkUI、真机 HAP 构建安装、对照 PC 截图/交互验证、更新本清单。

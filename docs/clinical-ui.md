# 临床安全 UI（知情同意 / 急症横幅 / 用药安全卡 / 结构化问诊 / 预防保健 / 心理量表 / 转人工）

> 任务：task-78（P0/P1 前端）
> 范围：仅 `frontend/` 与本文档；不改后端/compose；不新增依赖；Windows + UTF-8。
> 后端接口（task-75/76 并行开发，验证时已上线）：`/api/v1/clinical/*`。
> 设计语言：沿用 2026-11 黑/白/灰主色 + `#F37021` 橙色点缀；Icon 复用 `components/common/Icons` 与既有 `lucide-react`。

---

## 1. 功能

### 1.1 知情同意（版本化、可查看/撤回）

- 进入用户对话页（`/public`）先 `GET /api/v1/clinical/consent/status`；
- 未同意（或已同意但 `up_to_date=false`）时弹出**版本化知情同意 Modal**：非诊断/非处方、急症拨打 120、心理危机热线 12356、隐私与数据使用、人工转接；
- 同意前**输入区禁用**（`PortalComposer` 的 `disabled` + `disabledHint`），可点「不同意，暂不使用问答」关闭弹窗（顶部 / 侧栏「知情同意与安全」入口可再次打开）；
- 同意：`POST /api/v1/clinical/consent`（`consent_type=health_consultation` + 当前版本）；已同意后从顶部盾牌图标 / 侧栏入口「查看版本、同意时间、撤回」；
- 撤回：`POST /api/v1/clinical/consent/revoke`，撤回后问答立即暂停；
- 接口 404/网络异常时**本地降级**：同意状态读/写 `localStorage`（`zhongyi_clinical_consent_v1`），弹窗内提示「评分暂不可用，已本地留痕」，不阻塞使用。

### 1.2 急症 / 心理危机横幅（发送前分诊）

- 发送前调用 `POST /api/v1/clinical/triage`（`text` + 会话画像 `profile{age,sex}`）；
- `emergency` / `crisis`：**红色横幅 + 阻断发送**，给出「呼叫 120」/「拨打心理援助热线 12356」、识别到的危险信号、现场处理动作、「转人工」按钮；输入区同时禁用并显示「普通问答已暂停」；
- `urgent`：橙色横幅「建议尽快线下就医」，**不阻断**，可关闭；
- `self_care` / `outpatient`：静默，不显示横幅；
- triage 接口不可用（404/超时/500）时使用**本地红旗症状识别**兜底（胸痛/呼吸困难/意识不清/抽搐/大出血/自杀念头等，含简单否定词过滤），横幅标注「急症识别服务未就绪，已用本地红旗症状识别」；
- 后端回答中的 `【急症预警】` / `【心理危机】` 标记，以及 chat_gate 的 SSE `clinical_safety` 事件，也会生成同样的横幅（来源标注「来自本次回答的安全预警」）。聊天服务已接入 chat_gate（`chat_servcie.py`），阻断流会先发 `clinical_safety` 事件并自动创建升级工单，前端会展示工单号；
- **本地红旗补充识别（安全网）**：即使后端 triage 返回 outpatient/self_care，只要本地红旗规则命中 emergency/crisis，前端也会按急症处理并阻断发送（横幅标注「已结合本地红旗症状识别」）——宁可误报不可漏报；

### 1.3 用药安全卡（回答标记解析）

- 解析后端回答中的 `【用药安全提示】` / `【用药安全阻断】` 段落（chat_gate 前缀），渲染为卡片：
  风险等级（需关注/高风险·已阻断）、过敏风险、禁忌/慎用、相互作用、重复用药、剂量提示、特殊人群、处方边界、建议、免责声明；
- 标记段落从正文中剥离，避免卡片与正文重复；正文中的标记 token（`【…】`）也一并去除；
- 无标记时不渲染卡片；`[major]/[moderate]/[minor]` 等英文分级显示为（严重/中等/轻微）；
- 已用真实后端 chat_gate 输出回放验证：`【用药安全提示】` 前缀（禁忌/相互作用/建议）+ LangGraph 正文可同时正确解析并渲染卡片。

### 1.4 转人工（人工升级工单）

- 对话页顶部「转人工」按钮、急症/危机横幅内「转人工」均可打开弹窗；
- 提交 `POST /api/v1/clinical/escalations`（`level` 由当前安全状态推导：emergency/crisis/urgent，`source=chat`，`reason` 必填，`contact` 选填，`conversation_id/member_id/detail` 透传）；
- 成功后展示**真实工单号、状态**与「急症优先拨 120」提示；顶部按钮同步显示「工单 xxxx · open」；
- 服务不可用时明确提示「转人工服务暂不可用」并给出 120 / 12356。

### 1.5 结构化问诊 `/clinical/consultation`

- 表单：主诉（必填）、现病史、既往史、家族史、过敏史、当前用药、生命体征（体温/脉搏/呼吸/血压/身高/体重）、生活方式（吸烟/饮酒/睡眠/运动/饮食）、年龄/性别；
- 提交 `POST /api/v1/clinical/consultations`（转换为后端 `intake` 契约：过敏/用药为字符串、生命体征为数值、`lifestyle.sleep_quality`、`red_flags`）；
- 列表 `GET /api/v1/clinical/consultations?limit=20`、详情 `GET /{id}`，展示后端生成的 **SOAP**（S/O/A/P）；
- 随访计划：`follow_up.interval_days / due_at / items / safety_net` 展示，安全网红色提示；「保存备注」通过 `PATCH /api/v1/clinical/consultations/{id}` 把备注写入随访 items 并回显；
- 导出 Markdown：`GET /…/export?format=markdown`（后端原文）下载 `.md`；接口不可用时用页面数据本地生成 Markdown；
- 接口 404 时：列表显示「临床记录服务未就绪（仅显示本地草稿）」空态；提交则生成**本地 SOAP 草稿**（localStorage，最多 20 条）可导出，页面明确标注「本地草稿、非诊断」。

### 1.6 预防保健 `/clinical/preventive`

- 输入年龄/性别/风险因素（吸烟、饮酒、超重、高血压、糖尿病、家族史、久坐、妊娠）；
- `GET /api/v1/clinical/preventive/recommendations?age&sex&risk_factors` → 按 **疫苗 / 筛查 / 体检 / 生活方式** 分组卡片展示「适用/说明/下次时间/来源/优先级」；
- 接口不可用时使用内置**本地基线建议**（流感/肺炎/HPV/带状疱疹疫苗，血压/血糖/血脂/癌症筛查，运动/戒烟/限盐等），标注「服务未就绪，以下为本地基线建议」。

### 1.7 心理量表 `/clinical/mental`

- PHQ-9（9 题）/ GAD-7（7 题）标准条目与 0-3 选项，进度条；
- 提交 `POST /api/v1/clinical/mental/phq9 | gad7` → 分数、分级、解释、建议；后端写入问卷结果；
- **PHQ-9 第 9 题 > 0**（或后端 `crisis=true`）时显示红色「心理危机提示」+ 12356 / 120 一键拨号；
- 接口不可用时使用**本地标准计分**（明确标注「服务未就绪，本地计分」）。

### 1.8 入口与路由

- 路由（均要求用户登录，`ProtectedRoute` + `AuthContext` 识别 `/clinical` 路径）：
  - `/clinical/consultation`、`/clinical/preventive`、`/clinical/mental`；`/clinical` 重定向到结构化问诊；
- 对话页侧栏新增「临床工具」分组：结构化问诊 / SOAP、预防保健建议、心理自评 PHQ-9 / GAD-7、知情同意与安全（未同意时橙点提示）；
- 对话页顶部新增：知情同意入口（盾牌图标）、转人工按钮（工单号/状态）。

---

## 2. 文件结构

```
frontend/src/
├── api/modules/clinical.ts                      # 新增：接口封装 + 类型 + 归一化 + 标记解析 + 本地降级
├── views/Clinical/
│   ├── ClinicalLayout.tsx                       # 新增：三页面公共外壳（页内导航/返回对话/深浅色/安全声明）
│   ├── ClinicalConsultationPage.tsx             # 新增：结构化问诊 + SOAP + 随访 + 导出
│   ├── ClinicalPreventivePage.tsx               # 新增：预防保健建议
│   ├── ClinicalMentalPage.tsx                   # 新增：PHQ-9 / GAD-7 + 危机提示
│   └── components/ClinicalUI.tsx                # 新增：卡片/字段/徽标/提示/空态等共用组件
├── views/Public/
│   ├── PublicPortal.tsx                         # 改：同意状态、发送前 triage、安全横幅、转人工、clinical_safety SSE
│   └── components/
│       ├── PortalConsentModal.tsx               # 新增：版本化知情同意弹窗（prompt/view）
│       ├── PortalSafetyBanner.tsx               # 新增：急症/危机/尽快就医横幅
│       ├── PortalMedicationSafetyCard.tsx       # 新增：用药安全卡
│       ├── PortalEscalationModal.tsx            # 新增：转人工弹窗 + 工单展示
│       ├── PortalMessageItem.tsx                # 改：解析用药标记渲染卡片、剥离标记
│       ├── PortalComposer.tsx                   # 改：disabled/disabledHint
│       ├── PortalHeader.tsx                     # 改：知情同意 / 转人工入口
│       └── PortalSidebar.tsx                    # 改：临床工具入口
├── router/index.tsx                             # 改：/clinical/* 路由
└── contexts/AuthContext.tsx                     # 改：/clinical 路径还原 PUBLIC 登录态
```

其余复用：`api/request.ts`（统一 axios 封装 / token / 响应信封 snake 化）、`components/common/Icons.tsx`、`react-markdown`。

---

## 3. 接口、归一化与降级

| 方法 | 路径 | 请求要点 | 降级 |
| --- | --- | --- | --- |
| GET | `/api/v1/clinical/consent/status` | Bearer | 404/网络异常 → 本地同意状态（localStorage） |
| POST | `/api/v1/clinical/consent` | `{consent_type, version, detail}`（后端 `extra=forbid`，不传 `accepted`） | 失败 → 本地留痕并提示 |
| POST | `/api/v1/clinical/consent/revoke` | `{consent_type, reason?}` | 以本地撤回为准 |
| POST | `/api/v1/clinical/triage` | `{text, profile:{age,sex}}` | 本地红旗症状规则（offline=true 标注） |
| POST | `/api/v1/clinical/medication/check` | `{drugs[], profile, text}` | 前端不阻塞对话；卡片解析来自回答标记 |
| POST | `/api/v1/clinical/escalations` | `{level, source, reason, conversation_id?, member_id?, contact?, detail?}` | 明确失败提示 + 120/12356 |
| GET/POST | `/api/v1/clinical/consultations` | POST `{intake:{…}}` | 本地 SOAP 草稿（localStorage） |
| GET | `/api/v1/clinical/consultations/{id}` | — | 本地草稿回退 |
| PATCH | `/api/v1/clinical/consultations/{id}` | `{follow_up:{interval_days, items, safety_net, due_at}}` | 页面内保留备注 + Markdown 导出 |
| GET | `/api/v1/clinical/consultations/{id}/export?format=markdown` | `responseType=text` | 本地 Markdown 生成 |
| GET | `/api/v1/clinical/preventive/recommendations` | `age, sex, risk_factors` | 本地基线建议 |
| POST | `/api/v1/clinical/mental/phq9`、`/gad7` | `{answers[9/7], member_id?}` | 本地标准计分 |

归一化与容错（`clinical.ts`）：

- 统一信封解包 `{code,message,data}` 或裸数据；字段兼容 snake/camel、`result/triage/soap` 嵌套；
- 分诊等级兼容 `emergency/crisis/urgent/outpatient/self_care` 及 `critical/high/low/non-urgent` 等别名；
- `matched_rules` / `interactions` / `contraindications` 等对象数组 → 可读中文（`drug_a + drug_b：description`、`category：matched_text`）；
- 咨询 intake 输入契约转换：过敏/用药数组 → `、` 连接字符串；生命体征字符串 → `number`（空/非法省略）；`sleep_quality`；输出 SOAP 从 `soap.subjective…` 读取；
- 心理量表 `advice` 兼容字符串与数组；
- 流式解析兼容后端两种帧：标准 SSE `data: {...}` 与 **无 `data:` 前缀的裸 JSON**（chat_gate 的 `clinical_safety`/安全步骤/安全前缀内容事件，多个对象可能首尾相接），`api/request.ts` 的 `extractConcatenatedJson` 增量抽取，避免安全事件被丢弃；
- 所有请求设置 8-15s 超时（不阻塞对话），失败一律返回 `{ok, unavailable, error}`，页面展示「服务未就绪」，**不白屏、不抛异常**；新增/修改代码无 `console.error`（PublicPortal 既有日志统一为 `console.warn`）。

---

## 4. 截图（`docs/clinical-ui-*.png`）

使用 Edge 157 headless + CDP（登录 demo 用户 `records_demo@example.com`，注入 token；真实后端 + 必要 mock，见下）：

| 文件 | 说明 |
| --- | --- |
| `clinical-ui-consent.png` | 版本化知情同意弹窗（非诊断/非处方、120、12356、隐私、撤回）；输入区禁用 |
| `clinical-ui-emergency-banner.png` | **真实后端 triage**：胸痛+呼吸困难 → emergency；红色横幅 + 120 + 转人工，发送被阻断，输入禁用提示 |
| `clinical-ui-escalation.png` | **真实后端** `POST /clinical/escalations` → 工单号（UUID）+ 状态 open + 级别「急症」 |
| `clinical-ui-medication-card.png` | 回答含【用药安全提示】→ 用药安全卡（过敏/禁忌/相互作用/剂量/处方边界/建议）；聊天流回放**真实后端** chat_gate+LLM 输出（无额外 LLM 调用） |
| `clinical-ui-consultation.png` | **真实后端** SOAP 记录详情（S/O/A/P）+ 随访计划/安全网/备注同步 |
| `clinical-ui-preventive.png` | **真实后端** 40 岁女性建议（25 条、17 条优先）：疫苗/筛查分组、适用/下次/来源 |
| `clinical-ui-mental.png` | **真实后端** PHQ-9 计分 9/27 轻度 + 第 9 题危机提示（12356/120） |
| `clinical-ui-degrade-consultation.png` | 模拟临床记录接口 404：页面「临床记录服务未就绪」空态（不白屏） |

截图生成方式（开发机临时脚本，不入库）：Node 26 + Edge `--headless=new --remote-debugging-port=9333`，
`Page.addScriptToEvaluateOnNewDocument` 注入 localStorage 登录态；`Fetch.requestPaused/fulfillRequest` 仅用于
回放已捕获的真实 `/api/v1/chat/generate` SSE（含 chat_gate 前缀与 LLM 正文）和 mock 知情同意状态（捕获弹窗），
其余接口（triage / escalations / consultations / preventive / mental）全部由真实后端返回。

---

## 5. 验证结果

| 项 | 结果 |
| --- | --- |
| 前端构建 | `docker compose -f docker-compose.full.yml build frontend` → **成功**（vite build，2143 modules） |
| 容器 | `up -d frontend` → `zhongyi-frontend` healthy，端口 7641 |
| 路由 | `/clinical/consultation`、`/clinical/preventive`、`/clinical/mental`、`/public` → HTTP **200**（nginx SPA fallback） |
| 知情同意（真实） | demo 用户 `accepted=false → POST consent → accepted=true, up_to_date=true, version=2026-11-v1`；撤回接口可用 |
| 分诊（真实） | 胸痛+呼吸困难 → `level=emergency, blocked=true, matched_rules=2, actions=3`；前端阻断发送并显示横幅 |
| 转人工（真实） | `reason` 必需；创建返回工单 id/status=open/level=emergency；顶部按钮显示工单号 |
| 结构化问诊（真实） | `POST consultations` 返回 `soap{S,O,A,P}` + `follow_up{interval_days:7,due_at,items,safety_net}`；**页面真实提交**（表单→后端）成功生成记录；列表/详情/导出 Markdown 正常；`PATCH follow_up{interval_days,items,safety_net,due_at}` 回写随访备注成功 |
| 预防保健（真实） | 40 岁女性返回 25 条建议（疫苗/筛查/体检/生活方式），含来源与 next_due |
| 心理量表（真实） | PHQ-9 `answers` → `score`/`severity`/`interpretation`/`crisis`；第 9 题>0 触发危机提示 |
| 聊天安全标记（真实） | 真实 `POST /api/v1/chat/generate`（SSE）返回 `clinical_safety` 事件 + `【用药安全提示】` 前缀（禁忌/相互作用/建议）；前端流解析兼容后端「无 `data:` 前缀裸 JSON」事件，卡片成功渲染（截图即真实流回放） |
| 本地安全兜底 | 构造后端分诊未识别（返回 outpatient）但本地红旗命中的表述「前胸剧烈压榨性疼痛，伴呼吸困难、大汗」→ 前端升级为 emergency、阻断发送并标注「已结合本地红旗症状识别」 |
| 降级 | 临床记录接口 404 mock → 空态 + 本地草稿说明；triage 不可用 → 本地红旗识别；同意/量表同样本地降级 |
| 交互 | 发送前分诊阻断、urgent 不阻断、标记→卡片/横幅、转人工工单展示、侧栏/顶部入口、浅色/深色主题、响应式栅格（移动端单列） |
| 代码质量 | 仅改前端+docs；无新增依赖；新增/修改文件无 `console.error` |

> 验证期间在 demo 账号（`records_demo@example.com`）下真实写入了知情同意记录、若干条结构化问诊记录、
> 若干张转人工工单与 PHQ-9 问卷结果（用于接口/页面/截图验证，可删除）。

---

## 6. 安全边界与已知限制

1. **非诊断、非处方**：所有页面与横幅均明确「健康咨询/教育，不构成诊断或处方」，急症统一引导 120，心理危机引导 12356/120；
2. 用药安全卡的**数据源是后端回答标记**（chat_gate 前缀）；若后端未接入 chat_gate 或回答不含标记，则不显示卡片（不自行推断药物风险）；
3. 前端 triage 是「发送前」二次防线；真正阻断/审计/工单仍以后端 chat_gate 为准（后端阻断流已兼容 `clinical_safety` 事件与 escalation_id）；
4. 知情同意弹窗截图使用 CDP mock `accepted=false`（服务端实际已同意）以便复现，其他截图均走真实接口；
5. 用药安全卡截图回放的是**真实后端**生成的 SSE（chat_gate 前缀 + LLM 正文），非前端编造；其他聊天交互（如真实 LLM 首字延迟）按后端实际表现；
6. 未做真机移动端/多浏览器截图；布局使用 Tailwind 响应式类（`sm/md/lg` 断点，移动端单列 + 侧栏可收起）；
7. 临床数据接口需要用户登录态；`/clinical/*` 路由已接入 `ProtectedRoute`，未登录跳转 `/login/public`；
8. **后端 SSE 帧不一致（建议后端修复）**：chat_gate 的 `clinical_safety` / 安全步骤 / 安全前缀 `content` 事件直接 yield JSON 字符串，缺少 `data: ` 前缀；LangGraph 事件则有前缀。前端已在 `request.ts` 兼容两种帧，但标准 SSE 客户端会丢弃这些安全事件；
9. **后端 triage 用词覆盖（已反馈）**：同一急症的不同表述识别差异较大，如「胸痛伴呼吸困难」→ emergency，而「前胸剧烈压榨性疼痛，伴呼吸困难、大汗」→ outpatient；前端已加本地红旗补充识别兜底，仍建议后端补充同义红旗规则。

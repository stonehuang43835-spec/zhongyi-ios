# 升级工单工作台 UI（队列 / 认领 / SLA / 备注 / 流转）

> 任务：task-84（P2-3 工单工作台前端）
> 范围：仅 `frontend/` 与本文档；不改后端/compose；不新增依赖；Windows + UTF-8。
> 后端接口（并行开发中）：`GET /api/v1/clinical/escalations?status&level&assignee&overdue`、
> `POST /{id}/assign`、`POST /{id}/notes`、`GET /escalations/stats`、`PATCH /{id}`。
> 视觉：沿用 2026-11 黑白灰 + `#F37021` 设计语言与 `ClinicalUI` 组件。

---

## 1. 功能

### 1.1 页面与入口

- 路由：`/professional/escalations`（康养师端，`PROFESSIONAL`）、`/admin/escalations`（管理端，`ADMIN`），
  均复用同一工作台组件（`EscalationWorkbenchPage`，通过 `portalPath/roleLabel` 区分返回入口与文案）；
- 入口：专业端左侧导航新增「升级工单」（`ProfessionalPortal`）、管理端侧栏新增「升级工单」（`AdminPortal`）；
- 未登录/角色不符由 `ProtectedRoute` 跳转对应登录页。

### 1.2 统计卡片

`GET /api/v1/clinical/escalations/stats` → 卡片：**待处理 open / 处理中 in_progress / 已关闭 closed / 已逾期 overdue / 平均响应（分钟）**；
`/stats` 不可用时回退用列表数据本地统计（平均响应无法推算时显示「—」）。

### 1.3 筛选与队列

- 筛选：状态（全部/待处理/处理中/已关闭）、级别（全部/急症/心理危机/紧急）、**仅看逾期**、处理人（姓名/工号）；查询/重置；
- 列表（桌面表格 + 移动端卡片）：级别徽标（急症红/危机玫红/紧急橙）、状态徽标、工单号 + 主诉、**联系人脱敏**、
  处理人（未认领高亮）、**SLA 倒计时**（逾期红色 + 行浅红底）、创建时间、处置按钮；
- SLA：优先使用后端 `sla_due_at / due_at / sla_minutes`；缺省按级别默认值（**急症/危机 15 分钟、紧急 2 小时、一般 24 小时，与后端 `escalation.py` 一致**）
  从 `created_at` 推算；前端每 30 秒刷新倒计时；
- 状态流转按钮与后端状态机对齐：待处理仅「开始处理」、处理中仅「关闭工单」、已关闭为终态（不可重开）；
- 「未认领 N」徽标：未指派工单数量。

### 1.4 详情抽屉

- 认领 / 指派：`POST /{id}/assign`（先试 `{assignee}`，400/422 时依次回退 `{assignee_id}`、`{user_id}`）；
- 状态流转：`PATCH /{id}` `{status}` —— 与后端状态机一致：待处理→处理中→已关闭（不可跨级/回退，已关闭为终态）；
- 备注时间线：`POST /{id}/notes` `{text}`（后端字段；兼容回退 `{content}`、`{note}`）；展示作者/时间/内容（系统事件 + 人工备注）；
- 详情信息：用户主诉、联系方式脱敏、处理人、创建/更新时间、关联会话 ID、SLA 状态、急症优先处置提示（120/12356）。

### 1.5 用户端转人工弹窗（增强）

- 用户对话页「转人工」弹窗在原有工单号基础上新增：**状态（中文）/ 级别 / 处理人 / SLA 剩余或逾期 / 联系方式脱敏 / 最近更新**；
- 打开弹窗后每 **15 秒**轮询 `GET /api/v1/clinical/escalations/{id}`（弹窗关闭自动停止），并提供「刷新状态」；
- 用户只能看到自己的工单（后端按登录账号限定）；服务不可用时保持本机工单号与热线提示。

---

## 2. 文件结构

```
frontend/src/
├── api/modules/clinical.ts                          # 扩展：工单工作台 API/类型/归一化/SLA/脱敏/状态标签
├── views/Professional/
│   ├── EscalationWorkbenchPage.tsx                  # 新增：工作台页面（统计/筛选/列表/详情抽屉/降级）
│   └── ProfessionalPortal.tsx                       # 改：侧栏「升级工单」入口
├── views/admin/AdminPortal.tsx                      # 改：侧栏「升级工单」入口（管理端复用同一页面）
├── views/Public/
│   ├── PublicPortal.tsx                             # 改：工单状态轮询（15s）+ 手动刷新透传
│   └── components/PortalEscalationModal.tsx         # 改：状态/级别/处理人/SLA/脱敏/刷新
├── router/index.tsx                                 # 改：/professional/escalations、/admin/escalations
└── contexts/AuthContext.tsx                         # （已有）按路径还原 PROFESSIONAL/ADMIN 登录态
```

---

## 3. 接口、归一化与降级

| 方法 | 路径 | 前端处理 |
| --- | --- | --- |
| GET | `/api/v1/clinical/escalations?status&level&assignee&overdue` | `listEscalationQueue`：兼容 `Data.items/Data.escalations/Data/tickets/纯数组`，`total`、`Data.stats` 可选 |
| GET | `/api/v1/clinical/escalations/stats` | `getEscalationStats`：兼容扁平分数字段**与后端实际返回的 `by_status.{open,in_progress,closed}`**、`overdue`、`avg_response_minutes/seconds/hours`、`unassigned` |
| GET | `/api/v1/clinical/escalations/{id}` | `getEscalationTicket`：用户端轮询 + 工作台详情（返回 `assignee/sla_due_at/notes/timeline` 时优先采用） |
| POST | `/api/v1/clinical/escalations/{id}/assign` | `assignEscalation`：后端字段为 `{assignee}`；兼容回退 `{assignee_id}`、`{user_id}`（仅 400/422 时重试） |
| POST | `/api/v1/clinical/escalations/{id}/notes` | `addEscalationNote`：**后端字段为 `{text}`**（extra=forbid）；兼容回退 `{content}`、`{note}` |
| PATCH | `/api/v1/clinical/escalations/{id}` | `patchEscalation`：`{status, assignee?, note?}`；状态机与后端一致：open→in_progress→closed（不可跨级/回退，closed 为终态） |

工单字段归一化：

- `level`/`severity`/`priority` → `emergency|crisis|urgent|routine`，`level_label` 优先用于展示；
- `status`/`state` → `open|in_progress|closed`（兼容 `pending/resolved`）；
- 联系人：后端已脱敏（含 `*`）直接使用；否则前端 `maskContact`（手机 3+4、邮箱首字符+域名）双重保护；
- 时间：`sla_due_at | due_at | sla_deadline | deadline`，缺省按级别 SLA + `created_at` 计算；
- 备注：`notes/timeline/comments/events` 数组，字段兼容 `content/note/text/message/body`、`author/assignee/operator`；
- 备注/指派字段名未定，前端做多组候选 body 重试（仅 400/422 时），全部失败才提示失败。

降级（不白屏）：

- 列表/统计 404、401/403、网络异常 → 顶部黄色「工单服务未就绪」提示 + 空队列空态 + 「重试」；
- 401/403 文案明确「当前账号无工单工作台权限，请使用医护/管理账号登录」；
- 详情接口失败时使用列表项数据展示，操作按钮失败均有 toast 提示；
- 用户转人工弹窗创建工单走既有接口，失败时保持明确错误与 120/12356 指引。

---

## 4. 截图（`docs/clinical-workbench-*.png`）

工作台接口在截图时尚未部署，使用 **CDP Fetch mock**（贴近真实契约的工单/统计/备注数据，含逾期工单）；
登录使用真实专业端账号（`escalation.worker@example.com`，注册于验证期间）与真实用户账号。

| 文件 | 说明 |
| --- | --- |
| `clinical-workbench-list.png` | 工单队列：统计卡片（待处理2/处理中2/已关闭1/已逾期2/平均响应19分）、级别徽标、SLA 倒计时与逾期红、联系人脱敏、处理人、未认领徽标 |
| `clinical-workbench-detail.png` | 详情抽屉：急症工单、SLA 逾期、认领/指派、状态流转、备注时间线、脱敏联系人与关联会话 |
| `clinical-workbench-overdue.png` | 筛选「仅看逾期」：2 条逾期工单（红 SLA、浅红行底） |
| `clinical-workbench-degrade.png` | 模拟接口 404：服务未就绪提示 + 空队列 + 重试（不白屏） |
| `clinical-workbench-patient-status.png` | 用户转人工弹窗：状态「处理中」、级别「急症」、处理人、SLA 剩余 4 分钟、脱敏联系方式、15s 自动刷新提示与手动刷新 |

截图脚本（开发机临时工具，不入库）：Node 26 + Edge `--headless=new --remote-debugging-port=9334`，
同时登录专业端与用户端并分别注入 `professional_*` / `user_*` localStorage；`Fetch.requestPaused/fulfillRequest`
仅用于尚未部署的工作台接口与用户弹窗状态 mock，其余请求（登录、鉴权校验等）走真实后端。

---

## 5. 验证结果

| 项 | 结果 |
| --- | --- |
| 前端构建 | `docker compose -f docker-compose.full.yml build frontend` → **成功**（vite build） |
| 容器 | `up -d frontend` → `zhongyi-frontend` healthy，端口 7641 |
| 路由 | `/professional/escalations`、`/admin/escalations`、`/professional`、`/public` → HTTP **200**（SPA fallback） |
| 专业端账号 | 真实注册/登录 `escalation.worker@example.com`（role=doctor），`/professional/me` 200，token 生效 |
| 后端接口（真实） | 验证期间后端工作台接口已上线：`GET /escalations/stats` 200（`by_status/by_level/overdue/avg_response_minutes/sla_minutes`）、`GET /escalations?...` 200（支持 status/level/assignee/overdue 过滤）、`PATCH`、`POST /{id}/assign`、`POST /{id}/notes` 已注册；用户 `GET /{id}` 返回 `sla_due_at/first_response_at/notes/overdue/level_label` |
| 范围说明 | 当前后端列表/统计仍按登录账号（`user_id`）限定为「我的工单」，专业端 token 查询为 0 条；**专业端/管理端全量队列需后端按角色放开范围**（前端已按契约接入，后端放开后即可用） |
| 入队 | 专业端侧栏「升级工单」、管理端侧栏「升级工单」入口可跳转对应路由 |
| 降级 | mock 404 → 顶栏提示 + 空态 + 重试，无白屏；401/403 有专门文案；操作失败 toast 提示 |
| 用户弹窗 | mock 状态「处理中/处理人/SLA 剩余」正确展示，轮询与手动刷新可用（弹窗关闭停止轮询）；真实用户工单创建 + `GET /{id}` 接口可用 |
| 代码质量 | 仅改前端+docs；无新增依赖；新增代码无 `console.error`；UTF-8 无 BOM |

> 验证期间注册了 1 个专业端演示账号（`escalation.worker@example.com` / Demo123456，role=doctor）用于截图；可删除。

---

## 6. 已知限制

1. **专业端全量队列范围待后端放开**：后端工作台接口已上线（stats/list/assign/notes/PATCH），但 list/stats 仍按当前登录账号过滤，
   专业/管理账号目前查询为 0 条；需后端按角色（doctor/admin）放开范围（前端无需改动，接口返回数据即展示）；
2. **接口契约已对齐后端实现**：assign 使用 `{assignee}`、notes 使用 `{text}`、PATCH 状态机 open→in_progress→closed（closed 终态）、
   SLA emergency/crisis 15 分钟、urgent 2 小时；前端对常见变体保留回退重试；
3. SLA 在后端未返回 `sla_due_at/sla_minutes` 时由前端按上述默认 SLA 推算，后端提供后自动以服务端为准；
4. 截图中的工单为 mock 数据（专业端队列范围未放开前不可直接看到用户工单），用户弹窗状态也为 mock；真实用户端创建工单接口已可用；
5. 轮询为 15 秒轻量轮询（弹窗打开时才启动），未使用 WebSocket；后端如需实时推送可后续替换为 SSE。

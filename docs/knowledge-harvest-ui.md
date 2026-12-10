# 管理端知识采集 / 待审工作台 UI（P3）

> 任务：task-91（P3-3 管理端知识采集/待审工作台前端）
> 范围：仅 `frontend/` 与本文档；不改后端/compose；不新增依赖；Windows + UTF-8。
> 后端接口（并行开发中）：`POST /api/v1/admin/knowledge-harvest/run`、`GET /runs`、`GET /staging?status&source&limit&offset`、
> `POST /staging/{id}/approve|reject`、`GET /stats`；验证时仍为 **404（未部署）**，页面按降级策略处理。
> 视觉：复用管理端深色布局（`slate-950/900` + 蓝色强调 + 品牌 Logo），与 `AdminPortal` 保持一致。

---

## 1. 功能

### 1.1 页面与入口

- 路由：`/admin/knowledge-harvest`（`ADMIN` 角色，`ProtectedRoute` 保护，未登录跳 `/login/admin`）；
- 入口：管理端侧栏新增「知识采集」（`AdminPortal` 导航项），页头提供「返回管理端」。

### 1.2 统计卡片

今日新增 / 待审核 / 已自动入库 / 已拒绝 / 来源数（`GET /stats`）；并展示上次采集时间与状态。
`/stats` 不可用时卡片显示 0，并在顶部提示服务未就绪（不白屏）。

### 1.3 来源状态表

来源、许可与许可风险（低/中/高）、内容风险、上次抓取、新增/待审/自动入库数、策略（**A 级自动 / 需人工审核**）。
优先使用 `/stats` 的 `by_source` 明细；后端未返回明细时用已加载的 staging/run 数据兜底生成。

### 1.4 运行记录

最近采集批次：批次号、触发方式（scheduler/manual/api）、状态（running/success/partial/failed）、来源、统计（新增/待审/自动/拒绝等）、开始/完成时间、错误列表（可展开）。

### 1.5 知识条目审核

- 状态筛选：待审核 / 自动入库 / 已批准 / 已拒绝 / 全部；来源筛选输入框；刷新；
- 条目：标题、来源、内容类型、语言、内容风险徽标、许可与许可风险徽标、状态徽标（待审/自动入库/已批准/已拒绝）、摘要、原文链接、抓取时间、批次号；已处理条目显示审核人与备注；
- 操作：**批准**（可选备注，提交后进入入库流程）、**拒绝**（必填原因，保留审计）；仅 `pending` 条目显示操作按钮；
- 审核弹窗展示风险/许可提示，明确「批准不改变 A 级自动/B、C 级人工审核策略」。

### 1.6 手动触发采集

- 表单：来源（逗号分隔，留空=全部）、max_items（默认 20）、**dry-run（默认勾选，不写入/不自动应用）**；
- 提交 `POST /run` 后展示批次号/状态/dry-run/统计与错误摘要，并自动刷新统计、运行记录与待审列表；正式采集与试运行按钮文案区分；
- 长任务超时 180s，失败/超时给出明确提示。

### 1.7 安全与合规标注

- 页面显著说明：**A 级（公共领域/开放 API、低风险）自动入库；B/C 级（中/高风险、许可受限、临床敏感内容）必须人工审核，未审核不自动应用**；
- 许可风险高或来源不明时提示拒绝或仅保留摘要/引用链接，不复制全文；
- 底部提示：审核动作与许可信息写入审计记录，知识内容仅作科普与决策参考，不替代医师判断。

---

## 2. 文件结构

```
frontend/src/
├── api/modules/knowledgeHarvest.ts          # 新增：接口封装/类型/归一化/审核与采集 API
├── views/admin/KnowledgeHarvestPage.tsx     # 新增：工作台页面（统计/来源/运行/审核/触发/降级）
├── views/admin/AdminPortal.tsx              # 改：侧栏「知识采集」入口
└── router/index.tsx                         # 改：/admin/knowledge-harvest 路由
```

---

## 3. 接口、归一化与降级

| 方法 | 路径 | 前端处理（已按后端真实实现对齐） |
| --- | --- | --- |
| GET | `/api/v1/admin/knowledge-harvest/stats` | 真实返回 `{sources:{source:count}, staging:{status:count}, runs:{status:count}, cursors:[{source,cursor,meta,updated_at}]}`；前端据此计算待审/自动/拒绝/来源数、来源状态表与「上次抓取」，并兼容扁平分数字段 |
| GET | `/api/v1/admin/knowledge-harvest/runs` | 真实 `Data={items,count}`（行字段 `batch_id/triggered_by/sources/status/stats/source_results/errors/started_at/finished_at`）；兼容 `runs` 数组 |
| GET | `/api/v1/admin/knowledge-harvest/staging?status&source&limit&offset` | 真实 `Data={items,count}`；字段 `title/source/summary/url/content_type/language/license/license_risk/risk_level/status/reviewer/review_notes/created_at` 等 |
| POST | `/api/v1/admin/knowledge-harvest/staging/{id}/approve` | 真实 body `{reviewer, notes}`；返回 `{id,status,applied_target,applied_id,error}`（不回传完整条目，前端仅合并状态/审核人/备注） |
| POST | `/api/v1/admin/knowledge-harvest/staging/{id}/reject` | 真实 body `{reviewer, notes}`；返回 `{id,status:'rejected'}` |
| POST | `/api/v1/admin/knowledge-harvest/run` | 真实 body `{sources?, dry_run, max_items(1-100)}`；返回报告 `{batch_id,dry_run,triggered_by,started_at,finished_at,status,sources:{source:stats},stats:{fetched,parsed,new,duplicates,pending,auto_applied,applied,failed},errors:[{scope,error}]}`；超时 180s |

降级：

- 任何请求 401/403/404/5xx/超时/网络异常 → 返回 `{ok:false, unavailable:true}`，页面顶部黄色「知识采集服务未就绪」+ 各区块空态 + 重试；401/403 文案明确「无权限，请使用管理员账号」（后端 `require_admin` 校验 account_type=admin）；
- 审核/采集动作失败均通过顶部 notice 明确提示；不会白屏、不抛异常；
- 未审核条目不会因页面刷新或操作被自动应用（前端不提供绕过；以服务端审核状态为准）。

时间显示：后端（容器 UTC）返回无时区 ISO 时间字符串，前端按 UTC 解析后转本地时区展示；若后端改为返回带时区时间则自动按其时区解析。

---

## 4. 截图（`docs/knowledge-harvest-ui-*.png`）

后端采集接口在验证末期已上线（真实数据可用）。截图策略：
- **真实后端数据**：总览、运行记录、待审列表（真实 3 个来源、15 条暂存、多个采集批次）；
- **mock**：批准后状态（用真实待审条目 + mock approve 响应，避免写入/应用真实知识库）、手动触发 dry-run（避免真实外网抓取与写库）、降级 404（接口现已上线，模拟未部署场景）。
管理员登录（`admin@qq.com`）与其余请求走真实后端。

| 文件 | 说明 |
| --- | --- |
| `knowledge-harvest-ui-overview.png` | 工作台总览（真实数据）：统计卡片、来源状态表（openfda_drug_labels / natcm_policies / who_fact_sheets，含许可、双风险、自动/人工策略）、运行记录、手动触发面板、审核策略说明 |
| `knowledge-harvest-ui-runs.png` | 运行记录（真实批次）：success / running 等状态、各源统计（抓取/解析/新增/去重/待审/自动入库）与错误摘要 |
| `knowledge-harvest-ui-pending.png` | 待审列表（真实待审条目（验证时 5 条））：内容/许可风险徽标、待审状态、摘要、原文链接、批次、批准/拒绝按钮 |
| `knowledge-harvest-ui-approved.png` | 批准后状态（真实条目 + mock 审核响应）：条目变为「已批准」，显示审核人与备注；待审计数联动 |
| `knowledge-harvest-ui-run.png` | 手动触发 dry-run：来源 + max_items + dry-run 勾选，返回批次/统计结果面板与顶部提示（mock 响应） |
| `knowledge-harvest-ui-degrade.png` | 接口 404 降级（mock）：顶部服务未就绪提示 + 卡片 0 + 各区块空态（不白屏） |

截图脚本（开发机临时工具，不入库）：Node 26 + Edge `--headless=new --remote-debugging-port=9335`，
注入 `admin_*` localStorage 登录态；启动时先用管理员 token 拉取真实 stats/runs/staging 作为基础数据，
仅对批准/触发/降级场景做 CDP Fetch mock，其余请求放行真实后端。

---

## 5. 验证结果

| 项 | 结果 |
| --- | --- |
| 前端构建 | `docker compose -f docker-compose.full.yml build frontend` → **成功**（vite build） |
| 容器 | `up -d frontend` → `zhongyi-frontend` healthy，端口 7641 |
| 路由 | `/admin/knowledge-harvest`、`/admin` → HTTP **200**（SPA fallback） |
| 管理员账号 | 真实登录 `admin@qq.com` 成功（`/api/v1/admin/login` 200，`/api/v1/admin/me` role=admin） |
| 后端接口（真实） | 验证末期接口已上线：`GET /stats` 200（真实 sources/staging/runs/cursors）、`GET /runs` 200（真实批次）、`GET /staging?status=pending` 200（真实待审条目（验证时 5 条））、`POST /staging/{id}/approve|reject`、`POST /run` 已注册；鉴权 `require_admin`（401/403） |
| 页面数据（真实） | 总览/运行记录/待审列表均渲染真实后端数据（3 来源、15 条暂存、多采集批次，含 running/success） |
| 审核交互 | approve/reject 按真实 `ReviewRequest{reviewer,notes}` 调用；mock 响应下状态、审核人、备注与待审计数联动正确；拒绝要求填写原因 |
| 手动触发 | 按真实 run 契约构造请求（sources/dry_run/max_items≤100）；mock 响应展示批次/统计/错误并自动刷新各区块 |
| 降级/权限 | 真实 404/401/403/网络异常 → 顶部「服务未就绪/无权限」提示 + 各区块空态 + 重试，不白屏（本次用 mock 404 复现截图） |
| 代码质量 | 仅改前端+docs；无新增依赖；新增代码无 `console.error`；UTF-8 无 BOM |

---

## 6. 已知限制

1. **后端 `/stats` 未直接提供「今日新增」与「上次采集时间/状态」**：前端用已加载 staging（limit 100）中当天创建条目近似「今日新增」，
   用最近一次 run 作为「上次采集」；后端补充字段后会自动优先使用；
2. **后端时间无时区**：服务端（容器 UTC）返回 naive ISO 时间，前端按 UTC 解析并转本地时区展示；建议后端返回带时区时间（如 `+00:00`），
   否则其他客户端可能按本地时间误解析；
3. 采集为长任务，前端请求超时 180s；若后端改为异步任务（先返回 run id 再轮询），前端可后续接入运行记录轮询；
4. 截图中的「批准后状态」使用真实待审条目 + mock 审核响应（避免真实 apply 写入知识库），「手动触发」为 mock 响应（避免真实外网抓取/写库），
   「降级」为 mock 404（接口现已上线）；其余截图（总览/运行记录/待审列表）均为真实后端数据；
5. 来源状态表中的许可/风险信息来自后端 staging 条目样本（`/staging?limit=100`）补全；后端 `/stats` 目前不包含每来源许可/风险字段；
6. 审核结果 states：后端 approve 可能返回 `applied`（已入库）或 `approved`（review_only，仅审核通过），前端分别展示「已应用/已批准」。

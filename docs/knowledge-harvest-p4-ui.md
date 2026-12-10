# 管理端知识采集工作台 P4 增强（新源 / 冲突 / SLA 逾期 / 回滚）

> 任务：task-95（P4-3 管理端工作台增强）
> 范围：仅 `frontend/` 与本文档；不改后端/compose；不新增依赖；Windows + UTF-8。
> 页面：`/admin/knowledge-harvest`（在 P3 工作台基础上增强）。
> 后端 P4 接口在验证末期已上线（controller 于 11:54 更新）：`GET /staging` 支持 `overdue`、`conflict_status`；
> `GET /stats` 新增 `today_new`、`today_auto_applied`、`last_run_at/status/batch/triggered_by`、`overdue_pending`、`conflicts`、`pending_by_source`；
> `POST /staging/{id}/rollback` 已注册；`staging` 返回 P4 字段 `review_due_at`、`conflict_status`、`conflict_detail`、`duplicate_of`、`applied_version`、`rollback_payload`。

---

## 1. 功能

### 1.1 来源表：新增三源

来源表按来源目录合并展示，始终包含 PubMed / ClinicalTrials.gov / MedlinePlus 三个新增源（后端未来完成采集后自动显示真实数据；当前未采集时标记「待接入」）：

| source id | 名称 | 许可 / 许可风险 | 内容风险 | 策略 |
| --- | --- | --- | --- | --- |
| `pubmed_recent` | PubMed 近期文献（NLM E-utilities） | PubMed/NLM metadata+abstract，**中** | 中 | **B 级 · 人工审核** |
| `clinicaltrials_gov` | ClinicalTrials.gov | public-domain（美国政府作品），低 | 中 | **B 级 · 人工审核** |
| `medlineplus_whatsnew` | MedlinePlus What's New | public-domain（NLM），低 | 中 | **B 级 · 人工审核** |
| `openfda_drug_labels` | openFDA 药品说明书 | public-domain，低 | 低 | A 级 · 自动入库 |
| `who_fact_sheets` | WHO Fact sheets | CC BY-NC-SA 3.0 IGO，中 | 中 | B 级 · 人工审核 |
| `natcm_policies` | 国家中医药管理局政策文件 | gov-site（版权归原站），高 | 高 | C 级 · 高限人工审核 |

来源行展示：名称 + source id + 说明、许可与许可风险、内容风险、上次抓取（stats cursors）、新增/待审/自动入库数、A/B/C 策略徽标；未采集的新源显示「待接入」。

### 1.2 统计卡片

在 P3 五卡片基础上新增：**「待审逾期」**（`overdue_pending`，含 review_due_at 已过期的 pending）、**「冲突待核」**（`conflicts`，suspected/confirmed）。
共 7 张卡片；后端未返回对应字段时用已加载 staging 计算兜底。

### 1.3 待审筛选

状态筛选扩展为：待审核 / 自动入库 / 已批准 / 已应用 / **重复** / 已拒绝 / 全部；
新增 **仅逾期**、**仅冲突** 两个筛选：
- 请求携带 `overdue=true`（冲突筛选统一本地做，suspected+confirmed 均算「冲突待核」）；
- 后端未支持参数（400/422）时自动回退基础查询，并由前端本地过滤，保证不白屏、筛选结果正确。

### 1.4 待审列表徽标

每个条目新增：冲突徽标（疑似冲突/冲突待核）、重复指向（`duplicate_of` 前 8 位）、审核 SLA 倒计时或「审核逾期 X」、已应用版本（`applied_version` 截断展示，title 显示完整值）；已处理条目显示审核人/备注。

### 1.5 详情抽屉

点击条目打开右侧详情抽屉，展示：
- 标题/摘要/原文链接、来源/类型/语言、许可与双风险、抓取时间/批次；
- **审核 SLA**（review_due_at 截止时间 + 剩余/逾期）、**已应用版本/目标/ID**、**重复指向**；
- **冲突详情**（conflict_status + conflict_detail 各字段列表；含冲突条目、主题、差异、建议），无明细时给出核对提示；
- 审核人/备注；批准/拒绝操作（复用确认弹窗）；
- **回滚按钮**（已应用/已批准且存在 applied_id/applied_version 时展示）。

### 1.6 回滚（确认 + 结果）

- 点击「回滚」→ 确认弹窗：展示条目、当前已应用版本、目标；可选回滚原因（写入审计）；风险提示；
- 确认后调用 `POST /staging/{id}/rollback`，展示成功/失败结果（状态、回滚目标、错误），并同步列表/抽屉中状态与版本，刷新运行记录；
- 接口未上线/404/网络错误：显示错误提示（不白屏、不影响其它功能），按钮不误报成功。

### 1.7 运行记录告警摘要

运行记录在错误摘要之外增加 **告警摘要**：`alerts`（如 webhook 发送失败，不影响采集）与 `errors` 分别以可展开列表展示，展示条数与详情；无告警/错误时不显示。

---

## 2. 文件与 API

仅改动：
```
frontend/src/api/modules/knowledgeHarvest.ts          # P4 字段/参数/回滚/告警归一化
frontend/src/views/admin/KnowledgeHarvestPage.tsx     # P4 页面增强（来源/卡片/筛选/抽屉/回滚/告警）
```

API 契约（前端已按真实实现对齐）：

| 方法 | 路径 | 前端处理 |
| --- | --- | --- |
| GET | `/staging?status&source&limit&offset&overdue&conflict_status` | 返回 `{items,count}`；`overdue`/`conflict_status` 参数按需传递；条目新增 P4 字段归一化（reviewDueAt/overdue/conflictStatus/conflictDetail/duplicateOf/appliedVersion/appliedAt） |
| GET | `/stats` | 兼容 `today_new/today_auto_applied/last_run_*/overdue_pending/conflicts/pending_by_source` 与 `sources/staging/runs/cursors`；`conflicts` 兼容数字或 `{total,suspected,confirmed}` |
| POST | `/staging/{id}/rollback` | body 可选 `{reason,target_version,reviewer}`（后端无 body 参数，额外字段忽略）；返回 `{id,status,target,vector_rolled_back,error}`，前端映射 status/rolledBackTo/appliedVersion；404/网络错误降级提示 |
| GET | `/runs` | 额外归一化 `alerts/warnings`（`{source,level,message}`），与 `errors` 分别展示 |

状态映射：`pending/auto_approved/approved/applied/duplicate/rejected/rolled_back/rollback_failed/failed` → 中文标签；`duplicate`（重复未入库）与 `rolled_back`（已回滚）为 P4 新增状态。

---

## 3. 降级与安全

- 任何接口 401/403/404/5xx/超时/网络异常 → 顶部提示 + 各区块空态 + 重试，不白屏；
- 回滚失败单独提示，不改变本地条目状态（仅在成功后更新）；
- 未审核条目不自动应用；回滚操作提示会写入审计；
- 新源未接入时仅展示「待接入」行，不伪造采集数据。

---

## 4. 截图（`docs/knowledge-harvest-p4-ui-*.png`）

| 文件 | 数据来源 | 说明 |
| --- | --- | --- |
| `knowledge-harvest-p4-ui-sources.png` | **真实后端数据** | 7 张统计卡片（含待审逾期/冲突待核）+ 来源表 6 行：3 个已采集源 + 3 个新增源（PubMed/ClinicalTrials/MedlinePlus，名称/许可/风险/上次抓取/A·B·C 策略，未采集显示「待接入」） |
| `knowledge-harvest-p4-ui-overdue.png` | mock（P4 待审数据） | 勾选「仅逾期」后的待审列表：3 条逾期条目、SLA 逾期徽标、冲突/重复指向/已应用版本徽标、仅逾期/仅冲突筛选 |
| `knowledge-harvest-p4-ui-conflict-detail.png` | mock | 详情抽屉：冲突待核徽标、冲突详情（冲突条目/主题/差异/建议）、重复指向、审核 SLA 逾期、已应用版本、批准/拒绝 |
| `knowledge-harvest-p4-ui-rollback-confirm.png` | mock | 已应用条目详情 → 回滚确认弹窗（当前版本 v2、目标、回滚原因、风险提示） |
| `knowledge-harvest-p4-ui-rollback-result.png` | mock | 回滚成功结果（绿色结果条 + 版本更新提示） |
| `knowledge-harvest-p4-ui-runs-alerts.png` | mock | 运行记录：webhook 告警摘要展开（不影响主流程）+ 错误摘要 |

截图脚本（开发机临时工具，不入库）：Node 26 + Edge headless CDP；管理员真实登录，注入 `admin_*` 登录态；
P4 数据（逾期/冲突/回滚/告警）用 Fetch mock 贴近真实契约（当前真实库无 pending/conflict 数据，避免伪造写库）。

---

## 5. 验证结果

| 项 | 结果 |
| --- | --- |
| 前端构建 | `docker compose -f docker-compose.full.yml build frontend` → **成功**（vite build） |
| 容器/路由 | `zhongyi-frontend` healthy；`/admin/knowledge-harvest`、`/admin` → HTTP **200** |
| 真实接口 | `GET /stats` 返回 P4 字段（today_new/last_run_at/overdue_pending/conflicts 等）；`GET /staging` 返回 P4 字段与 `duplicate` 状态；`POST /staging/{id}/rollback` 已注册（真实页面触发过回滚请求用于链路校验，未见持久状态变更） |
| 真实页面 | 真实数据下：来源表 6 行（3 采集源 + 3 新源待接入）、7 张卡片渲染、重复状态可筛选展示，无白屏 |
| 新源展示 | PubMed/ClinicalTrials/MedlinePlus 三源均展示名称/许可/风险/策略/待接入状态（真实截图） |
| 逾期/冲突筛选 | mock 数据下：仅逾期过滤正确（3 条）、仅冲突过滤、徽标/倒计时正确 |
| 详情/回滚 | 冲突详情、重复指向、SLA、已应用版本展示正确；回滚确认 → 结果提示 → 版本同步；失败路径显示错误提示 |
| 运行告警 | 告警摘要与错误摘要分别展示、可展开，不影响主流程 |
| 代码质量 | 仅改前端+docs；无新增依赖；新增代码无 `console.error`；UTF-8 无 BOM |

---

## 6. 已知限制

1. 新增三源已在后端 `SOURCES` 注册（`pubmed_recent` / `clinicaltrials_gov` / `medlineplus_whatsnew`），但**尚未完成首次采集/审核数据**，来源表显示「待接入」；采集后自动显示真实许可/统计；
2. 当前真实库无 `pending` 条目、`overdue_pending` 与 `conflicts` 均为 0，逾期/冲突/回滚成功路径截图使用 mock 数据（契约与后端实现一致）；
3. 后端 `/stats` 的 `conflicts` 目前只统计 `conflict_status=suspected`；`confirmed` 若后续加入统计，前端已兼容数字/对象两种返回；
4. 运行记录的 `alerts` 字段后端 runs 表当前未单独存储（pipeline stats 有 conflicts/overdue_pending，webhook 告警走日志）；前端已兼容 `alerts`/`warnings`，后续后端返回即可直接展示；
5. 回滚后状态后端为 `rolled_back` / `rollback_failed`，前端已展示对应中文标签；若条目无 `rollback_payload`，接口返回 404，页面提示失败而非白屏；
6. 真实环境回滚属于高影响操作，本次验证仅做链路校验，成功路径截图使用 mock 响应，避免对真实知识库造成不可逆影响；建议后续在测试环境做端到端回滚验证。

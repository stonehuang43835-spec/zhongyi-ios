# 健康目标 / 任务 UI（档案 Tab + 待办徽标 + 周报）

> 任务：task-31｜范围：`frontend/src/views/Records/**`、`frontend/src/views/Public/**`、`frontend/src/api/**` + 本文档
> 后端接口（task-30，已在验证期间上线）：`/api/v1/records/members/{id}/goals[...]`、`/tasks[...]`、`/tasks/due`、`/goals/weekly-report`
> 约束：只改前端与本文档；不新增依赖；不改后端/compose。

---

## 1. 功能

1. **档案详情新增「健康目标 / 任务」Tab**（`/records/member/:id?tab=goals`）：
   - 目标卡片：标题/分类/状态（进行中/已达成/暂停）、指标与单位、基线→当前→目标值、进度条（按 direction/数值自动计算 0-100%）、截止日期、画像生成标记；
   - 目标操作：新增、编辑（含进度 current_value）、暂停/恢复、标记达成、删除、「按画像生成目标」（POST goals/rebuild）；
   - 任务列表：按「待办 / 已完成 / 已跳过(含已取消)」分组；显示类型图标、频率、优先级、到期时间（逾期红色 + 已逾期徽标）、关联目标、备注；操作「完成 / 跳过 / 取消」；支持新增任务（类型/频率/到期/优先级/关联目标/备注）；
   - 周报卡片：本周完成率、已完成/总数、逾期任务、目标进展、建议（GET weekly-report）；
   - 后端未部署/404 时：整 Tab 显示「目标服务暂不可用」+ 重试，不影响其他 Tab 与聊天。
2. **档案首页（RecordsHome）成员卡片**：显示「待办 N / 逾期 M」徽标（`tasks/due?within_hours=48`；失败静默不显示）。
3. **对话页 header**：档案徽标右上角显示红色逾期任务数字徽标（仅逾期 > 0；点击跳该成员档案 goals Tab）。

---

## 2. 文件结构

```
frontend/src/views/Records/
├── MemberDossier.tsx                    # 新增 TabKey 'goals' + TABS 项（Target 图标）
├── RecordsHome.tsx                      # 成员卡片待办/逾期徽标（并发拉取 due，失败静默）
└── components/
    └── GoalsTasksPanel.tsx              # 新增：目标/任务/周报（展示+CRUD+降级）

frontend/src/views/Public/
├── PublicPortal.tsx                     # 加载当前成员逾期任务数（失败静默）
└── components/PortalHeader.tsx          # 档案徽标右上角红色逾期数字徽标（点击跳 goals Tab）

frontend/src/api/
├── modules/records.ts                   # goals/tasks/due/weekly-report API + 归一化
└── types/records.types.ts               # HealthGoal/HealthTask/WeeklyReport/GoalInput/TaskInput 等
```

---

## 3. 接口与归一化

| 方法 | 路径 | 说明 |
| --- | --- | --- |
| GET / POST | `/api/v1/records/members/{id}/goals` | 目标列表 / 新建目标 |
| PATCH / DELETE | `/api/v1/records/goals/{goal_id}` | 编辑（含 current_value/status）/ 删除 |
| POST | `/api/v1/records/members/{id}/goals/rebuild` | 按人物画像生成目标（幂等，返回 created_goals/created_tasks/skipped） |
| GET / POST | `/api/v1/records/members/{id}/tasks` | 任务列表 / 新建任务 |
| POST | `/api/v1/records/tasks/{task_id}/complete\|skip\|cancel` | 完成（循环任务由后端算 next_due_at）/ 跳过 / 取消 |
| GET | `/api/v1/records/members/{id}/tasks/due?within_hours=48` | 到期/逾期任务（首页与 header 徽标） |
| GET | `/api/v1/records/members/{id}/goals/weekly-report` | 周报 |

归一化（后端无任务约定时的兼容处理）：

- 列表响应 `Data = {items, total}` → `asArray` 取 `items`；
- `tasks/due`：`{items, total, overdue, within_hours}` → `pending = total`、`overdue = overdue`（也兼容 `{pending,overdue}` / 纯数组，见 `normalizeDueTasks`）；
- 周报：兼容 `task_total/task_completed/completion_rate(0-1)/overdue_count/goals/suggestions` 及旧命名（`completed/total/overdue`），目标进展条目支持 `current_value/target_value/unit` 值对展示；
- 目标进度：`baseline_value → current_value → target_value` 按方向计算百分比（目标降低/升高均适用）；无基线或当前值显示 0% / 未设置数值；
- 目标方向后端取值 `increase/decrease/maintain`，前端仅用于显示与进度公式（不依赖字符串枚举）。

### 3.1 Tab 状态

| 状态 | 说明 |
| --- | --- |
| loading | 并发 GET goals + tasks（周报异步，失败静默） |
| 正常 | 目标卡片（按「进行中优先、进度高优先」排序，便于快速看到进展）+ 任务分组 + 周报 |
| 空 | 无目标/无任务空态，可新增或「按画像生成目标」 |
| 服务未部署 | 404/501/405 → 「目标服务暂不可用」+ 重试 |
| 任务操作中 | 对应按钮 loading，完成/跳过/取消后局部更新 + 刷新周报 |

### 3.2 徽标数据流

- `RecordsHome`：成员列表变化后并发 `getDueTasks(memberId, 48)`，失败静默；member 卡片显示 `待办 N` / 红色 `逾期 M`。
- `PublicPortal`：进入 /public 或切换「家人」时加载当前成员 `getDueTasks(memberId, 48)`；header 档案徽标右上角显示红色数字（仅 overdue>0），点击 `onOpenGoals` → `/records/member/{id}?tab=goals`。

---

## 4. 截图（docs/goals-ui-*.png）

| 文件 | 说明 |
| --- | --- |
| `goals-ui-tab.png` | 目标 Tab 顶部：目标卡片按进度排序，血脂管理 69%、血压管理 58%、尿酸管理 55%，含分类/状态/画像生成/截止日期与操作 |
| `goals-ui-goal-progress.png` | 周报/目标进展区域（血脂管理 5.6 → 5.2 mmol/L、尿酸管理 450 → 420、血压管理 135 → 130 mmHg） |
| `goals-ui-tasks.png` | 任务区域：待办/已完成/已跳过分组，类型/频率/优先级/逾期红色标记/关联目标 |
| `goals-ui-weekly.png` | 周报卡片：本周完成率 16%、已完成 3/19、逾期 1、目标进展、建议 |
| `goals-ui-goal-edit.png` | 「编辑健康目标」弹窗（标题/分类/方向/基线/当前/目标/截止/备注） |
| `goals-ui-task-actions.png` | 点击任务「完成」后：toast「任务已完成」、任务移入已完成分组 |
| `goals-ui-records-home.png` | 档案首页成员卡：待办 16 / 逾期 1 徽标 |
| `goals-ui-header.png` | 对话页 header：档案徽标右上角红色逾期数字「1」 |
| `goals-ui-degrade.png` | 目标接口 404（CDP mock）时「目标服务暂不可用」+ 重试的降级状态 |

---

## 5. 验证结果（真实容器 + CDP）

| 项 | 结果 |
| --- | --- |
| 构建/部署 | ✅ `docker compose build frontend` 成功，容器 healthy |
| 页面 | ✅ `/`、`/public`、`/records` 200 |
| 真实目标数据 | ✅ 后端 task-30 已上线：11 个目标、19 个任务；按画像 rebuild 返回已存在跳过（幂等） |
| 目标进度 | ✅ PATCH current_value 后血脂管理 69%、尿酸管理 55%、血压管理 58% 正常显示 |
| 任务操作 | ✅ 点击「完成」→ 后端 complete → toast「任务已完成」→ 移入已完成分组 |
| 周报 | ✅ 完成率 16%、已完成 3/19、逾期 1、目标进展与建议正常 |
| 首页徽标 | ✅ 待办 16 / 逾期 1（真实 tasks/due） |
| header 徽标 | ✅ 逾期 >0 显示红色「1」，点击跳 goals Tab |
| 降级 | ✅ 目标/任务接口 404 时整 Tab「目标服务暂不可用」+ 重试 |
| 其他档案 Tab | ✅ 概览/人物画像/体检表/时间线等回归正常 |
| 对话页回归 | ✅ 切换家人到李芳正常（header 不显示逾期徽标）、发消息/取消正常 |
| 控制台 | ✅ 无 console.error（最终稳定态） |

---

## 6. 已知限制

1. **部分画像生成目标无基线/当前值**：进度显示 0% / 「未设置数值」，需在编辑弹窗补充 baseline/current/target 后进度才有意义。
2. **header 徽标仅显示数字**：为不破坏 task-28 的 header 布局，逾期徽标以档案入口右上角红色数字叠加显示（title 提示「有 N 个任务已逾期，点击查看」），不是独立「待办 N」文字。
3. **实时性**：档案页完成任务后，RecordsHome/对话页 header 需刷新/重新进入才更新；未做跨页面状态同步。
4. **任务循环**：完成 recurring 任务后的 next_due_at 由后端计算，前端只展示；「取消」为状态取消（记录保留）。
5. **接口未就绪时**：目标服务整体降级；首页/header 徽标静默隐藏（不影响聊天）。
6. **周报目标进展**：后端返回 current/target 值对时展示数值文本；无 progress 百分比时不画进度条（避免臆造）。
7. **验证数据**：为展示徽标，真实创建了 2 条逾期演示任务（其中 1 条在完成操作中被完成，另 1 条 pending 逾期，记录保留）；目标 血脂/尿酸/血压 current_value 被 PATCH 更新用于进度截图。

---

## 7. 改动文件

```
frontend/src/views/Records/MemberDossier.tsx               # 新增健康目标/任务 Tab
frontend/src/views/Records/components/GoalsTasksPanel.tsx  # 新增目标/任务/周报面板
frontend/src/views/Records/RecordsHome.tsx                 # 成员卡待办/逾期徽标
frontend/src/views/Public/PublicPortal.tsx                 # 加载当前成员逾期任务数
frontend/src/views/Public/components/PortalHeader.tsx      # 逾期红色数字徽标（点击跳 goals）
frontend/src/api/modules/records.ts                        # goals/tasks/due/report API + 归一化
frontend/src/api/types/records.types.ts                    # 目标/任务/周报类型
docs/goals-tasks-ui.md                                     # 本文档
docs/goals-ui-*.png (9 张)
```

未改后端/compose/路由与其它页面；未新增依赖。

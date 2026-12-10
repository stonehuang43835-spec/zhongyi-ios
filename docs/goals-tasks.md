# 健康目标 / 任务（Goals & Tasks）后端

> 对应 task-30「目标任务深挖」。把人物画像（task-27）落成可追踪的**健康目标**与**待办任务**，
> 接入对话（生成前注入目标上下文、对话后抽取承诺/进展），并写时间线事件。
> 模型：`HealthGoal` / `HealthTask`（`records_models.py`，字段勿改，启动自动建表）。
> 约束：不改 frontend/compose、不改既有 records 合并/权限语义（目标/任务为新增表与新增接口）。

---

## 1. 数据模型

### HealthGoal（健康目标）

| 字段 | 说明 |
|---|---|
| `title` / `category` | 目标名；分类 `bp/glucose/lipid/uric/weight/sleep/exercise/diet/allergy/emotion/other` |
| `metric` / `unit` | 追踪指标与单位（如 收缩压 / mmHg） |
| `baseline_value` / `current_value` / `target_value` | 基线/当前/目标值 |
| `direction` | `decrease/increase/maintain` |
| `status` | `active/achieved/paused/archived` |
| `due_date` / `source` / `persona_linked` / `note` | 目标期限；来源 `manual/persona_rule/conversation`；是否画像关联 |

### HealthTask（健康任务）

| 字段 | 说明 |
|---|---|
| `title` / `task_type` | 任务名；类型 `monitor/medication/exercise/diet/sleep/checkup/followup/emotion/other` |
| `frequency` | `once/daily/weekly/monthly` |
| `due_at` / `next_due_at` | 首次到期 / 下一次到期（recurring） |
| `priority` / `status` | `low/medium/high`；`pending/done/skipped/cancelled` |
| `goal_id` / `source` / `source_id` / `notes` / `completed_at` | 关联目标；来源 manual/persona_rule/conversation；对话来源去重键 |

---

## 2. 画像 -> 目标/任务生成（`build_goals_from_persona`）

读取人物画像 `risk_tags/goals/concerns` + 近一年体检异常（复用 `persona_service._load_member_bundle` 只读），
按规则生成目标与任务：

| 触发（risk_tags / 体检异常） | 目标 | 任务模板 |
|---|---|---|
| 高血压 / 血压异常 | 血压管理（收缩压 → 130 mmHg，decrease） | 每日测量血压(daily, high)、每周记录血压趋势(weekly) |
| 糖尿病 / 血糖偏高 / 血糖异常 | 血糖管理（空腹血糖 → 6.1 mmol/L） | 每周监测空腹血糖(weekly, high)、记录每日饮食(daily) |
| 血脂异常 / 胆固醇异常 | 血脂管理（总胆固醇 → 5.2 mmol/L） | 三个月后复查血脂(once)、低脂饮食打卡(daily) |
| 高尿酸 / 尿酸异常 | 尿酸管理（尿酸 → 420 μmol/L） | 每月复查尿酸(monthly)、少嘌呤饮食(daily) |
| 超重 / 肥胖 / 体重管理 | 体重管理（体重 → 基线-5kg） | 每周有氧运动 3 次(weekly, high)、每日记录体重(daily) |
| 失眠 / 睡眠不足 / 睡眠目标 | 睡眠改善（睡眠时长 → 7h，increase） | 每日放松练习(daily, high)、固定作息打卡(daily) |
| 久坐 / 缺乏运动 | 增加运动量（每周运动次数 → 3，increase） | 每周有氧运动 3 次(weekly)、每日步行 5000 步(daily) |
| 过敏体质 | 过敏防护（maintain） | 每日检查并避开已知过敏原(daily, high) |
| 情绪管理 / 焦虑 | 情绪管理（maintain） | 每日 10 分钟呼吸放松(daily, high) |
| 饮食偏咸 / 喜甜 | 饮食调理（maintain） | 记录每日饮食(daily)、每日食盐<5g(daily) |
| 画像 goals 中未覆盖项（体质调理/备孕…） | 同名目标（category 映射） | 每周复盘进展(weekly, low) |

- **幂等**：同 `title + category` 已存在（active/achieved/paused）则跳过（`skipped` 计数），
  重复调用 `POST /goals/rebuild` 返回 `created_goals=0`；
- 新建目标写 `health_events(event_type=goal_created)`；`source=persona_rule`、`persona_linked=true`；
- 任务首次到期：recurring 24h 内、once 3 天内；`source=persona_rule, source_id=goal_id`。

---

## 3. 目标 / 任务生命周期

### 进度与达成

- `PATCH /goals/{id}` 可更新 `current_value` 等；写入后自动判定：
  - `decrease`：`current <= target` → `status=achieved`；
  - `increase`：`current >= target` → `status=achieved`；
  - `maintain`：永不自动达成；
- 达成时写 `health_events(event_type=goal_achieved)` 并在响应返回 `{goal, achieved}`。

### 任务循环

| 操作 | once | recurring（daily/weekly/monthly） |
|---|---|---|
| `complete` | `status=done`、`completed_at=now` | `completed_at=now`、保持 `pending`、`next_due_at=now+freq`（daily+1d/weekly+7d/monthly+30d） |
| `skip` | `status=skipped` | 保持 `pending`，`next_due_at` 推进（跳过本次） |
| `cancel` | `status=cancelled` | `status=cancelled`、清空 next_due_at |

- `complete/skip` 写 `health_events(task_completed/task_skipped)`；
- `GET /members/{id}/tasks/due?within_hours=`：pending 且 `next_due_at <= now+Nh`，返回 `overdue` 数量；
- 删除目标为**软删除**（`archived` + 取消 pending 任务）。

### 周报（`GET /goals/weekly-report`）

本周（周一至今天）任务完成数/完成率、逾期数、active/achieved 目标数、目标进展列表、建议：
- 有逾期 → 优先补上；
- 完成率 < 50% → 建议拆小任务；
- 有达成目标 → 注意维持；
- 规则实现为纯函数 `build_weekly_report_payload(goals, tasks, now)`。

---

## 4. API（前缀 `/api/v1/records`，用户 Bearer token，统一信封，复用成员权限）

| 方法 | 路径 | 说明 |
|---|---|---|
| GET | `/members/{id}/goals?status=` | 目标列表（含任务总数/待办数） |
| POST | `/members/{id}/goals` | 手工新建目标（写 goal_created 事件） |
| POST | `/members/{id}/goals/rebuild` | 按画像规则重建（幂等） |
| GET | `/members/{id}/goals/weekly-report` | 周报 |
| PATCH | `/goals/{goal_id}` | 更新目标/进度（自动判定 achieved） |
| DELETE | `/goals/{goal_id}` | 归档目标 + 取消未完成任务 |
| GET | `/members/{id}/tasks?status=&goal_id=` | 任务列表（含 overdue 标记） |
| POST | `/members/{id}/tasks` | 手工新建任务 |
| GET | `/members/{id}/tasks/due?within_hours=24` | 近期/逾期任务 |
| POST | `/tasks/{task_id}/complete` | 完成任务（body `{note?}`） |
| POST | `/tasks/{task_id}/skip` | 跳过任务（body `{reason?}`） |
| POST | `/tasks/{task_id}/cancel` | 取消任务（body `{reason?}`） |

权限：owner 全权、绑定成员仅自己、其他账号 403、未登录 401（复用 `records_service._load_member`）。

---

## 5. 对话接入

### 生成前（`tcm_service._enrich_persona`）

- 查询 active 目标（≤5）+ pending 任务（≤5，按 next_due_at 升序）；
- 渲染中文上下文 `goals_context`（目标当前值→目标值；今日待办/逾期标记；沟通要求）；
- 与档案/画像段合并为 `profile_context` → SystemMessage 注入 + 辨证 prompt 使用；
- steps 增加：`当前健康目标 3 个/待办任务 4 个（逾期1）`（与档案/画像 steps 合并）。

### 对话后（`records_auto_update.after_chat`）

`goal_service.apply_conversation_extraction(member_id, user_message, conversation_id)`：

| 类型 | 规则 | 动作 |
|---|---|---|
| 承诺 | `每天走 5000 步`、`每周运动 3 次`、`每天测血压/吃药`、`多喝水`、`每天放松/冥想`、`少吃盐/戒烟/限酒` | 生成 pending 任务（`source=conversation, source_id=conversation_id`，due 24h/7d） |
| 进展 | `血压 135/85`、`体重 68kg`、`空腹血糖 6.2`、`尿酸 486`、`总胆固醇 5.6` | 更新对应 active 目标 `current_value`；达成则 `status=achieved` 并写 `goal_achieved`；同时写 `goal_progress` 事件 |
| 去重 | 同 `conversation_id` + 任务 title；同会话 + 指标（`goal_progress` 事件） | 重复收尾（interrupt 补记 + 后台任务）不重复创建/更新 |
| 容错 | 任何异常只记日志，不影响对话 | — |

---

## 6. 测试

```bash
docker cp tests/test_goals.py zhongyi-backend:/app/tests/test_goals.py
docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_goals -v
```

覆盖（26 项）：

- 生成规则：高血压/多风险标签/体检异常无标签/画像 goals/去重/valid categories；
- 判定：decrease/increase/maintain/缺值 + recurring next_due；
- 对话抽取：步行/运动/测压/服药/少盐承诺，血压/体重/血糖/尿酸/血脂进展，空文本；
- 上下文/周报：目标上下文与 steps 文案、空数据、周报完成率/逾期/达成；
- API：OpenAPI 路由、rebuild 幂等、目标 CRUD + 进度达成、任务完成/跳过/取消 + due、周报、权限 403/401；
- 注入：`_prepare_profile` 合并 goals context 与 steps；
- DB 流程：对话抽取承诺/进展、同会话去重、血压 125/80 达成目标。

---

## 7. 实测（records_demo，2026-11-20）

演示账号 `records_demo@example.com / Demo123456`，默认成员王小明（高血压/过敏体质/血脂异常/高尿酸/久坐等风险标签）：

1. `POST /members/2f0698bd…/goals/rebuild` → **created_goals=11, created_tasks=15**，
   生成 血压管理/血脂管理/尿酸管理/睡眠改善/过敏防护/饮食调理 等目标与每日/每周任务；
   再次 rebuild → **created_goals=0, skipped=11**（幂等）；
2. `GET /goals?status=active` 返回 11 个 active 目标（含 current/target/任务计数）；
   `GET /tasks/due?within_hours=720` 返回待办与 overdue 统计；
3. 对话「我每天走5000步，今天量了血压135/85，怎么保持？」→ steps：
   `已加载个人健康档案：过敏2项/…；已加载人物画像（健康素养中等/风险标签 5）；当前健康目标 5 个/待办任务 5 个（逾期0）`
   （目标上下文注入 ≤5 个 active 目标 + ≤5 个待办）；
4. 对话后抽取：新增 pending 任务「每日步行 5000 步」（source=conversation, source_id=conversation_id），
   血压目标 `current_value 150→135`，写 `health_events(goal_progress)`「目标进展更新 | 血压管理：收缩压 135.0mmHg」；
5. 同一会话重复对话 → conversation 来源任务数保持 1、goal_progress 事件数 1→1（去重生效）；
6. 任务循环：recurring「每日步行 5000 步」complete → 保持 pending、next_due_at +1 天；
   once「三个月后复查血脂」complete → `done`；「每周记录血压趋势」skip → pending、next_due_at 推进；
7. `GET /goals/weekly-report` → `task_total=15, completed=2, rate=0.13, overdue=0, active_goals=11`，
   建议「本周任务完成率偏低，可把任务拆小、降低单次难度」。

---

## 8. 局限

- 目标/任务由规则生成，**不是临床处方**；目标值（如血压 130）为通用参考，需以医生建议为准；
- 对话抽取基于正则启发式，覆盖常见表达；复杂承诺（"每周三次快走每次半小时"）可能只抽到部分；
- recurring 月度按 +30 天推进（非自然月）；
- 同会话去重依赖 `conversation_id`；非 UUID 会话仍可生成任务但去重键退化为空；
- 目标达成后不再自动重新激活；如需长期管理可新建目标；
- 周报按本周（周一至当前）统计，逾期按当前时间判断。

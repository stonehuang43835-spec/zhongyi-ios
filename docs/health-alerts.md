# 健康提醒与随访（health-alerts）

> 深挖 ⑥：把"趋势分析/目标/任务"里已经算出来的结论，变成**可执行的复查任务与到期提醒**。
> 实现：`zhongyi-agentic/backend/app/src/service/alert_service.py`；
> API：`backend/app/src/controller/records_controller.py`（2 条）；
> worker：`backend/app/src/worker/tasks.py`（`scan_health_alerts_task`，每日可调度）；
> 测试：`backend/tests/test_alerts.py`（29 条）。

- [1. 触发规则](#1-触发规则)
- [2. 幂等设计](#2-幂等设计)
- [3. 提醒类型](#3-提醒类型)
- [4. API](#4-api)
- [5. worker 每日调度](#5-worker-每日调度)
- [6. 实测](#6-实测)
- [7. 局限与后续](#7-局限与后续)

---

## 1. 触发规则

所有规则都是**确定性阈值**，不调用 LLM，不构成诊断。

### 1.1 异常指标 → 复查任务（`scan_trend_alerts`）

数据源：`trend_service.member_trends(member_id)`（task-36 的体检趋势分析）。

对每条指标，满足以下**任一原因**且 `risk_level ∈ {high, medium}` 时创建复查任务：

| 原因 | 判定 |
|---|---|
| 参考范围异常 | `status ∈ {high, low, abnormal}`（最新值超参考线/历史标记异常） |
| 持续升高 | `direction == "up"` 且 `risk_level ∈ {high, medium}` |
| 历史多次异常 | `abnormal_count >= 2` 且 `point_count >= 2` |

任务字段：

```text
health_tasks: task_type=checkup, frequency=once, status=pending, source=rule,
              priority = high(risk=high) / medium, due_at = next_due_at = now + 7 天
              title = 复查总胆固醇（上次 6.5mmol/L，参考 2.8–5.2mmol/L）
              notes = 趋势解读 + 触发原因 + "系统自动生成，不构成诊断建议"
              source_id = alert:<sha256(member|trend|指标|最新日期)[:48]>
```

同时写 `health_events(event_type=alert_created)`，`details` 含
`task_id/item_name/latest/unit/status/direction/risk_level/reasons/source_id`，
`confidence` 0.8（high）/0.6（medium）；这样时间线/提醒中心都能看到"为什么提醒"。

单成员单次扫描最多创建 20 条复查任务（`MAX_TREND_TASKS_PER_SCAN`），防刷屏。

### 1.2 目标/任务到期 → 提醒（`scan_goal_reminders`）

| 对象 | 条件 | 事件 |
|---|---|---|
| 健康目标 | `status=active` 且 `due_date <= 今天`（到期/逾期） | `event_type=reminder`，`source_type=goal`，`details.reminder_type=goal_due` |
| 健康任务 | `status=pending` 且 `next_due_at <= 现在`（到期/逾期） | `event_type=reminder`，`source_type=task`，`details.reminder_type=task_due` |

事件 `details` 包含 `goal_id/task_id/title/category/task_type/due_date/next_due_at/overdue_days`，
`summary` 为「目标「控制血脂」到期日 2026-11-17，已逾期 3 天」这类可读文案。

### 1.3 聚合扫描

- `scan_member_alerts(member_id)`：1.1 + 1.2，返回 `created_tasks/created_events/counts`；
- `scan_all_members(limit=200)`：遍历 `family_members.status=active` 的成员，逐个扫描并聚合统计
  （单成员异常不影响其它成员），供 worker 每日调度。

---

## 2. 幂等设计

| 对象 | source_id | 去重语义 |
|---|---|---|
| 复查任务 | `alert:` + sha256(`member|trend|指标名|最新数据日期`)[:48] | 同指标同一"最新数据日期"**终身只建一次**；新体检（新日期）才会再建；用户完成/取消后也不重复打扰 |
| 提醒事件 | `rem:` + sha256(`member|goal/task|实体ID|日期`)[:52] | 同一目标/任务**同一天只提醒一次**；第二天会再提醒直到被处理（完成/改期/归档） |

实现：先在候选集里查 `health_tasks.source_id` / `health_events.source_id` 是否已存在，
存在即 `skipped`；因此 API/worker 反复扫描是安全的（实测第二次扫描 created=0）。

---

## 3. 提醒类型

| event_type | 含义 | 触发者 |
|---|---|---|
| `alert_created` | 异常指标自动生成的复查任务提醒 | `scan_trend_alerts` |
| `reminder` | 目标到期/逾期 或 任务到期/逾期 | `scan_goal_reminders` |

两类事件都会出现在：
- 健康档案时间线（`health_events`）；
- `GET /members/{id}/alerts` 的 `alerts` / `reminders` 列表（提醒中心）。

---

## 4. API

统一信封；成员权限复用 `records_service.assert_member_access`（非 owner/非本人 → 403）。

### 4.1 `POST /api/v1/records/members/{member_id}/alerts/scan`

对成员执行一次扫描（写操作，需要 owner/本人）。响应 `Data` 示例：

```json
{
  "member_id": "2f0698bd-…",
  "generated_at": "2026-11-20T12:09:30",
  "created_task_count": 3,
  "created_event_count": 4,
  "alert_created_count": 3,
  "reminder_created_count": 1,
  "skipped_count": 0,
  "created_tasks": [
    {"task_id": "…", "title": "复查总胆固醇（上次 6.5mmol/L，参考 2.8–5.2mmol/L）",
     "item_name": "总胆固醇", "risk_level": "high",
     "reasons": ["参考范围异常(high)", "呈上升趋势", "历史异常 2 次"],
     "source_id": "alert:b4b4…", "due_at": "2026-11-27T12:09:30"}
  ],
  "created_events": [
    {"event_type": "alert_created", "title": "异常指标提醒：总胆固醇", "summary": "总胆固醇整体呈上升趋势…"}
  ],
  "trend": {"scanned_indicators": 9, "candidates": [...]},
  "reminders": {"goal_count": 0, "task_count": 1, "created_events": [...]}
}
```

### 4.2 `GET /api/v1/records/members/{member_id}/alerts?days=7`

汇总待办/逾期/异常复查/提醒（只读）：

```json
{
  "member_id": "…", "days": 7, "from": "…", "to": "…",
  "summary": {
    "pending_checkup_count": 3, "overdue_task_count": 1, "upcoming_task_count": 20,
    "due_goal_count": 1, "overdue_goal_count": 1,
    "alert_event_count": 3, "reminder_event_count": 1
  },
  "pending_checkups": [{"title": "复查总胆固醇…", "task_type": "checkup", "priority": "high", "next_due_at": "…", "reasons": "…"}],
  "due_tasks": [{"title": "逾期演示：晚间测压", "overdue": true, "next_due_at": "…"}],
  "due_goals": [{"title": "控制血脂到正常范围", "overdue": true, "overdue_days": 3}],
  "alerts": [{"event_type": "alert_created", "title": "异常指标提醒：总胆固醇", "details": {...}}],
  "reminders": [{"event_type": "reminder", "title": "任务到期提醒：逾期演示：晚间测压"}]
}
```

参数：`days` 1–90（默认 7，控制提醒事件回看窗口；待办/逾期列表不受窗口限制）。

---

## 5. worker 每日调度

### 5.1 任务

`backend/app/src/worker/tasks.py`：

```text
scan_health_alerts_task      # celery 任务名 app.src.worker.tasks.scan_health_alerts_task
process_scan_health_alerts   # 异步实现：确保 DB 初始化 → alert_service.scan_all_members()
register_beat_schedule()     # 幂等注册每日 08:00 的 beat 调度
```

环境变量：

| 变量 | 默认 | 说明 |
|---|---|---|
| `ALERT_SCAN_MEMBER_LIMIT` | `200` | 单次最多扫描成员数（防全量过大） |
| `ALERT_SCAN_HOUR` / `ALERT_SCAN_MINUTE` | `8` / `0` | beat 触发时间（celery timezone=Asia/Shanghai） |

### 5.2 三种调度方式

1. **celery beat（推荐）**：worker 容器内已经有 `tasks.py`，另起 beat 进程即可：

   ```bash
   docker exec -d zhongyi-worker sh -c "cd /app && /app/.venv/bin/celery -A app.src.worker.celery_app beat -l info"
   ```

   （beat 只是调度器，任务仍由 worker 执行；`celery_app.conf.beat_schedule` 已注册
   `scan-health-alerts-daily`，每日 08:00 触发。）

2. **手动/cron 触发**：

   ```bash
   docker exec zhongyi-worker /app/.venv/bin/celery -A app.src.worker.celery_app \
     call app.src.worker.tasks.scan_health_alerts_task
   ```

   或宿主机 cron 每日调用一次（不受容器重启影响）。

3. **直接调用（排查用）**：

   ```bash
   docker exec -w /app -e ALERT_SCAN_MEMBER_LIMIT=3 zhongyi-backend \
     /app/.venv/bin/python -c "import asyncio,json; from app.src.worker.tasks import process_scan_health_alerts; print(json.dumps(asyncio.run(process_scan_health_alerts()), ensure_ascii=False))"
   ```

### 5.3 观测

- worker 日志：`全量扫描完成 members=x/y tasks=n events=m errors=k`；
- 单成员失败只记 `errors[{member_id,error}]`，不中断；
- 任务返回值是统计 dict（`ok/members_scanned/created_tasks/created_events/skipped/errors`），
  可配合 flower 或 `celery result` 查看。

---

## 6. 实测（2026-11-20，容器内）

### 6.1 单元/接口测试

```text
docker exec -w /app zhongyi-backend /app/.venv/bin/python -m unittest tests.test_alerts
→ Ran 29 tests ... OK（0 skip）
```

覆盖：指纹稳定/变化、触发规则（high/上升/多次异常/低风险不触发/空数据）、标题与参考范围文案、
逾期天数、事件序列化、聚合计数、scan_all 空限流、API（首次扫描生成任务+事件、二次扫描幂等、
GET 汇总、权限 403、非法 UUID 400、不存在成员 404、未登录 401）、worker（注册/beat/成功/失败 mock）。

### 6.2 demo 实测（records_demo / 王小明 2f0698bd-…）

清理我此前测试产生的 alert 任务/事件后，重新扫描：

```text
POST /api/v1/records/members/2f0698bd-…/alerts/scan  → 200
  created_task_count=3  created_event_count=4
  alert_created=3  reminder_created=1  skipped=0

created_tasks:
  复查总胆固醇（上次 6.5mmol/L，参考 2.8–5.2mmol/L）  risk=high
    reasons=参考范围异常(high)、呈上升趋势、历史异常 2 次   source_id=alert:b4b4955d…
  复查尿酸（上次 486umol/L，参考 208–428umol/L）        risk=medium
  复查收缩压（上次 138mmHg，参考 90–130mmHg）           risk=medium

created_events:
  [alert_created] 异常指标提醒：总胆固醇 / 尿酸 / 收缩压
  [reminder]      任务到期提醒：逾期演示：晚间测压

再次 scan → created_task_count=0 created_event_count=0 skipped=4   # 幂等
```

数据库证据：

```text
health_tasks: 复查收缩压 / 复查总胆固醇 / 复查尿酸  task_type=checkup status=pending
              source=rule  next_due_at=2026-11-27  priority=high/medium
health_events: alert_created ×3（总胆固醇/尿酸/收缩压）+ reminder ×1（逾期任务）
```

GET `/alerts?days=7` summary：`pending_checkup_count=3、overdue_task_count=1、
upcoming_task_count=20、alert_event_count=3、reminder_event_count=1`。

worker 全量扫描（`ALERT_SCAN_MEMBER_LIMIT=3`）：

```text
{"ok": true, "members_scanned": 3, "created_tasks": 0, "created_events": 0, "skipped": 9}
errors: 0     # 已提醒过的成员全部幂等跳过
```

---

## 7. 局限与后续

1. **不是医疗诊断**：复查任务与提醒只是"该复查了/目标到期了"的工程提醒，
   阈值（参考范围/风险分级）来自 task-36 的规则，不能替代医生判断。
2. **通知渠道未做**：当前只写 `health_events`（应用内提醒中心/时间线），
   未接短信/微信/邮件/PUSH；需要时在 `scan_*` 后加 notifier（建议幂等键复用 source_id）。
3. **提醒频率**：同一目标/任务每天最多一条（按日期去重），无"免打扰时段/静默期"配置；
   可扩展 `ALERT_QUIET_HOURS` 与用户偏好。
4. **数据依赖**：复查任务依赖体检指标（`health_checkup_items`）有数值与参考范围；
   无参考范围时只按"历史异常次数"触发。目标/任务提醒依赖 `due_date`/`next_due_at` 被正确设置
   （persona 自动生成的任务默认 24h 后到期，会每天提醒直到完成）。
5. **测试数据**：批量测试会创建测试账号/成员/任务；demo 账号王小明数据被用于实测，
   测试脚本会生成 `alerttest_*` 账号，清理可删除对应 family/member（不影响其他成员）。
6. **worker 未自动起 beat**：compose 只有 worker（任务执行），beat 需按第 5 节单独启动，
   或改用外部 cron 调用 `celery call`。

# Goal / task scenario report

- time: 2026-11-20 10:51:13 +08:00
- target account: records_demo@example.com
- target member: 2f0698bd-8067-4e31-b041-bab1aec79660
- api: http://localhost:7640
- elapsed: 80s
- goal/task api: DEPLOYED (GET goals HTTP 200, GET tasks HTTP 200)
- overall: **PASS** (11 passed, 0 failed, 0 skipped)

## Assertions

| # | check | status | detail |
|---|---|---|---|
| 1 | demo login + target member | PASS | user_id=3a862501-eff3-4f9f-8f4f-036b8896d115 member_id=2f0698bd-8067-4e31-b041-bab1aec79660 |
| 2 | goal/task API availability | PASS | goals HTTP 200, tasks HTTP 200 |
| 3 | A goal generation (goals>=3, tasks>=3) | PASS | HTTP rebuild=200 goals_active=11 tasks=19 categories=bp/lipid/sleep titles=睡眠改善; 过敏防护; 控制血压; 避免过敏原; 控制尿酸; 改善血脂 |
| 4 | A idempotent rebuild | PASS | rebuild#1 goals=11 tasks=19 -> rebuild#2 goals=11 tasks=19 |
| 5 | B conversation task extraction | PASS | new task title=每日步行 5000 步 source=conversation source_hit=True title_hit=True chat_ms=13983 |
| 6 | C progress update | PASS | no goal current_value change but timeline event found: 对话咨询：今天量了血压 135/85 |
| 7 | D task complete / recurrence | PASS | task=每日步行 5000 步 frequency=daily HTTP=200 status_after=pending next_due_at=2026-11-21T02:51:12.020494 next_occurrence=True |
| 8 | E due tasks (within 24h) | PASS | HTTP 200 due_count=17 |
| 9 | E weekly report fields | PASS | HTTP 200 completion=True overdue=True progress=True keys=week_start,week_end,generated_at,task_total,task_completed,completion_rate,overdue_count,achieved_goal_count,active_goal_count,goals,suggestions,member_id |
| 10 | conversation requests 2xx | PASS | walk chat HTTP 200, bp chat HTTP 200 |
| 11 | health events increased | PASS | timeline 111 -> 116 (delta 5) |

## Data summaries

- timeline events before: 111
- goals after first rebuild: 11 active, tasks: 19
- goal categories found: bp/lipid/sleep
- rebuild idempotency: rebuild#1 goals=11 tasks=19 -> rebuild#2 goals=11 tasks=19
- B new task: title=每日步行 5000 步 source=conversation id=f5de692f-f8fa-4ed9-acb0-4ff44fe299cb
- D completed: task=每日步行 5000 步 frequency=daily HTTP=200 status_after=pending next_due_at=2026-11-21T02:51:12.020494 next_occurrence=True
- E due tasks within 24h: 17
- E weekly report: HTTP 200 completion=True overdue=True progress=True keys=week_start,week_end,generated_at,task_total,task_completed,completion_rate,overdue_count,achieved_goal_count,active_goal_count,goals,suggestions,member_id

## Raw payload highlights

```json
goals_probe_status=200 tasks_probe_status=200
GOALS: {"RequestId":"0691fc90-131c-4eae-b3d5-7a873bc264b6","Code":"Success","Message":"获取健康目标成功","HostId":"172.19.0.1","Data":{"items":[{"id":"5a47a0b9-e356-40a4-ab37-2fe62de2870f","member_id":"2f0698bd-8067-4e31-b041-bab1aec79660","title":"睡眠改善","category":"sleep","metric":"睡眠时长","unit":"小时","baseline_value":null,"current_value":null,"target_value":7.0,"direction":"increase","status":"active","due_date":"2027-01-19","source":"persona_rule","persona_linked":true,"note":"固定作息、睡前放松，减少咖啡因与屏幕时间。","task_total":2,"task_pending":2,"created_at":"2026-11-20T02:44:28.412418","updated_at":"2026-11-20T02:44:28.412418"},{"id":"1721c7e3-f2de-4cfc-8d1c-46adcc16688d","member_id":"2f0698bd-8067-4e31-b041-bab1aec79660","title":"过敏防护","category":"allergy","metric":null,"unit":null,"baseline_value":null,"current_value":null,"target_value":null,"direction":"maintain","status":"active","due_date":null,"source":"persona_rule","persona_linked":true,"note":"避免接触已知过敏原，用药前主动告知过敏史。","task_total":1,"task_pending":1,"created_at":"2026-11-20T02:44:28.412418","updated_at":"2026-11-20T02:44:28.412418"},{"id":"d5fb5da2-eb12-4a79-b123-3df62e2d263f","member_id":"2f0698bd-8067-4e31-b041-bab1aec79660","title":"控制血压","category":"other","metric":null,"unit":null,"baseline_value":null,"current_value":null,"target_value":null,"direction":"maintain","status":"active","due_date":null,"source":"persona_rule","persona_linked":true,"note":"来自人物画像的健康目标，由规则自动建立。","task_total":1,"task_pending":1,"created_at":"2026-11-20T02:44:28.41...
TASKS: {"RequestId":"912f7c70-01b5-47ae-9faf-1e1a52687ca6","Code":"Success","Message":"获取健康任务成功","HostId":"172.19.0.1","Data":{"items":[{"id":"f5de692f-f8fa-4ed9-acb0-4ff44fe299cb","member_id":"2f0698bd-8067-4e31-b041-bab1aec79660","goal_id":null,"title":"每日步行 5000 步","task_type":"exercise","frequency":"daily","due_at":"2026-11-21T02:50:10.578735","next_due_at":"2026-11-21T02:51:12.020494","priority":"high","status":"pending","source":"conversation","source_id":"fa6638d5-407b-46e8-a6bd-288d41d82ae4","notes":"来自对话承诺（我准备每天晚饭后走 5000 步，你帮我记一下）","completed_at":"2026-11-20T02:51:12.020494","overdue":false,"created_at":"2026-11-20T02:50:10.578735","updated_at":"2026-11-20T02:51:12.020494"},{"id":"a6467262-236d-4638-b5d7-51d74672c4b2","member_id":"2f0698bd-8067-4e31-b041-bab1aec79660","goal_id":null,"title":"逾期演示：晚间测压","task_type":"monitor","frequency":"once","due_at":"2026-11-19T02:47:32.461183","next_due_at":"2026-11-19T02:47:32.461183","priority":"high","status":"pending","source":"manual","source_id":null,"notes":"task-31 徽标截图用例","completed_at":null,"overdue":true,"created_at":"2026-11-20T02:47:32.477682","updated_at":"2026-11-20T02:47:32.477685"},{"id":"33d110e5-d205-41b7-bc21-97200f3882d8","member_id":"2f0698bd-8067-4e31-b041-bab1aec79660","goal_id":null,"title":"每日步行 5000 步","task_type":"exercise","frequency":"daily","due_at":"2026-11-21T02:46:59.025682","next_due_at":"2026-11-21T02:46:59.025682","priority":"high","status":"pending","source":"conversation","source_id":"99dac711-8b65-...
WEEKLY: {"RequestId":"1076897e-059d-46d1-bb9b-b9646a5d6dbb","Code":"Success","Message":"获取周报成功","HostId":"172.19.0.1","Data":{"week_start":"2026-11-16","week_end":"2026-11-22","generated_at":"2026-11-20T02:51:13.213790","task_total":19,"task_completed":4,"completion_rate":0.21,"overdue_count":1,"achieved_goal_count":0,"active_goal_count":11,"goals":[{"id":"5a47a0b9-e356-40a4-ab37-2fe62de2870f","title":"睡眠改善","category":"sleep","current_value":null,"target_value":7.0,"unit":"小时","status":"active"},{"id":"1721c7e3-f2de-4cfc-8d1c-46adcc16688d","title":"过敏防护","category":"allergy","current_value":null,"target_value":null,"unit":null,"status":"active"},{"id":"d5fb5da2-eb12-4a79-b123-3df62e2d263f","title":"控制血压","category":"other","current_value":null,"target_value":null,"unit":null,"status":"active"},{"id":"78874e5d-843d-463e-ae8f-c280e221f94e","title":"避免过敏原","category":"other","current_value":null,"target_value":null,"unit":null,"status":"active"},{"id":"6136d9ae-d57f-482e-a73a-37264dc9af8a","titl...
DUE: {"RequestId":"5203f289-10b0-4fb9-8416-288b7de579f7","Code":"Success","Message":"获取待办任务成功","HostId":"172.19.0.1","Data":{"items":[{"id":"a6467262-236d-4638-b5d7-51d74672c4b2","member_id":"2f0698bd-8067-4e31-b041-bab1aec79660","goal_id":null,"title":"逾期演示：晚间测压","task_type":"monitor","frequency":"once","due_at":"2026-11-19T02:47:32.461183","next_due_at":"2026-11-19T02:47:32.461183","priority":"high","status":"pending","source":"manual","source_id":null,"notes":"task-31 徽标截图用例","completed_at":null,"overdue":true,"created_at":"2026-11-20T02:47:32.477682","updated_at":"2026-11-20T02:47:32.477685"},{"id":"0ac3f80d-b590-4396-9946-96bb6010eeab","member_id":"2f0698bd-8067-4e31-b041-bab1aec79660","goal_id":"eb3e64cf-7226-4c45-aa63-45443f9d1e27","title":"低脂饮食打卡","task_type":"diet","frequency":"daily",...
```

> NOTE: simulation/consistency check, not a medical or product acceptance of goal quality.

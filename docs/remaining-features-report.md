# Remaining features end-to-end verification report

- time: 2026-11-20 12:18:11 +08:00
- account: records_demo@example.com
- member: 2f0698bd-8067-4e31-b041-bab1aec79660
- api: http://localhost:7640
- web: http://localhost:7641
- elapsed: 56s
- overall: **PASS** (11 passed, 0 failed, 0 skipped)

## Assertions

| # | check | status | detail |
|---|---|---|---|
| 1 | demo login + target member | PASS | user_id=3a862501-eff3-4f9f-8f4f-036b8896d115 member_id=2f0698bd-8067-4e31-b041-bab1aec79660 |
| 2 | device wearables summary | PASS | HTTP 200 fields=11 |
| 3 | device list | PASS | HTTP 200 devices=12 |
| 4 | frontend /records page | PASS | HTTP 200 bytes=11860 (device UI detail is covered by CDP checks) |
| 5 | alerts scan structure | PASS | HTTP 200 created_sum=0 fields=member_id,generated_at,trend,reminders,created_tasks,created_events,created_task_count,created_event_count,alert_created_count,reminder_created_count,skipped_count,trend_candidates,goal_count,task_count |
| 6 | alerts scan idempotent | PASS | first_created=0 second_created=0 (no growth) |
| 7 | alerts list fields | PASS | HTTP 200 items=3 fields=member_id,days,from,to,summary,pending_checkups,due_tasks,due_goals,alerts,reminders |
| 8 | tongue evidence in chat | PASS | HTTP 200 elapsed_ms=18638 tongue_in_steps=True tongue_in_answer=True content_len=671 |
| 9 | chat without tongue_analysis | PASS | HTTP 200 elapsed_ms=6931 |
| 10 | tool-calling stream (SSE) | PASS | HTTP 200 events=38 tool_step=True done=True content_len=62 (attempt 1: events=6 done=True tool=False; attempt 2: events=6 done=True tool=False; attempt 3: events=38 done=True tool=True) |
| 11 | chat requests 2xx | PASS | 3/3 chat requests HTTP 200 |

## Feature 1 - device management

- status: **PASS**
- evidence: summary HTTP 200 fields=11
- steps:

```
```

- excerpt:

```

```

## Feature 2 - health alerts

- status: **PASS**
- evidence: scan HTTP 200 list HTTP 200 created_sum=0
- steps:

```
```

- excerpt:

```

```

## Feature 3 - tongue evidence in diagnosis

- status: **PASS**
- evidence: HTTP 200 elapsed_ms=18638 tongue_in_steps=True tongue_in_answer=True content_len=671
- steps:

```
已加载个人健康档案：过敏2项/用药1项/既往史1项/体检异常7项；已加载人物画像（健康素养中等/风险标签 5）；当前健康目标 5 个/待办任务 5 个（逾期1）；已加载体检趋势（异常指标 3 项 / 指标 8 项）；已加载可穿戴设备数据（7 类指标）；已加载舌象分析结果（舌色/苔色/区域/齿痕/裂纹）
[中间件] 开始执行前置检查
[中间件] 前置检查完成
路由分析完成: tcm-image
古籍向量检索: 命中 5 条（来源: Qdrant 向量检索；重排: bge-reranker-v2-m3（命中 5））
一般性回答生成完成
[中间件] 开始执行后置检查
[中间件] 后置检查完成
档案过敏校验: 命中 1 项（档案过敏原: 青霉素、花粉）
```

- excerpt:

```
先别太担心。你说的**怕冷、乏力**，加上舌象提示的**淡红舌、黄厚苔，可能有齿痕**，可以作为辨证线索，但不能仅凭舌照定证。整体看既有“寒、乏力”的表现，也有“苔黄厚”的线索，未必是单纯阳虚；痰湿、饮食作息、贫血或甲状腺等问题也可能造成乏力怕冷。

中医里，**齿痕舌常提示脾气不足或湿气偏重**；黄厚苔则可见于湿浊郁久化热等情况。两者同时出现时，建议先观察并面诊，不要自行按“阳虚”长期进补，也不建议自行服用温补药或清热祛湿成药。你有高血压并服用氯沙坦，任何中药或保健品都先让医生/药师核对；你对青霉素和花粉过敏，务必主动告知，避免相关药物或可能引发过敏的制剂。

**现在可以先这样调理：**
- 保暖、规律吃饭和睡眠；饮食温和清淡，少咸、少油腻及酒，暂不大量吃辛辣温补或生冷食物。
- 温水分次饮用；尿酸偏高，少吃动物内脏、浓肉汤及大量海鲜。
- 乏力时不要勉强高强度运动，可散步并循序渐进；手环步数记录可能有误，以舒适度为准。
- 记录怕冷、乏力出现多久、体温、睡眠及早晚血压。你今天可补做**晚间测压**；按计划每月复查尿酸，并与医生讨论血脂复查。

若症状持续或加重，建议预约全科/内科评估，医生可根据情况考虑血常规、甲状腺功能等检查。若出现胸痛、呼吸困难、晕厥、明显心悸或肢体冰冷发紫，请及时就医。

> ⚠️ 过敏安全提示（来自个人健康档案）：以下内容与您的过敏史冲突，请勿自行使用...
```

## Feature 4 - tool-calling stream progress

- status: **PASS**
- evidence: HTTP 200 events=38 tool_step=True done=True content_len=62 (attempt 1: events=6 done=True tool=False; attempt 2: events=6 done=True tool=False; attempt 3: events=38 done=True tool=True)
- steps:

```
```

- excerpt:

```
可以呀！你想算什么呢？如果是 BMI，请告诉我身高和体重。档案里有体重 68.5 kg，但没有身高；补充身高后我就能帮你算。
```

## Raw highlights

```
openapi_status=200 alerts_available=True tongue_field=True
sse_event_types=thread_init | 安全检查 | 意图识别 | 生成回答 | 工具调用: medical_calculator(bmi)… | 工具结果: 错误: 计算失败: CalculatorError: 缺少必填参数 weight_kg（体重） | content | 完成处理 | done
sse_event_count=38 done=True tool_step=True
```

> NOTE: API/SSE level check; detailed UI rendering is verified by the CDP checks.

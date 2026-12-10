# 每日健康汇总日期边界修复（2026-12-05）

## 问题

用户截图 2026-12-04「每日健康汇总」中出现：

- 11/29、11/30、12/01、12/02、12/03 的任务到期提醒；
- 可穿戴原始同步事件；
- 多轮旧式/回音问询；
- 历史某天使用了当前穿戴数据。

用户要求：**每日内容只属于当天，界限清晰，不重复旧数据。**

## 根因

1. **任务提醒按“生成日”落在当天事件表**：`event_type=reminder/source=task` 的事件在 12/4 生成，但正文引用 11/29 的任务；原汇总把当天所有 health_events 都塞进 `condition_events`，所以旧任务被带到 12/4。
2. **穿戴原始同步事件**（`device_metric_import`/`wearable_sync`）也被塞进 `condition_events`，与【穿戴数据】重复。
3. **语音记录事件**（`activity/voice_record`）当天生成，但今日上报已有，重复。
4. **历史汇总的穿戴数据**调用 `metrics_summary(days=1)`，取的是“当前最近 1 天”，不是目标日期，导致 12/4 汇总显示 12/5 的数据。
5. **康养问询**只按消息时间过滤，未过滤 TTS 回音/闲聊，显示 20+ 轮噪声。

## 修复

### 每日事件只收当天真实健康事件

`daily_report_service.build_daily_archive` 排除：

```text
daily_summary, daily_report, document, exam, onboarding, profile,
conversation, conversation_diagnosis, health_overview, metric_analysis, ai_analysis,
reminder, task_due, task_reminder, followup,
device_metric_import, wearable_sync,
activity, diet, symptom, medication, mood, sleep, note, voice_record, vitals
```

并按标题过滤“任务到期提醒 / 可穿戴数据同步 / 设备数据同步”，`condition_events` 去重、最多 8 条。

### 康养问询只留当天康养主题

- 仅 `Message.created_at` 在目标日 00:00–23:59:59；
- 过滤 TTS 回音/口头填充：我在听、没听清、再说一遍、听这口气、你是说哪、嗯/好/啊等；
- 仅保留含健康词（舌象/血压/睡眠/心率/血氧/血糖/用药/复查/体检/身体/症状/疼/不舒服/头晕/胸闷/心慌/饮食/吃/睡/药/月经/调理/康养）的问句；
- 最多 6 条；显示条数改为实际展示条数，不再显示“22 轮”。

### 穿戴数据按目标日取数

`device_service.metrics_summary` 新增 `start_at/end_at` 可选范围；每日汇总传入目标日 `00:00:00–23:59:59`，不再用当前最近 1 天。

## 重建历史汇总

已对 2026-12-03、12-04、12-05 重新生成 `daily_summary`：

```text
2026-12-03 True
2026-12-04 True
2026-12-05 True
```

## 修复后效果

- 12/4 汇总不再出现 11/29 任务提醒；
- 不再出现“可穿戴数据同步”重复条目；
- 12/4 康养问询由 6 条噪声降为 2 条真实健康问题；
- 每日事件去重；
- 历史穿戴数据按目标日范围读取（12/3 已显示 12/3 的睡眠/血压，而非当前值）。

## 边界

- 每日汇总只描述**目标日**，不把跨天任务/旧对话带入；
- 历史任务仍可在任务中心查看，不再进入当天健康汇总；
- 真实设备数据是否齐全取决于当天是否有同步记录。

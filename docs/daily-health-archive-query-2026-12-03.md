# 每日健康汇总在哪里查询（2026-12-03，1.5.421）

## 手机端入口

**我的 → 历史健康档案**（或「档案」页 → 查看完整档案）→ 向下到 **每日健康记录**。

- 显示最近 30 天，按日期倒序；
- 每条显示：`YYYY-MM-DD · 每日健康汇总` + 当天 summary；
- 今天这一条在 **23:50** 自动任务跑完后出现；之前的日期若有汇总会立即显示。

## 每日汇总包含什么

同一条 `daily_summary` 现在汇总当天全部康养相关信息：

- **吃**：早餐/午餐/晚餐/加餐；
- **运动/活动**：散步、锻炼、康养运动、步数、活动能量；
- **睡眠**：睡眠感受 + 设备睡眠时长；
- **病情**：症状、严重程度、心情、备注；
- **用药/康养**：用户上报的用药与康养事项；
- **检查**：当天体检/化验机构、类型、摘要、异常项数；
- **档案文档**：当天上传的体检报告/检查报告/病历/处方/疫苗记录等；
- **健康事件**：当天症状、就诊、舌象、手动记录等（排除 AI 长文和系统事件）；
- **康养问询**：当天健康问答的主题（数据/天气/日期查询按规则不进入对话，也不汇总）；
- **穿戴数据**：睡眠、血压、心率、血氧、HRV、压力、步数、活动能量、距离。

同时 `health_events.details.sections` 保存结构化分区（diet/activity/sleep/condition/
condition_events/checkups/documents/medication/wearable/queries），后续页面可直接分区展示。

## 数据来源

- 表：`health_events`，`event_type=daily_summary`，`source_id=daily_summary:YYYY-MM-DD`；
- 接口：`GET /api/v1/records/members/{member_id}/timeline?limit=30&event_type=daily_summary`；
- 每日 23:50（Asia/Shanghai）`daily_health_archive_task` 自动生成；手动汇总走
  `DailyReportService.archive_health_summary`。

## 电脑/Web

健康档案 → 时间线（Records → Timeline）中查看 `每日健康汇总` 事件；接口同上。

## 发布

- Android **1.5.421 / 455**
- 大小 89,468,193 字节
- SHA256 `7E0450879C1CE206ACE415FF20961CABCFF2715511AEA52E53479440288D95C2`
- 线上 APK HEAD 200；HarmonyOS 保持 1.2.46/1002046。
- UI 已在 emulator-5554 实测：页面显示“每日健康记录”、`2026-12-03 · 每日健康汇总` 与摘要。

## 说明

- 1.5.420 及更早版本没有这个列表，只显示「健康事件 N 条」；需要升级 1.5.421。
- 每日汇总依赖当天数据；如果当天没有任何上报/穿戴/问询，也会生成“今日未主动上报不适”的汇总，但仍要等 23:50 定时任务。

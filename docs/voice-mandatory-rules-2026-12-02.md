# 语音对话强制规则（2026-12-02 锁定）

> 本文件是产品级硬规则；任何语音/问询改动必须先检查这 4 条，违反即 P0。

## 规则与代码落点

| # | 规则 | 实现 |
|---|---|---|
| 1 | 睡眠/心率/血压/血氧/步数等穿戴数据问题，**必须先查数据库实时回答** | Android：`WakeWordService.looksLikeDataQuery` → `/api/v1/voice/command`（`intent=query_data`）；后端：`voice_companion_stream` 入口 `_looks_like_metric_query` → `_query_health_data`，`query_type=data_local` |
| 2 | 康养/科普类问题，**先查本程序知识库** | `_voice_kb_direct_answer`（wellness_knowledge + `_VOICE_FAQ`）在调用大模型前直接返回，`query_type=local_kb` |
| 3 | 用户每日上报（餐食/活动/症状/心情/睡眠感受）**实时落每日历史，并汇总进健康档案** | `/voice/command` 记录意图 → `daily_report_service.upsert`；同日 `HealthEvent(event_type=daily_report)` 实时更新；`archive_day_summary()` 生成 `event_type=daily_summary`（含当日饮食+穿戴数据）并刷新档案缓存 |
| 4 | 数据库/知识库都无法回答，**才允许走大模型** | 数据/知识库分支均在大模型之前；只有两者返回空才进入 `llm.astream` |

## 延迟与端到端体验

- 数据/知识库回答：后端 `first_sentence` 实测 **70–300ms**；
- 大模型回答：客户端在 **1.2 秒**未出字时先说“我在听”（`startThinkingPrompts`），避免超过 3 秒的无声等待；
- “本轮结束”：立即停止并播一句“好的，下次再聊”，不再等 5–6 秒的本地 TTS；
- 唤醒后不再播“我在，请说”，直接进入聆听。

## 回归验证

```text
50 组自动问答（_scratch/dialogue_result3.txt）：50/50 有回答，0 空回复/0 报错，无 >8s
数据查询 /companion/stream：我最近血压多少 → first_sentence_ms=70（不再走大模型）
每日汇总：daily_archive.archived=true，event_type=daily_summary，summary 含午餐+睡眠+血压+心率+步数
```

## 禁止事项

- 禁止数据问题先调用大模型再“补充数据”；
- 禁止知识库命中后仍调用大模型改写；
- 禁止语音上报只存内存/不落 `daily_reports` 与 `health_events`；
- 禁止“本轮结束”播放长 TTS 或阻塞等待。

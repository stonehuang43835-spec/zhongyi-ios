# 会话实时落库与每日健康汇总（2026-12-03）

## 部署结果（2026-12-03 12:27）

- 后端 8 个文件已上传并备份到 `/opt/zhongyi-agentic/backend/_backup_20261203-122616`；
- `backend` / `worker` / `beat` 镜像已重建并 healthy；
- 容器内导入校验通过：`conversation_log_service` / `chat_preanswer_service` / `weather_service` / `daily_report_service`；
- worker 已注册 `daily-health-archive`（每日 23:50 Asia/Shanghai）；
- 线上 Android **1.5.413 / 447**，HarmonyOS **1.2.46 / 1002046**，清单 SHA 与 APK/HAP 一致；
- 语音门禁在 **emulator-5554** 技术链路通过（TTS/ASR/静音/唤醒注入）；**真机真人声学验收仍未执行**，不能宣称真机通过；
- 回归：文字问询“今天几号”返回 `local_time` 且**未新增** conversation；穿戴数据“心率多少”也未新增；
  康养问题“湿气重怎么调理”新增 conversation；测试成员 timeline 已出现 `daily_summary` 事件。

> 部署时服务器没有 `python` 命令，第一次 `py_compile` 失败是环境问题；已改为自动选择 `python3`/`python`，随后编译、构建成功。

## 目标

1. **只把需要康养对话的轮次**（知识库直答、大模型/Agent、医疗安全、用药咨询、健康兜底）写入
   `conversations` + `messages`；穿戴数据查询、天气、日期/时间、提醒/指令、澄清语**不进入对话框历史**。
2. 每日自动把成员当天的上报、穿戴数据、健康问询主题汇总成 `health_events.daily_summary`，
   在健康档案时间线中可见；不依赖用户当天是否主动上报。

> 2026-12-03 用户明确：从数据库数据表（穿戴设备数据）和网络天气、日期问询等不需要记录；
> 只有和康养问题相关、需要知识库/大模型回答的问题才续在对话框中。

## 1. 会话实时落库

新增 `backend/app/src/service/conversation_log_service.py`：

- `record_turn(user_id, conversation_id, user_text, assistant_text, member_id, channel, query_type)`
- 独立短事务；失败只记日志，不影响回答；
- 会话不存在时创建 `Conversation`（`general_chat`，标题=首问前 40 字）；
- 写两条 `Message`：`user` + `assistant`，带 `message_metadata`（channel/query_type/member_id）；
- 同步 `ConversationMemberLink`，让每日汇总能按成员统计；
- 去重：最近 4 条里已有相同 user/assistant 文本且 90 秒内，视为 Agent 已保存，不重复写。

### 已接入入口

| 入口 | 端点 | 记录条件 |
|---|---|---|
| Web 文字对话框 | `/api/v1/chat/generate` | 知识库/LLM/安全/用药/健康兜底；天气/日期/档案/数据查询不记 |
| Android 文字 | `/api/v1/voice/turn/text-stream` | 知识库/LLM/安全/用药/健康兜底；本地天气/日期不记 |
| Harmony 文字/语音 | `/api/v1/voice/turn` | 知识库/LLM/安全/用药；数据/天气/日期不记 |
| 语音逐句流 | `/api/v1/voice/turn/stream` | 知识库/LLM/安全；数据/天气/日期不记 |
| 实时语音 | `/api/v1/voice/realtime` → `/companion/stream` | 知识库/LLM/安全/用药；数据/天气/时间不记 |
| Android 唤醒本地直答 | 本地 `tryLocalAnswer` / `commandResult` | **不记录**（天气/日期/穿戴数据/提醒/指令） |
| 语音记录 | `/api/v1/voice/command` | 继续写 `voice_utterances`（业务审计，不是对话框历史） |

> 排除规则：`data_local`、`local_data`、`local_weather`、`local_time`、`voice_query`、
> `voice_reminder`、`voice_action`、`voice_record`、`clarify` 不写 `conversations`。
> Agent 分支自己也会保存消息；`record_turn` 的内容+时间去重避免重复。

## 2. 每日自动汇总健康档案

`DailyReportService.archive_health_summary(account_id, member_id, target_date)`：

- 当天有 `daily_reports` 时用其摘要；没有时写“今日未主动上报不适”，仍生成汇总；
- 加入设备最新睡眠/血压/心率/步数；
- 加入当天问询记录：轮数 + 前 8 个用户问题主题（来自 `messages`，通过 `ConversationMemberLink` 限定成员）；
- 幂等 upsert `HealthEvent(event_type="daily_summary", source_id="daily_summary:YYYY-MM-DD")`；
- 写入后失效档案/健康概览缓存。

定时任务 `app.src.worker.tasks.daily_health_archive_task`：

- 每天 **23:50（Asia/Shanghai）** 遍历 active 家庭成员；
- 对每个成员调用 `archive_health_summary`，最多 1000 名成员；
- 可用 `DAILY_ARCHIVE_HOUR` / `DAILY_ARCHIVE_MINUTE` 调整；
- 手动补跑：`daily_health_archive_task.delay("2026-12-03")`。

原有 `archive_day_summary`（用户每次上报时实时刷新）保留；定时任务是兜底，保证“没上报也有档案汇总”。

## 3. 部署文件

后端（需重建镜像）：

```
service/conversation_log_service.py
service/daily_report_service.py
controller/chat_controller.py
controller/voice_controller.py
service/chat_preanswer_service.py
service/weather_service.py
service/voice_prompt_v3.py
worker/tasks.py
```

需要同时重建 `backend` 与 `worker`/`beat`（每日任务在 worker 执行、beat 负责触发）；只重启 backend 不生效。

## 4. 验收

- 文字问 3 轮 → `conversations` 会话存在、`messages` 每轮 user+assistant 各 1 条；
- 语音说 2 轮 → 同上；`ConversationMemberLink` 指向正确成员；
- 同一轮不出现重复 user/assistant（Agent 已保存时记录器跳过）；
- 次日 00:00 前检查 `health_events` 有 `daily_summary`，summary 含上报/穿戴/问询，档案时间线可见；
- 手动补跑任务：`daily_health_archive_task.delay("YYYY-MM-DD")`。

## 5. 边界

- 会话记录是**用户可见消息**，不保存 ASR 原始音频；`voice_utterances` 仍存语音指令/存档。
- Agent 的异步后台保存与记录器存在毫秒级竞态，靠 90 秒内容去重；极端并发生成同一问题时可能重复，需以 turn id 彻底解决（后续）。
- 每日任务遍历 active 成员；无档案/无成员数据的账号不会产生事件。
- 生产部署/worker 重建尚未执行时，以上代码不生效。

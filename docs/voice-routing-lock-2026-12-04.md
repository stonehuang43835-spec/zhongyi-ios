# 语音路由锁定与回归（2026-12-04，Android 1.5.440）

> 用户实测问题：
> - “小安，今天我走了多少步？”唤醒后先说“稍等，让我先思考一下”，再答无关内容；
> - 第二次同样问题答对；
> - “今天中午我睡了多久”只说了“今天中…”就停，再问没反应。

## 1. 根因

### 1.1 查询被识别成“记录”

`looksLikeRecord()` 原来只要句子里有 **“走了”/“睡了”** 就返回 true：

```text
今天走了多少步   → 走了 → record=true
今天中午睡了多久 → 睡了 → record=true
```

而数据查询分支条件是：

```java
(looksLikeDataQuery(text) || looksLikeMealQuery(text)) && !looksLikeRecord(text)
```

所以真正的数据查询被 **记录分支截走**，进入通用 `command`/后续 LLM 兜底，出现：

- “稍等，让我先思考一下”；
- LLM 答非所问；
- 流式回答被截断/会话状态异常。

### 1.2 数据查询失败后落入 LLM

数据分支原来只在 `queryReply` 非空时 `continue`；空结果会继续往下走到健康/LLM 分支，导致“查询类问题被 AI 自由回答”。

### 1.3 短答被 barge-in 误截断

确定性短答也调用 `waitTtsIdle()`，会启动 `BargeInMonitor`。设备没有 AEC 时，扬声器自己的 TTS 可能被当作插话，导致只播几个字就 `serverTts.stop()`；之后会话仍在 standby，但用户感知就是“停了、再问没反应”。

## 2. 修复后的优先级（必须按序，禁止调换）

1. **结束语**（退下/结束/不说了/安静）→ 立即停 TTS、告别一次、结束本轮。
2. **天气/日期/时间**本地确定性回答 → 直接播，不思考、不进 LLM。
3. **数据/查询**（步数、睡眠、血压、心率、报告等）→ `/api/v1/voice/command` → 直接播；空结果只播“这次没有查到数据，请稍后再试”，**禁止落 LLM/思考**。
4. **记录/提醒/行动** → `/voice/command` → 直接播；明确“帮我记录…”必须走记录分支直接确认，**不得播放思考垫句、不得进入 LLM**。
5. **健康/康养知识问答** → Qwen/companion SSE，允许 `startThinkingPrompts`，且只说一次“我先思考下，请稍等”。
6. **其他未知意图** → 直接“这个我没听清，请再说一遍”，**不调用 LLM/不播思考**。

### 查询与记录判定

- 含 `多少/多久/多长时间/几小时/几分钟/几次/怎么样/如何/好吗/正常吗/什么/哪些` → 视为 **查询**，不是记录。
- 只有 `帮我记录/记录一下/记一下/记下/上报/打卡` 或“吃了/喝了/服药/走了/睡了/醒来 + 数值”才视为记录。
- 查询分支不再用“先命中记录就跳过”的模糊判断；数据查询优先。
- 记录分支先于数据/健康/LLM；“今天5点就醒来了”写入 `sleep_feel` 与健康事件，语音直接回“好的，已帮您记录并存档”。

## 3.5 每日记录在哪里看

- **今天**：首页「今日情况上报」查看/编辑；健康档案「每日健康记录」顶部「查看今日明细」。
- **历史每天**：档案 → 健康档案 → 每日健康记录 → 点某天「查看明细」，展开饮食/运动/睡眠/病情/用药/检查/档案/穿戴/问询。
- 每日汇总卡仍保留摘要；明细从 `health_events.daily_summary.details.sections` 读取，不再只有一行摘要。
- 今日上报按手机本地日期查询（`/daily-reports/today?date=YYYY-MM-DD`），避免服务器 UTC 跨日显示昨天。

## 3. TTS 规则

- 唤醒“我在”：只播一次，短答不启动 barge-in。
- 确定性短答（≤40 字，如“今天共走了 3133 步”“今天中午没有监测到睡眠记录…”）**不启动 barge-in**，保证播完；播放结束后回到会话聆听。
- 长健康回答仍保留 barge-in；用户说“退下/结束”立即停。
- `startThinkingPrompts` 只播一次“我先思考下，请稍等”，不再补第二句“请稍等”。
- 不再对数据查询说“先思考一下”。

## 4. 实际回归结果

2026-12-04 模拟器注入（真实 app `WakeWordService` 文本注入，不是 mock）：

```text
RUN steps 小安，今天我走了多少步？       PASS
RUN sleep 小安，今天中午我睡了多久？     PASS
RUN record_wake 小安，帮我记录一下今天5点就醒来了 PASS
RUN record_activity_range 小安，帮我记录早上6-7点在玩手机 PASS
RUN record_implicit_activity 小安，早上6-7点在玩手机 PASS
RUN health 小安，我最近睡眠不好怎么办？ PASS
VOICE_ROUTING PASS 6/6
```

活动/隐式记录日志：

```text
session routing flags data=true meal=false record=true health=false
session record reply saved=true: 好的，已帮您记录并存档。
direct tts wait len=12 bargeIn=false
session implicit record reply saved=true: 好的，已帮您记录并存档。
```

记录分支日志：

```text
session routing flags data=true meal=false record=true health=false
session record reply saved=true: 好的，已帮您记录并存档。
direct tts wait len=12 bargeIn=false
```

这条 **没有任何** `thinking prompt` 或 LLM stream；记录直接确认。

数据查询日志：

```text
session routing flags data=true meal=false record=false health=false
session query reply: 今天共走了 3133 步。
direct tts wait len=13 bargeIn=false
```

睡眠日志：

```text
session routing flags data=true meal=false record=false health=false
session query reply: 今天中午没有监测到睡眠记录；戒指需要佩戴并完成同步才会有数据。
direct tts wait len=31 bargeIn=false
```

健康问题日志：

```text
session routing flags ... health=true
thinking prompt start (AI still generating, health=true)
```

> 说明：注入验证的是“路由/垫句/直接答复/TTS 保护”，**不是真人声学验收**；真机仍需用户说一次三条问题。

## 5. 门禁与锁

- `_scratch/voice_routing_regression.py`：六条用例；数据查询必须是 `data=true/record=false`、有 `session query reply`、无 `thinking prompt`/LLM stream；记录用例必须有 `session record reply saved=true`（或隐式 `session implicit record reply saved=true`）且无 thinking/LLM、无“没听清/记录失败”；健康用例必须有 thinking。
- `_scratch/release_gate_voice.py`：在原有 TTS/ASR/唤醒检查后，自动运行 `--data-only` 路由回归；失败则 **VOICE_GATE FAIL**，`publish_next.py` 拒绝上传。
- 规则同时写入 `AGENTS.md`；后续改 `WakeWordService` 路由、`looksLikeRecord`、`waitTtsIdle`、TTS barge-in 必须重跑。
- 不允许再把“查询类问题”加入健康/LLM 兜底，也不允许在数据分支前用 `looksLikeRecord` 一刀切。

## 6. 发布

- Android **1.5.440 / 474**
- SHA256 `4D17AA9A471B0634D7018B63F5461656AF19745DC6BCA7DC95C639D6EC85F461`
- 下载：https://tend.ldityun.com/downloads/lingdong-kangyang-1.5.440.apk
- 线上 HEAD 200；`VOICE_GATE PASS`（TTS 200 / ASR 200 / 静音 200 / 数据+记录路由 5/5）。
- 全量路由回归 6/6：步数、睡眠、早醒记录、活动时间段、隐式活动记录、健康问题；**真人声学未验证**（本机只有模拟器，真机仍需用户说一次）。
- 后端同步部署：记录解析（早醒/醒来、活动时间段、通用记录 note）、记录直接确认、时间戳时区归一、今日上报按手机本地日期查询。

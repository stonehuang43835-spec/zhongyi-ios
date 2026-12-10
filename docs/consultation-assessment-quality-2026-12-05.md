# 问询综合评估与时段整改（2026-12-05）

## 1. 用户反馈（原话）

> 问询模式下，适用于知识库或者知识库+大模型的问答，但不管这两种问答如何，都必须基于当前用户个人身体情况、健康档案、历史记录、最新检查单、最新体检表、最新舌象记录等综合知识库专业回答，要是知识库没有答案的，才去大模型问询，这个原则说了多少次了，麻烦你强制记忆并执行。同时你看看附图，我问现在身体综合素质咋样，完全不像专业的康养师回答，而且现在时间是下午2点过了，竟然回答是早上去走走，这简直回答的非常差劲，麻烦你全局整顿优化，本次必须执行到位，体现你的专业和温馨。

附图：12-05 14:10，用户问「我现在身体综合情况如何？」，回复只有血压 + 睡眠两句，末尾写「今早吃完饭后去公园慢走二十分钟，别累着。这两天早上醒来先坐」，且句子被截断。

## 2. 根因（4 条，都是代码级）

1. **没有「综合评估」意图与直答**：`chat_preanswer_service` 只识别单指标、评分、舌象、档案等，
   “我现在身体综合情况如何”落到 LLM 自由发挥；LLM 只拿到很薄的上下文，于是只说了血压和睡眠。
2. **文字问询复用了语音提示词**：`/voice/turn/text-stream`（Android/Harmony/iOS 问询页）
   使用 `_voice_agent_system_prompt()`（V3 语音版）+ `VOICE_MODE_SUFFIX`（“2–4 句、120 字以内”）。
   语音提示词还要求数字口语化、去 Markdown，所以文字回答又短又像语音，最后还被截断。
3. **回答不知道“现在几点”**：所有提示词都没有注入当前时间；模型把用户今天早上已完成的活动
   （今天上报的“公园慢走 20 分钟”）当成了“现在可以去做”的建议。
4. **个人知识库没有成为回答的第一依据**：今日上报、舌象、检查/体检虽然在 `_live_daily_context` 里，
   但语音提示词的 120 字上限让模型只能挑两条；综合问题也没有强制“必须引用舌象/检查/复测”。

## 3. 整改内容

### 3.1 新增 `service/care_time_context.py`（时段感知，纯标准库）

- `daypart()`：清晨/早上/上午/中午/下午/傍晚/晚上/夜间 + 问候语 + 当前可用建议窗口；
- `time_rules()` / `time_facts()`：注入所有问询 prompt 的「当前时间 + 硬规则」：
  - 建议必须落在当前时段；
  - 下午/晚上禁止建议“今早/今天早上/去公园慢走…”；
  - 用户上午已完成的活动只能写“您今天早上已经…”，不能当待办；
  - 晚上/夜间不安排户外活动；
- `sanitize_time_advice()`：模型输出兜底。只改“早于当前时段 + 动作动词 + 非过去时/非您已做”
  的片段，例如把 `今早吃完饭后去公园慢走…` 改成 `今天下午吃完饭后去公园慢走…`；
  过去叙述（“您今早去公园慢走了”）和起床习惯（“早上醒来先坐”）不动。
- Windows/精简容器没有 tzdata 时回退固定 `UTC+8`。

### 3.2 新增 `service/consultation_assessment.py`（个人知识库综合评估）

- `is_comprehensive_health_query()`：识别“综合/整体/全面/总体、我的身体状况、我现在身体情况如何、
  how is my overall health”等；排除单指标、第三方、建议类和“今天做了什么/吃了什么”。
- `collect_assessment_facts()`：并发汇总（单项失败降级，不整体失败）：
  - 成员档案（年龄/性别/体质/既往史/用药/过敏/BMI）；
  - 健康概览（评分/等级/风险级别/数据充分性）；
  - 最近检查/体检（日期、机构、风险等级、异常项名）；
  - 最新舌象（今天优先；舌色/舌形/苔/倾向/建议）；
  - 设备 7 天汇总（血压/睡眠/步数/心率/血氧）；
  - 今日上报（三餐/活动/不适/睡眠感受/心情）。
- `render_assessment()`：确定性专业回答，结构固定：
  总体判断 → 关键依据（≥2 条具体数值）→ 舌象/体质 → 最近检查风险 →
  当前时段可执行 2–3 条 → 复测/复查 → 边界。
  - 不展示评分扣分公式/封顶分数（只给“按风险情况下调”）；
  - 数字用阿拉伯数字；时间显示“今天 09:20 / 昨天 / 12-04”；
  - 数据不足时明确说“先补三样”，不编造。
- `render_brief_assessment()`：语音/设备短版（约 100–140 字），保持同一套个人事实。
- `build_assessment_context()`：给非中文/LLM 兜底的中文事实块 + 作答要求。
- 中文/英文确定性输出；其它语言返回空串，走 LLM（事实块仍注入）。

### 3.3 接入问询前置漏斗 `chat_preanswer_service.preanswer()`

顺序变为：安全 → **综合评估（个人知识库）** → 评分 → 用药 → 档案 → 待办 → 今日状态 →
舌象 → 单指标 → 本地 KB → 天气 → 日期 → LLM。

- 综合评估命中时 `query_type="health_assessment"`，不扣 AI 次数，但进入对话框历史；
- `brief=True` 供语音 `/turn*`、小智设备、Metalio Agent 使用；文字问询用完整版。

### 3.4 文字问询与语音彻底分开

- `voice_prompt_v3.py` 新增 `OUTPUT_FORMAT_TEXT` / `text_system_prompt()`：
  - 保留 V3 的身份/安全/边界/知识库流程；
  - 删除第 2 节（语音节拍）和第 3 节（6–18 字短句），追加文字输出协议
    （250–500 字、3–4 段、引用个人数据、时段规则、结尾边界）。
- `voice_controller.py`：
  - `/voice/turn/text-stream` 改用 `_text_consult_system_prompt()`，`VOICE_MODE_SUFFIX` 换
    `TEXT_MODE_SUFFIX`；Agent 分支同样注入文字提示词 + 个人实时上下文；
  - 文字完成事件改用 `_display_text()`（保留段落）而不是 `_spoken_text()`（换行压成逗号）；
  - 落库与 `done.reply` 用展示文本，并过 `sanitize_time_advice()`；
  - 语音 `/turn`、`/turn/stream` 保持 V3 语音提示词与短版综合评估。
- `chat_controller.py`（Web `/chat/generate`）同样改用文字提示词 + 个人上下文。
- `_live_daily_context()` 每条问询都注入当前时间与时段规则。

### 3.5 每日状态上下文补强 `daily_status_context.py`

- 意图识别纳入综合/整体/全面问题；
- 上下文新增：当前时间、最新舌象、最近检查/体检（日期+机构+风险+异常项）；
- 指令新增：建议必须符合当前时段；综合问题必须覆盖总体/数据/舌象/检查/当前时段/复测边界。

## 4. 验证

```powershell
$env:PYTHONPATH='D:\DSH\zhongyi\zhongyi-agentic\backend'
python _scratch\backend_fix\test_consultation_quality.py
```

结果：`Ran 20 tests ... OK`（2026-12-05 15:19）。

覆盖：

| 类别 | 断言 |
| --- | --- |
| 时段 | 05:00–04:59 九个边界；14:10 为下午；规则含“禁止建议” |
| 兜底改写 | 截图原句 `今早…去公园慢走` → `今天下午…`；过去叙述/起床习惯/上午时段不动 |
| 意图 | 7 个正例（含截图问句、英文）；8 个反例（血压、早餐、家人、运动、喝酒、待办、时间） |
| 完整回答 | 含评分/血压/睡眠/步数/舌色/虚湿困/体质/检查日期/异常项/“接下来可以这样安排”；不含扣分公式/空值 |
| 夜间 | 21:30 不再安排户外活动，血压复测移到“明天上午” |
| 短版 | ≤160 字，含评分与血压，不含今早建议 |
| 空数据 | 不编造数值，提示补数据，保留边界 |
| 英文 | Good afternoon + wellness guidance |
| 提示词 | 文字版无“交互协议/每段 6–18 字/JSON”；语音版仍保留“每段 6–18 字” |
| UTC | 设备 `latest_at` 为 UTC naive，`_short_time` 转本地后显示“今天 09:20” |
| 容器时区 | `local_now()` 固定 Asia/Shanghai；容器 UTC 15:12 不会被当成早上 |
| 小睡 | 0.4 小时睡眠写成“像是午间小睡，夜间睡眠还缺完整记录”，不当作夜间睡眠不足 |
| 体质字段 | 长段分析（“对话中的中医体质分析多指向…”）只取最前面的证型短语 |

确定性样例（14:10，虚构档案）：

```text
下午好，黄磊。我先按您的健康档案和最近记录，给您做一次整体梳理。

总体来看，您当前综合健康评分 72 分（良好）。检查里有需要复查的项目，评分已按风险情况下调。

从最近记录看，血压 119/86（今天 09:20），收缩压正常，舒张压 86 处于正常高值，先继续观察；
最近一次睡眠 5.2 小时（今天 05:02），偏少，您反馈睡得不好；近 7 天日均 4200 步，活动量中等偏少。

舌象方面，今天记录显示舌色偏淡、舌形偏胖、苔白腻，倾向虚湿困、阴虚夹湿、肝郁脾虚；
记录里的建议是「少食生冷油腻，规律作息」。舌象只作日常康养参考，不替代医生面诊。
档案体质为「痰湿质」，日常以平和调理为主。

检查方面，最近一次记录是 2026-06-28 和睦医院，中风险；尿酸、甘油三酯需要重点看。
建议按报告上的复查时间到相应专科复核，带上原始报告。

接下来可以这样安排：下午安静坐 5 分钟后复测一次血压，记下来；下午别靠浓茶咖啡硬撑，
午休 20–30 分钟；今晚比平时早 30 分钟上床；另外，今天饮食清淡，少辛辣、油腻和甜食，温水少量多次。

复测与复查方面，血压早晚各测一次、连续记 3 天，仍偏高就到心内科或全科看看；
睡眠一周仍少于 6 小时或白天很困，建议到睡眠门诊评估。

以上是康养参考，不替代医生面诊；用药和诊断请以医生意见为准。
```

语音短版：

```text
下午好。综合评分 72 分（良好）。血压 119/86；睡眠 5.2 小时；舌象倾向虚湿困、阴虚夹湿。
下午安静坐 5 分钟后复测一次血压，记下来。以上是康养参考，不替代医生面诊。
```

## 5. 部署与回滚

- 改动文件（相对 `zhongyi-agentic/backend/app/src/`）：
  - 新增 `service/care_time_context.py`、`service/consultation_assessment.py`；
  - 修改 `service/chat_preanswer_service.py`、`service/daily_status_context.py`、
    `service/voice_prompt_v3.py`、`controller/voice_controller.py`、
    `controller/chat_controller.py`、`controller/agent_controller.py`、
    `service/xiaozhi_gateway.py`、`service/xiaozhi_mcp.py`。
- 部署命令（需要用户提供 `DEPLOY_PASS`，不落盘）：

```powershell
$env:DEPLOY_PASS='<服务器密码>'
python _scratch\deploy_backend_fix.py --files `
  service/care_time_context.py service/consultation_assessment.py `
  service/chat_preanswer_service.py service/daily_status_context.py `
  service/voice_prompt_v3.py controller/voice_controller.py `
  controller/chat_controller.py controller/agent_controller.py `
  service/xiaozhi_gateway.py service/xiaozhi_mcp.py
```

- 该脚本会先备份到 `/opt/zhongyi-agentic/backend/_backup_<时间戳>/`，然后 `docker compose build backend`
  + `up -d`，最后健康/plans 冒烟；失败时按备份目录回滚并重建。
- **本次状态（2026-12-05 15:22）**：已部署生产并通过容器内真实账号验证。
  - 重建 3 次（15:08 首批 10 个文件；15:13 修正容器 UTC 时段；15:18 修正小睡/体质字段）；
  - 最终容器文件哈希：`consultation_assessment.py` = `1331425758aab88a1a23f39f232d932a6b9511bb96046b6a837116c95d05c025`；
  - 验证结果：`QUERY_TYPE=health_assessment`、`LEN=565`、`HAS_AFTERNOON=True`、`HAS_MORNING_ADVICE=False`；
    语音短版 `BRIEF_LEN=91`、`BRIEF_TYPE=health_assessment`；
  - 生产回答以“下午好，黄磊。”开头，引用评分 58、血压 117/85（今天 15:12）、睡眠 0.4 小时（小睡）、
    舌象（脾虚湿困/阴虚夹湿/肝郁脾虚）、体质「脾虚湿困」、最近检查 2026-11-30，
    安排为“下午复测血压 / 今晚按平时时间上床 / 傍晚走 15–20 分钟”，不再出现“今早去公园慢走”。
  - 部署过程中重建启动期 `plans` 短暂 502，约 60–90 秒后恢复 200；属正常重建窗口。
  - 回滚备份：`/opt/zhongyi-agentic/backend/_backup_20261205-150804`、`_backup_20261205-151326`、
    `_backup_20261205-151818`。

## 6. 后续（本轮未做）

- 生产部署后，用真实账号在 14:00–15:00 问一次“我现在身体综合情况如何”，
  预期：`query_type=health_assessment`，回答含舌象/检查/当前时段安排，不再出现“今早去…”。
- 多语言：目前综合评估确定性输出 zh/en；th/vi/id/ms/fil/km/lo/my 走
  「事实块 + LLM」，仍需 10 语言真机/网页抽查。
- 语音 TTS 时长：完整版约 500–600 字，文字问询也走 TTS；如用户觉得播报过长，
  后续可在文字气泡内区分“显示完整版 / 语音只播摘要”（需客户端配合）。

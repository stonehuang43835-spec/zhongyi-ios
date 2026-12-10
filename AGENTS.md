# 灵动康养云 · 工作区约定（D:\DSH\zhongyi）

## ⚠️ 头等强制规则：穿戴同步与 AI 栏目（2026-12-02 用户指定，P0，最高优先级）

- **所有任何设备/穿戴（IZ18、C16、玉成 YC、其它已接入型号）都必须每 5 分钟同步一次数据到前端**。
  前端页面/内存缓存（`WearableLatest`、首页、档案页、健康状态页）展示的数据不得超过 5 分钟；
  不得用 10 分钟缓存把用户挡在旧数据上。
- **所有设备数据必须每 10 分钟保存一次到本地数据表（`LocalDataDb`）**。
  前端 5 分钟刷新与数据表 10 分钟落库必须解耦：`HomeFragment.saveHomeSnapshot` 只更新前端快照，
  数据表写入按 10 分钟窗口节流；`DataPrefetcher.maybePersistEvery10Min` 必须 force 绕过 slot 预取节流，
  保证每 10 分钟真正执行一次落库（日志 `db snapshot saved`）。
- **所有 AI 分析的栏目都必须按 2 小时时段、在边界前 1 分钟后台自动预取，到点自动展示最新**：
  康养准则、AI 今日行动、首页问候、健康概览、健康概览 AI 解读、今日方案（以及后续新增的任何 AI 栏目）。
  统一入口 `AiSlotPrefetcher` + `AiSlotCache`；页面读取时用 `AiSlotCache.isCurrentSlot` 判断，
  当前时段已有预取快照就直接展示，**不得再用 10 分钟新鲜度重复触发 AI 分析**。
- 首页 `guidanceTicker` 每 15 秒检查 2 小时 slot，跨边界自动重新渲染 AI 卡片；健康状态/档案页打开时
  按时段读取预取快照。
- 设备选择：`RingDeviceRestore` 按 `last_metric_at` 选账号下最近活跃设备；本地设备超过 30 分钟无新指标、
  另一台 10 分钟内有新指标时自动切换（黄磊 IZ18/旧 C16 并存场景），切换后立即用新 MAC 同步。
- **AI 问询必须每轮注入今日真实上下文**：用户主动上报的具体三餐（不是“已记录 N 餐”）、睡眠感受、
  设备最新心率/血压/血氧/最近睡眠（`build_live_daily_context`）；直连 `/voice/turn*`、`/companion/stream`、
  `/chat/generate` 和 Agent `chat_servcie` 四条链路都要注入。问“历史心率/趋势图”时客户端必须在问询气泡内渲染真实折线图，
  不得只回答“看不到/不知道”。
- 违反上述任何一条视为 **P0**，必须从代码级修复并给出日志/截图证据；不得只在文档里写“已排期”。

## ⚠️ 问题登记册与发布前防回归（P0，所有会话必读）

- **单一事实来源**：`docs/ISSUE_REGISTER.json` + `docs/ISSUE_REGISTER.md`。反复出现的问题（睡眠午睡被写成昨夜、44 小时、`[[p=400]]`、问询不落库等）先查登记册，禁止每次重新发明修法。
- 任何修复必须更新登记册（ID/现象/根因/修复/回归证据/状态），并运行 `_scratch/release_gate_known_issues.py`，看到 `ISSUE_REGISTRY_GATE PASS`。
- `_scratch/publish_next.py --execute` 已内置该门禁；门禁失败必须中止发布，不得用 `--allow-*` 绕过。
- 同一问题第二次出现且登记册没有对应回归项，视为 P0 流程事故。

## ⚠️ 问询综合评估与时段规则（2026-12-05 用户强制指定，P0）

- **术语必须分清（2026-12-05 用户纠正，P0）**：
  - **康养知识库** = 程序内置的专业医学、护理、康复、营养等通用知识库（原“本程序知识库/公共知识库”，KB v2）；
  - **个人知识库** = 用户自己上传/维护的私有知识库（私有 RAG-Wiki，只自己可见）；
  - **个人健康档案 / 记录** = 当前成员的健康档案、历史记录、最新检查单/体检表、舌象、今日上报、穿戴数据；
    “个人知识库”与“个人健康档案/记录”不得混用；
  - **大模型** = API 服务商提供的模型；ESP 设备语音时优先使用小智大模型。
- **含“分析”强制对话框模式（2026-12-07 用户指定，P0）**：用户问题含“分析”（“不分析/不用分析/不需要分析/
  无需分析/别分析/不要分析”等否定除外），**一律走对话框模式**：康养知识库 + 大模型 + 个人知识库，
  不得直接按数据/记录/本地知识库短答；ESP/手机语音同样先问“简短还是详细”再生成。
- **查询顺序**：
  - 纯个人事实/数据查询（我的血压、我11月29日吃了什么、舌象记录）先查个人档案/记录；
  - 健康分析/症状解释/知识问答：先查**内置公共知识库**，再结合个人档案/记录，最后才由大模型综合；
  - 不得用模型常识替代公共知识库，也不得用公共知识库替代个人记录。
- **综合/整体/全面类问题**（“我现在身体综合情况如何 / 我的身体状况 / 整体评估”等）必须走
  `service/consultation_assessment.py` 的确定性个性化评估：总体判断 + ≥2 条具体数据 +
  舌象/体质 + 最近检查风险 + 当前时段 2–3 条 + 复测复查 + 边界。不得只回血压和睡眠两句。
- **所有回答必须带当前时间与时段规则**（`service/care_time_context.py`）：现在是下午/傍晚/晚上，
  禁止建议“今早/今天早上/去公园慢走…”；用户上午已完成的活动只能写“您今天早上已经…”，
  不得当成现在的待办。模型输出用 `sanitize_time_advice()` 兜底。
- **文字问询不得复用语音提示词**：文字通道用 `voice_prompt_v3.text_system_prompt()`
  （250–500 字、分段、引用个人数据），语音通道才用 `stream_system_prompt()`（2–4 句/120 字）。
  `/voice/turn/text-stream`、`/chat/generate` 与语音 `/turn*` 必须分开注入。
- **短版/完整版**：语音/设备用 `comprehensive_assessment_answer(..., brief=True)`（约 100–140 字）；
  文字问询用完整版。
- **睡眠口径（2026-12-05，P0）**：任何问询/综合评估必须区分“昨晚整夜睡眠”和“今天午睡/小睡”；
  `sleep.latest_at` 是醒来时间（UTC 裸时间），不能把最新一条 0.4 小时午睡说成整夜睡眠，也不能把午睡与整夜相加。
  使用 `service/sleep_insight.py::summarize()` 查 36 小时明细分类；只有整夜睡眠 <6 小时才提示睡眠不足；
  只有午睡时明确说“昨晚整夜睡眠还没有完整记录，不能把午睡当成整夜睡眠”。
  语音 `/companion/stream`、`/voice/turn*`、文字问询、LLM 上下文、每日汇总必须同口径。
- **回归门禁**：改问询链路必须跑
  `python _scratch/backend_fix/test_consultation_quality.py`（时段/意图/渲染/截图原句/提示词 20 项），
  并核对“下午问综合情况不再出现今早建议、回答含舌象/检查/复测”。
- 违反任一条视为 **P0**，必须代码级修复并留测试证据；不得只改提示词或只写文档。
- 2026-12-05 已部署生产并验证：`QUERY_TYPE=health_assessment`、565 字、下午问候、无“今早去”建议；
  语音短版 91 字。改动问询链路后必须重新做这项生产验证。
- **ESP/小智 MCP 语音短答（2026-12-05，P0）**：`xiaozhi_mcp._answer` 与 `xiaozhi_gateway` 的
  短答模型必须 `max_tokens>=600` 且 `extra_body={"thinking":{"type":"disabled"}}`；
  `deepseek-v4-flash` 是推理模型，320 tokens 会被 reasoning 吃光、content 为空、最后播“没查到”。
  症状问句跳过 `preanswer` 与向量 KB，空答走 `symptom_consult_service.build_symptom_answer()`，
  禁止恢复“我这边暂时没查到”。`start_xiaozhi_mcp()` 必须保留 `_warm_answer_stack()` 预热，
  否则冷进程首问会多 10–15s。详见 `docs/esp-mcp-symptom-timeout-2026-12-05.md`。

## 穿戴设备同步与睡眠总规则（2026-12-04，1.5.433 起）

- **硬件能力禁止屏蔽（2026-12-05，1.5.438）**：型号 profile 只能作为兜底，不能把设备真实支持的功能隐藏。
  IZ18 的 ECG 已在前后端 profile 恢复为 true，首页「更多」固定显示「心电图 · 可测量」；不再用 `ecgNativeAvailable`
  作为入口显隐条件，native 加载失败由 `EcgMeasureActivity` 明确报错。禁止为了“避免报错”隐藏 ECG/体温/血压/HRV/压力等原有能力；
  只有设备能力位/固件明确 `UNSUPPORT` 的项才隐藏（IZ18 体温即属此类）。
- **设备归属禁止张冠李戴（2026-12-05，1.5.441）**：用户可见页面禁止写死 YC121/IZ18/C16 等型号；
  只能用“可穿戴设备”或当前登录账号/当前成员的 active 设备名。设备数据必须走
  “账号 → 成员 → `GET /devices?status=active`”链路，不得用本地旧缓存冒充。只有显式硬件探针页可指定 MAC。
  黄磊账号 active 设备为 IZ18，不是 YC121；修复证据见 `docs/device-ownership-audit-2026-12-05.md`。
- **前端 5 分钟**：`RingAutoSync` 新鲜度/最小间隔 5min；首页 5 分钟轮询执行 `syncNow` 强制重试；`WearableLatest` 缓存 5min。
- **数据表 10 分钟**：`LocalDataDb` 由 `HomeFragment.saveHomeSnapshot` 与 `DataPrefetcher` 各按 10min 窗口写入；日志 `db snapshot skipped ... remaining` 是节流，不是丢失，只有 `db snapshot saved` 才是写入。
- **睡眠三天全读**：`readSleepDataSingleDay(..., day=0/1/2, watchDataDay=3)`；单天多段（夜间/午睡）全部参与选择；顺序=日期新→醒来时间新→同时间更长；`allSleepTime<=0` 不上报。
- **设备校时**：连接/密码校验成功后 `RingAutoSync.syncDeviceTime()` 把手机时间写入设备再读；手动玉成/Veepoo 连接页同样调用。设备日期落后一天会把今天午睡记成昨天，必须靠校时修，不能改写历史数据。
- **午睡显示**：`sleep` 的 `latest_at` 是醒来时间（UTC 裸时间），`SleepInsight` 按本地时间分类；`summary?days=1` 超过 24h 会剔除睡眠，客户端必须用 `WearableLatest` 回退，不得直接显示 `--` 就认定无数据。
- **连接失败**：`RingAutoSync` 的 `code=-1` 是 BLE 连接失败并进入退避，不是定时器丢失；需检查戒指是否被另一台手机/App 占用、距离/蓝牙状态。
- 完整规则、真机日志证据与排查命令见 `docs/wearable-sync-rules-2026-12-04.md`。

## HarmonyOS 后台语音唤醒（1.2.46 起，必读）

- `WakeWordService.ets`：Core Speech Kit 长时识别（online/long）+ `backgroundTaskManager` 持续任务（`AUDIO_RECORDING`）；
  命中用户自定义唤醒词后暂停监听、`PendingNav.page='realtimeVoice'`、`startAbility` 拉起 EntryAbility，
  Index `consumePendingNav` 直接 `startRealtimeVoice()`。
- `module.json5` 必须有 `backgroundModes: ["dataTransfer","audioRecording"]`；`MICROPHONE` 的 `usedScene.when` 用 `always`。
- 唤醒开关在「定义唤醒词」页（`wake_phrases.enabled`，默认开）；实时语音/按住说话期间 `WakeWordService.pause()`，
  结束 `resume()`，避免抢麦克风；识别结束/错误自动重启并 8 秒冷却。
- 1.2.46 已在线发布（HAP `D926BA81…2791`）；**鸿蒙真机未连接（hdc 空），运行时未验证**，不得写成已验证。
- 鸿蒙仍未补齐：天气穿衣卡、问询内嵌心率折线图、全 AI 栏目 2 小时预取、Android 式 10 分钟 LocalDataDb 落库。
- 详见 `docs/harmony-wakeword-2026-12-02.md`。

## 所有对话框回答规则（2026-12-03，P0）

- **语音体验（1.5.420 起）**：句子里只要包含“小安”就唤醒，先回应“我在”；数据/天气/日期直接短答且不写对话历史；
  康养知识库/大模型问答最多播 3 句、先答后问；TTS 全程 barge-in；结束语（退下/本轮结束/不说了/安静）立即停播并只告别一次。
- **垫句/等待提示（2026-12-04 用户指定）**：唤醒时只说一次“我在”，**不得每轮重复“我在听/我在”**；
  需要知识库或大模型时统一“我先思考下，请稍等”，只说一次；不再使用“嗯，我在听”
  “我正在咨询AI康养师/大师”。后端 `xiaozhi_gateway.py` 已移除每轮垫句，Android `ve_thinking*` 11 语言已同步。
- **Qwen 优先（1.5.424 起，手机端）**：开放式康养语音优先 Qwen Live；只有 Qwen 握手/能力不足才回退腾讯 TTS。
  **ESP 端例外（2026-12-09 用户修正）：官方 MCP 是 ESP 主线，Qwen 次之，腾讯 TTS 最后兜底。**
  数据/天气/日期/记录/结束语仍走确定性后端或腾讯，不让 Qwen 猜数据；Qwen 轮次以 `channel=voice_qwen` 落库。
- **所有问询入口**（Android `ChatFragment`、Harmony `chatTurn`、iOS `ChatService`、Web `chat.ts`、语音 `/voice/turn*`、实时 `/companion/stream`）必须复用
  `backend/app/src/service/chat_preanswer_service.py`：安全 → 真实数据 → 本地知识库 → 日期/时间 → LLM。
- **全局实时上下文（1.5.426 起）**：所有康养问答必须注入今日上报、舌象、最近检查/体检、档案文档、
  每日健康档案、穿戴数据和按问题检索的知识库；不得只凭模型常识回答，也不得说“看不到”已存在的数据。
- **语音播报开关（1.5.430 起）**：所有语音播放页右上角有「语音播报」开关；60 岁及以上默认开、60 岁以下默认关，
  手动选择持久化。**只控制问候/提醒/资讯等被动播报**；问话回答、实时 PCM、Qwen Live、LiveKit 交互语音始终可用，
  不得因该开关静音语音沟通。
- **语音路由锁定（1.5.434 起，P0）**：优先级固定为 结束语 → 天气/日期 → 数据查询 → 记录/提醒 → 健康知识/LLM → 未知澄清。
  数据查询（步数/睡眠/血压/心率等）必须直接走 `/voice/command` 并直接播，**不得出现“先思考一下”、不得回落 LLM**；
  明确“帮我记录…”必须直接确认（如“好的，已帮您记录并存档”），也不得播思考垫句。记录内容必须能兜底：
  活动时间段（“早上6-7点在玩手机” → 玩手机60分钟、06:00）和通用记录（record_note）不得落成“没听清”；
  用户省略“帮我记录”时客户端补前缀；活动句不得误存为食物，也不得播成“记录早餐”。
  **真实账号数据禁止清理/覆盖**：测试必须用测试账号；用户记录丢失时先从 `voice_utterances.transcript` 恢复，
  再重建当日汇总，不得重新问用户。`我早上吃什么了/早餐吃了什么/今天早上吃了什么` 必须走 `query_meal`，
  不能判 unknown/query_data。
  所有记录指令 1.2 秒未返回必须先播“稍等，我正在记录”，等垫句播完再播“好的，已帮您记录并存档”；
  快速返回不得多播垫句，保存失败不得谎称成功。
  查询含“多少/多久/怎么样/如何/什么”时不得被判成“记录”。只有健康知识/大模型回答才允许思考垫句（首句+5–6 秒后深思考，最多两次）。
  确定性短答（≤40 字）不启动 barge-in，避免无 AEC 设备把自己的 TTS 截断；播完必须回到会话聆听。
  用户省略疑问词的短查询（“我的血压/我的步数/我的心率/我的睡眠/今天体检”）也必须走真实数据查询，不能判 unknown/“没查到”；
  腹部症状（肚子胀/腹胀/放屁/排气/嗳气/反酸/腹痛等）必须走健康问题分支，先思考后知识库回答。
  唤醒后只对有意义内容回应；`这个/那个/嗯/啊/喂/听得到吗` 等 filler 必须静默；unknown 澄清一次会话最多一次，
  禁止空闲噪声连续播“没听清”。昨晚睡眠窗口为空时回退当前设备最近一次睡眠，不能谎报没有记录。
  改路由必须跑 `_scratch/voice_routing_regression.py`，发布门禁 `release_gate_voice.py` 已内置步数/昨晚睡眠/短查询/唤醒/记录/健康症状回归。
  详见 `docs/voice-routing-lock-2026-12-04.md`。
- **每日记录明细（1.5.436 起）**：健康档案「每日健康记录」必须有「查看今日明细」和每天「查看明细/收起明细」，
  展开 `details.sections`（饮食/运动/睡眠/病情/用药/检查/档案/穿戴/问询）；今日上报必须按手机本地日期查询，
  不能因服务器 UTC 跨日显示昨天；今天明细入口在首页「今日情况上报」。
- 本地命中不扣 AI 次数、不调用 LLM；带图片/舌象也必须先过安全闸门，不能漏急症。
- 文字对话框的 LLM 轮次同样注入 V3 人格 + 今日真实上下文（`/chat/generate` 已在代码里接）。
- 客户端只能做“本地确定性”补充：Android 天气用 `HomeWeather.voiceSummary`（与首页同源）、日期/时间规则回答；
  不得在客户端另写数据/知识库/用药规则，避免各端口径漂移。
- 规则全文见 `docs/voice-communication-master-2026-12-05.md`（跨会话单一事实来源；旧规则文档与之冲突时以 master 为准）；改任何问询入口必须回归“急症/自伤/用药/心率/睡眠/天气/日期/知识库/开放问答”。

## 会话实时落库与每日汇总（2026-12-03，P0）

- **只记录需要康养对话的轮次**：知识库直答、大模型/Agent、医疗安全、用药咨询、健康兜底进入
  `conversations`/`messages`；穿戴数据查询、天气、日期/时间、提醒/指令、澄清语**不进入对话框历史**。
- 本地直答（天气/日期/时间）不得再调用 `/api/v1/voice/record-turn` 或前端记录器；只显示/播报，不写会话。
- 每日 23:50 `daily_health_archive_task` 遍历 active 成员，把上报/穿戴/问询汇总为
  `health_events.daily_summary`；即使当天没主动上报也要生成。
- 每日汇总必须覆盖：吃（三餐/加餐）、运动/活动、睡眠、病情/症状/心情/备注、用药/康养、
  当天检查（含异常项）、档案文档、健康事件、康养问询、穿戴数据；结构化存 `details.sections`。
- **每日边界（2026-12-05 起）**：只收目标日本地 00:00–24:00 内容；任务到期提醒
  （`reminder/task_due`）、可穿戴原始同步、语音记录等已在别处展示的事件不得重复进
  `condition_events`；康养问询过滤 TTS 回音/闲聊且最多 6 条；历史穿戴数据必须按目标日范围取数，
  不能用当前最近 1 天冒充历史某天。重建历史汇总后需核对 API 的 `sections` 不含旧任务。
- 查询入口：Android「我的 → 历史健康档案（或 档案 → 查看完整档案）→ 每日健康记录」；Web「健康档案 → 时间线」。
  接口 `/api/v1/records/members/{id}/timeline?event_type=daily_summary`；今天记录要等 23:50 任务后出现。
- 改完后端必须同时重建 backend + worker/beat；只重启 backend 不会执行每日任务。
- 详见 `docs/conversation-persistence-daily-archive-2026-12-03.md`。

## 语音唤醒锁定（Android 1.5.385 起，必读）

- **语音“结束/退下/停止”只能结束本轮会话，绝不允许 `setEnabled(false)`/`stopSelf` 关闭常驻唤醒**；
  关闭唤醒只允许通知栏/设置页明确操作，否则用户随口一句“结束”后再也喊不应。
- `WakeWordService.applyWakeLockPolicy()` 策略版本 2：升级后一次性清除旧版语音停止留下的 `user_stopped`；
  `ensureStarted`/`resumeIfEnabled`/BootReceiver/WakeRestartReceiver 都先应用策略。
- 常驻唤醒 ASR 必须主动刷新 token：`CloudVoice.transcribe` 请求前检查 JWT exp（提前 2 分钟），
  401/403 刷新后重试一次；不能拿旧 token 一直空转。
- 唤醒 ASR 超时：等待 12s、connect 6s、read 10s；单片失败继续，不得停止服务。
- 1.5.385/419 已发布（APK SHA `C30C6251…FFEE`）；**真机 adb 未识别（USB 调试未开/未授权），运行时未验证**，
  语音门禁未执行；详见 `docs/android-wake-lock-2026-12-02.md`。

## Metalio Claw4 小智固件（2026-12-04 起，必读）

- 工程在 `_scratch/MetalioClaw4`（CloudZao/MetalioClaw4 主线，ESP32-P4，720×720，COM4 真机 MAC `80:f1:b2:d2:ec:a7`）；
  OTA/WS 已指向 `tend.ldityun.com` 生产网关。
- **ESP 规范规则总表**：`docs/esp-device-rules-2026-12-09.md`（开机/网络/唤醒/A-B-C/语气/安全/烧录/验收/问题状态，先读这份）。
- **官方 MCP 主线（2026-12-09，用户强制）**：ESP 唤醒后的语音沟通优先走小智官方 MCP；Qwen Live 次之，腾讯 TTS 最后兜底。
  本地 WakeNet/网关 `detect` 只负责叫醒，叫醒后交给官方 MCP；不能默认绕开官方 MCP 走 Qwen/腾讯，官方 MCP 故障才允许显式降级并记录。
- 构建环境：`IDF_PATH=C:\idf5\esp-idf-v5.5.4`、`IDF_TOOLS_PATH=C:\Espressif`、`ESP_IDF_VERSION=5.5`；
  `ninja.exe` 在 `C:\Espressif\python_env\idf5.5_py3.12_env\Scripts`，`cmake` 在 `C:\Espressif\tools\cmake\3.30.2\bin`，
  `riscv32-esp-elf-gcc` 在 `C:\Espressif\tools\riscv32-esp-elf\esp-14.2.0_20260121\riscv32-esp-elf\bin`；PATH 里默认都没有。
- 构建 `python C:\idf5\esp-idf-v5.5.4\tools\idf.py -DCMAKE_NINJA_FORCE_RESPONSE_FILE=1 build`；只写 app 分区
  `python -m esptool --chip esp32p4 -p COM4 -b 921600 write_flash 0x200000 build/xiaozhi.bin`（约 8.3MB/45s）。
- `idf.py monitor` 在 GBK 控制台会 UnicodeEncodeError；抓日志用 `_scratch/claw4_capture.py`（DTR/RTS 不拉高，带重连）。
- **唤醒后无声/自动待命（2026-12-09，P0，已反复约 10 次）**：禁止只看唤醒灯/提示音判定通过；
  先跑 `python _scratch/care_segments/esp_voice_preflight.py`（TTS 200 + 音频字节 > 阈值；它只证明串口+TTS 服务，**不证明设备 WS/播放**），
  再抓 COM4 日志核对 `wake → stt final → tts sentence_start → 首个二进制音频帧 → tts stop`；
  没有首个音频帧或用户没听到声音，一律按失败记录。问题登记 `ESP-003`，详见 `docs/esp-wake-no-audio-2026-12-09.md`。
- **开机联网/出厂页（2026-12-09 已修，勿回退）**：Metalio 板 `DualNetworkBoard` 默认网络类型必须是 **0（WiFi）**；
  设回 1 会重启后不自动联网，必须进设置-网络点一下。`LVAdapterDisplay::SetupUI()` 不得恢复 2 秒后加载出厂
  `HomeScreen` 的定时器，否则会覆盖 `CareRingScreen`，唤醒进入出厂聊天页。详见 `docs/esp-boot-fix-2026-12-09.md`。
- **开机不得自动开 listening（2026-12-09，P0）**：`Application::Start()` 不得再 `Schedule(OnVoiceActivityDetected())`；
  否则开机即关闭本地 WakeNet，服务端 gate ASR 收不到“小安”，表现为难唤醒、唤醒后回聆听且无 TTS。
  已改为只 `SetVoiceUiDesired(true)`，由 WakeNet 或首次 VAD 触发；问题登记 `ESP-007`。
- **切 LVGL 必须 `esp_lv_adapter_lock`**：`LVAdapterDisplay::Lock()` 是空实现，`DisplayLockGuard` 不互斥；
  从主事件循环直接 `lv_screen_load` 会卡死 + task_wdt（已修 `application.cc`）。
- 设备绑定页 `DeviceBindingScreen` 已实现：开机未绑定引导、系统信息入口、6 位配对码键盘、已绑定家庭/模式/成员；
  详见 `docs/metalio-device-binding-2026-12-04.md`。
- Android 端「生成配对码」页已完成并本地 adb 安装验证（`我的 → 设备与数据同步 → 小智语音设备`，
  `XiaozhiBindActivity`，9 语言 i18n）；尚未用该码在设备键盘上做联合绑定验收。**仅本地安装，未发布。**
- 家庭语音成员选择后端已完成并**部署生产**（2026-12-04，`xiaozhi_member.py` + `xiaozhi_gateway.py`）：
  “我是李芳/换成妈妈”解析、成员写回 `xiaozhi_devices.member_id` + `device_bindings.default_member_id`、
  统一 `chat_preanswer_service` 安全/数据前置、今日上下文注入；19/19 单测通过。
  生产已用设备 token 模拟完整 WS 验证（ASR `我是李芳` → TTS `好，现在按李芳来说。`、`preanswer type=data_local`、切回王小明）；
  **真人对着 Metalio 设备说话尚未验证**（PC 扬声器播放未能可靠触发，设备现场会拾取环境人声），需人工对设备说一次。
  声纹识别按用户 2026-12-04 决定**暂不做**。
- **灵动「康」主界面（2026-12-04 已烧录）**：`CareRingScreen`（圆形康 + 状态 + 设置 + A/B/C 模式）、
  灵动开机 Logo、`care_mode` 上行、VAD 静音/15s 收尾、答完复用同一 WS 聆听；源码与真机证据见
  `docs/metalio-care-ring-ui-2026-12-04.md`。当前唤醒模型仍是原厂「Hi 钛灵」，「小安」需后端 ASR 文本层实现。
- **烧录硬规则**：esptool 4.8.1 是 24 位地址，写 `0xf00000` 的 4MB resources 会回卷到 0x0 冲掉引导区，
  设备无限 WDT 复位；resources 已改到 **0xB00000**（`partitions/v1/32m_dual.csv`），任何 `write_flash`
  都要带 `--flash_size 32MB` 且地址+长度 < 0x1000000。只改代码时只写 0x200000。
- 语音/模型优先级（用户 2026-12-09 修正）：**1 官方 MCP（ESP 主线、优先、常用渠道）；2 Qwen Live；3 腾讯 TTS 兜底**。
  数据/天气/日期/记录/提醒仍走确定性后端，不让模型猜；官方 MCP 故障必须显式降级并记录，不能默认绕过主线。
  Metalio 设备继续用 xiaozhi token（OTA 下发）与我方后端，不接原厂问答。
- **Metalio 语音延迟/截断（2026-12-04 定位）**：6 秒首音来自串行 ASR→LLM→TTS；说几个字停
  来自无 AEC 的 VAD 自打断。已加唤醒 fast path（“小安”→不经过 LLM，直接“我在”）、删除每轮垫句、
  暂关 speaking 期 VAD barge-in、静音 0.7s + 200ms tick。原厂丝滑是实时语音模型 + AEC 的差距，
  下一步按优先级接 Qwen 实时；详见 `docs/metalio-voice-latency-2026-12-04.md`。
- **小智 token 链路（2026-12-04 已验证）**：token 只来自我方 OTA，不是固件/原厂预置：
  `POST /api/v1/xiaozhi/ota/ (mac)` → `ensure_device()` 首建/复用 `secrets.token_urlsafe(24)` →
  响应 `websocket.token` → 固件 `ota.cc` 写 NVS `websocket/token` → WS 用该 token 鉴权。
  实测 OTA token == 设备 NVS token == WS 会话设备；复现脚本 `_scratch/verify_xiaozhi_token.py`（打印 PASS）。
  详见 `docs/xiaozhi-token-flow-2026-12-04.md`。
- 真机当前绑定在测试账号 demo 的「我的家庭」（`0d3f8138…`，成员王小明 `2f0698bd…`，family 模式，2026-12-04 端到端绑定验证）；
  该家庭还有 32 个 `空历史成员-*` 测试数据，语音反问只列前 3 个名字；再次绑定会覆盖，设备端无解绑接口。

## 项目结构

- `hardware/android/`：原生 Android App（`com.lingdong.kangyang.voice`，Java + 少量 Kotlin，Gradle 工程）。
- `hardware/harmonyos/LingdongKangyang/`：HarmonyOS Next App（ArkTS，DevEco 构建）。
- `zhongyi-agentic/`：后端/Agent 服务（PC 端 `_browser_test` 等验证脚本在根目录）。
- `docs/`：全部功能/联调/验收文档与截图；`docs/i18n-progress.md` 是按 Round 追加的变更日志。
- 根目录 `_scratch/`：临时脚本、真机截图、logcat、分析产物（可随时丢弃）。
- 根目录 `_build*.log`、`_release*.log`：历史构建日志。

## Android 构建/装真机（每次发版照做）

```powershell
$env:JAVA_HOME='D:\tools\jdk17'; $env:ANDROID_HOME='D:\tools\android-sdk'; $env:ANDROID_SDK_ROOT='D:\tools\android-sdk'
Set-Location hardware\android
D:\tools\gradle-8.2.1\bin\gradle.bat assembleDebug --console=plain
# 输出：hardware\android\app\build\outputs\apk\debug\app-debug.apk
```

- JDK17 在 `D:\tools\jdk17`，Android SDK 34 在 `D:\tools\android-sdk`（平台 android-34、build-tools 34.0.0），Gradle 8.2.1 在 `D:\tools\gradle-8.2.1`；PATH 里默认没有。
- 冷构建约 2 分钟，增量 5–10 秒。
- ADB：`D:\tools\android-sdk\platform-tools\adb.exe`；真机 serial `R5CY92FPJMR`（Samsung SM-S9280 / S24 Ultra / Android 16）；另有 `emulator-5554` 模拟器，不要测串。
- 每次发版必须 bump `hardware/android/app/build.gradle` 的 `versionCode`/`versionName`，并在 `docs/i18n-progress.md` 追加 `## Round N：…` 记录改了什么 + 版本号 + 截图路径。

## 戒指（IZ18）联调约定

- 设备：Veepoo/HBandSDK 方案，广播名 `IZ18 · Veepoo`，真实地址 `EA:53:FE:52:50:28`；不要走系统蓝牙配对，直接 SDK 扫描/连接。
- 页面入口：「我的 → 玉成戒指」，或启动后弹框「连接康养戒指 → 搜索并连接」（`auto_scan`）。
- 日志 tag：`YuchengRing`（我们的连接/密码流程）、`vepo-bluetooth`（Veepoo 底层）、崩溃看 `adb logcat -b crash`。
- 密码默认 `0000`；成功标志 = `onPwdDataChange` 里 `PwdData.mStatus=CHECK_AND_TIME_SUCCESS`，UI 变「玉成戒指已连接（Veepoo）」。
- 连接成功/密码校验成功后**不要并发发指令**，厂商要求等初始化完成再读数据。
- mcumgr 兼容桩在 `hardware/android/app/src/main/java/io/runtime/mcumgr/`（vpprotocol AAR 会 `implements` 这些类型，种类/签名必须与字节码一致）；升级 `app/libs/vpbluetooth*`/`vpprotocol*` 后必须重跑
  `python _scratch\sdk_analysis\verify_stub_apk.py <app-debug.apk>`（PASS 才算通过）。
- 真机证据与复现命令见 `docs/android-iz18-real-device-verify.md`；参数/映射见 `docs/ring-iz18-integration.md`。

## 其他已踩过的坑

- Veepoo AAR 的 `com.veepoo.protocol.nordic.McuMgrOtaManager.init` 在**每次 BLE 连接回调**里都会执行，即使不升级固件，所以 mcumgr 桩必须常驻可用。
- `packagingOptions.jniLibs.useLegacyPackaging true` 必须保留，否则 Android 16 的 16KB 对齐警告会弹出（曾被用户当成闪退）。
- 标准 BLE 扫描结果列表不要在扫描期间重排序（会引起点击错行），扫描停止后一次性置顶 IZ18。

## IZ18 读数与后端上报（1.5.46 起）

- 读数走官方 v2 Demo 的 `readOriginDataSingleDay(writeResp, IOriginData3Listener, 0, 1, 3)`（今天，204 个 5 分钟包约 10s），
  串行顺序：readBattery → readSportStep → readSleepData(0) → readOriginDataSingleDay；密码校验完成后才发。
- 后端：生产 `https://tend.ldityun.com`；绑定=登录态 POST /api/v1/devices 拿 pairing_code → 免登录 POST /devices/pair 换
  ingest_token（只存本地 ring_device 预取）→ X-Device-Token 调 /devices/ingest；兜底 POST /devices/{id}/sync（Bearer）。
- metric_type 白名单 24 类；电量不在其中（本地展示）；睡眠单位 h；steps/active_energy/distance 后端按 sum，
  只能上报**当日增量**（本地记已上传基线），否则 summary 翻倍。
- 联调契约与实测：`_scratch/backend_devices_api.md`、`docs/android-iz18-real-device-verify.md` §7。

## 移动端 UI 约定（1.5.51 起）

- 所有原生页面用 `NativeUi` 组件（eyebrow/title/card/primaryButton/ghostButton/input/iconCircle/sectionTitle），
  不要再用裸 Button/EditText；页面背景 care_bg、卡片 bg_card、主色 care_purple。
- 首页信息架构：招呼 + 康养问询 hero + 快捷入口 + 「健康数据」卡（10 项常规指标，唯一展示位）+ 免责声明。
  健康分/AI 解读在独立「健康状态」页（HealthStatusActivity），首页不再重复；戒指入口统一在「我的 → 玉成戒指」。
- 玉成戒指页：底部 Sheet 式卡片（状态/连接/健康数据/附近设备），设备卡用 contentDescription 判定 IZ18 置顶。

## 移动端数据展示规范（1.5.52 起）

- 后端对象字段（如 `blood_pressure_latest`、`types`、`wearable`）**不能**直接 `JSONObject.optString()`，
  否则 UI 会显示整段 JSON；必须 `optJSONObject(...)` 后取 `value_text`/`value`。
- 血压展示统一：优先 `value_text`（如 `116/84`），缺失回退 systolic `value` + 单位。
- 改完数据展示后真机回归路径：首页健康数据卡 → 档案页指标卡（血压/睡眠/步数）→ 设备与数据页「最新血压」。

## 可穿戴数据同步与更新时间（1.5.53 起）

- 当前不是实时同步：只在「玉成戒指」页连接+密码校验后串行批量读数并上报；其余页面进入时拉取
  `/members/{id}/wearables/summary`（1.5.53 起 onResume 自动刷新）。
- 所有展示位必须带更新时间：`WearableFreshness.updatedLabel(...)`（解析后端 UTC 的
  `types[*].latest_at`/`blood_pressure_latest.at`，本地时区显示今天 HH:mm / 昨天 HH:mm / MM-dd HH:mm）。
- 数据口径：心率/血压/血氧/HRV 是最近一个 5 分钟记录点，不是"此刻实时值"；如需接近实时，用前台 30–60s
  轮询，真正秒级实时只在"测量/运动"页面保持 BLE 通知流。设计说明见 `docs/wearable-sync-model.md`。

## 指环数据准确性（1.5.54 起）

- 睡眠：`readSleepData` 第 3 参是 watchDataDay 不是 day；用 `readSleepDataSingleDay(write, listener, day, watchDataDay)`
  按 day=1(昨夜)→0→2 回退，`allSleepTime<=0` 视为无数据。
- 体温：origin 包 `getTemperature()` 在 IZ18 恒 0，必须回退 `readTemptureDataBySetting(..., new ReadOriginSetting(0,1,true,3))`。
- 压力/MET：`OriginData3.getPressure()` / `getMet()`，后端白名单支持 stress/met（0–100 / 0–25）。
- 有效值过滤：心率 30–210、血压 60–260/30–160 且高>低、血氧 1–100、体温 30–45、HRV 1–300、压力>0<=100、MET<=25；**IZ18 的 `getWear()` 恒为 0，不能作为过滤条件**（1.5.57 起已移除）。
- measured_at：设备时间与手机差 >2 天或 <2020 时用读取时刻，防时区/未校时导致时间错乱。
- 文案口径：戒指数据为光电估算，血压/血氧/HRV 仅作趋势参考，临床测量优先（首页网格下方 + 健康状态页均有提示）。

## 指环自动同步与一致性（1.5.55/1.5.56）

- 自动同步：`RingAutoSync.maybeSync()` 由 MainActivity.onResume 触发（2s 延迟），已配对且数据>10min 才连；
  戒指页 onResume 设 `setRingPageVisible(true)` 让路；成功后广播 `ACTION_RING_SYNCED`，首页/档案页刷新。
- 一致性：戒指页同步后用后端 `/wearables/summary` 展示"档案最新"；首页累计指标（steps/kcal/distance）用
  `/wearables/metrics?days=1` 明细按**本地日期**重算（后端 summary 是 UTC 天，跨零点会混入昨晚步数）。
- 睡眠：读取 deep/light/wake/quality；同日期 ±15min 内不重复上报；结构存 RingDeviceStore 供戒指页展示。
- 血压：origin BP 全天几乎不变（实测 116-117/84）= 设备周期估算；需要真实值用戒指页「静息测一次血压」
  （startDetectBP DETECT_MODEL_PUBLIC）；体温同理用「测一次体温」（startDetectTempture）。
- 真机验证：App 启动自动同步已实测入库；1.5.56 需真机重连后装包复测手动测量与体温。

## 指环真机实测结论（1.5.57 起）

- `OriginData3.getWear()` 在 IZ18 恒为 0（即使佩戴），不能作为过滤条件；只按数值范围过滤。
- origin 5 分钟包有压力(getPressure 6–20)与 MET(getMet 0.9–6.6)；已在读数中上报 stress/met。
- 体温：IZ18 能力 `getTemperatureFunction()=UNSUPPORT`，无体温数据是硬件限制；按钮提示不支持（不要假装有值）。
- 血压：origin 血压全天几乎不变（116–117/84）是设备周期估算；「静息测一次血压」用 startDetectBP 实测可出值并入库。
- 步数跨天：新的一天首次同步必须把基线归零、当日累计当增量上报；否则会丢 0 点到首次同步之间的步数。
- 自动同步：MainActivity.onResume → RingAutoSync.maybeSync（2s 延迟）；数据 5 分钟内新鲜跳过、5 分钟最小间隔、
  戒指页可见时让路；成功后广播 ACTION_RING_SYNCED 刷新首页/档案页。
- 在线更新发布：本机用 paramiko 脚本 `_scratch/deploy_updates.py`（SSH 用户 ubuntu，密码运行时从环境变量传，不落盘）
  上传 `zhongyi-agentic/updates/` 到服务器 `/opt/zhongyi-agentic/updates/`；nginx 只读挂载 `/downloads/`，替换文件即生效。

## 指标详情页（1.5.58 起）

- 首页 10 个指标卡各自可点：`MetricDetailActivity` + `EXTRA_METRIC`（heart_rate/blood_pressure/spo2/hrv/temperature/stress/sleep/steps/active_energy/distance）。
- 统一结构：大数值+更新时间+分级 → 日/周/月（days=1/7/30）→ `MetricChartView` → 统计 → 解读与建议 → 光电口径提示。
- 累计指标（steps/energy/distance）按本地日期聚合；血压分级用中国高血压指南诊室标准；睡眠结构取 RingDeviceStore。
- 新增页面必须按 NativeUi 风格实现并在 AndroidManifest 注册 exported=false。

## 指标详情页周/月总结（1.5.59 起）

- 详情页日/周/月切换后，周/月视图增加「本周总结/本月总结」卡与「天级对比」横向滑动列表。
- 汇总：平均、最高（日期）、最低（日期）、数据天数、较上一日；血压按日均 收缩/舒张，累计指标按本地日期聚合（缺日补 0）。
- 在线更新发布方法：`_scratch/deploy_updates.py`（SSH 用户 ubuntu，密码走 DEPLOY_PASS 环境变量）上传到服务器
  `/opt/zhongyi-agentic/updates/`；清单 versionCode 必须大于安装包。

## 指标详情页深度分析（1.5.60 起）

- `MetricAnalysis`：多维分析（数值+状态+参考范围）、个人 30 天基线/百分位、关键发现/改善建议/数据说明；参考来源写在页面底部。
- `HealthContext`：从 members/{id} 的 member（年龄/性别）+ profile（basic_info/past_history/medications/lifestyle/constitution）
  构建档案标签与个性化建议；MetricAnalysis.personalize() 按指标追加慢病/用药/BMI/体质相关提示。
- 睡眠结构补充入睡/醒来时间（SleepData.getSleepDown/getSleepUp → RingDeviceStore.sleepStructure.down/up）。
- 详情页新增「结合你的健康档案」卡（标签 chips + 个性化建议），档案加载完成后自动重渲染分析区。
- 在线更新发布：仍用 _scratch/deploy_updates.py（DEPLOY_PASS 环境变量），清单 versionCode 94。

## 指标详情页 AI 追问（1.5.61 起）

- 详情页「AI 深度解读这个指标」→ `MetricDetailActivity.openAiChat()` 组装 prompt（指标最新值/多维分析要点/关键发现/
  档案标签）→ `ChatFragment.setPendingPrompt()` → 跳 MainActivity tab=1 → ChatFragment.onResume 自动 sendQuick。
- 修改入口时注意：ChatFragment 每次切换 tab 会重建 View，pendingPrompt 用静态字段并在消费后清空，避免重复发送。

## 在线更新发布顺序（1.5.62 起）

- 发布必须"先上传 APK，最后更新 app-version.json"（_scratch/deploy_updates.py 已按此顺序），否则出现"新清单+旧 APK"导致客户端 SHA256 校验失败。
- UpdateManager 下载已加 Content-Length 校验 + 失败自动重试一次；错误提示含期望/实际哈希前缀。

## 血压个人校准（1.5.63 起）

- `BpCalibrationStore`（prefs `bp_calibration`）：存 sys/dia 偏移、参考值、戒指值、samples、at；
  confidenceLabel：未校准=低；1–2 次=中；≥3 次且 30 天内=较高；超 30 天=中。
- 校准只影响 App 展示/趋势/AI prompt，不改写后端原始 metric；「校准后估算」= 原始 + 偏移，并 clamp 到合理范围。
- 详情页「血压个人校准」卡：校准/重新校准/清除；校准信息进入 MetricAnalysis dims/findings 与 openAiChat prompt。
- 未实现的设备端私有模型写入（settingDetectBP/BPPMSetting）：需真机能力验证，勿在未验证情况下写设备。

## 血压校准全面应用（1.5.64 起）

- 应用位置：HomeFragment 血压卡、CareFragment 血压卡、MetricDetailActivity 主值/分级/趋势/统计、AI prompt；统一用 BpCalibrationStore.applyToText/calibratedSys/calibratedDia。
- 详情页保留原始戒指值（lastBpSys/lastBpDia）用于校准卡核对；校准卡展示最近对照与平均偏差。
- 校准只影响展示与解读，不改写后端 metric 与设备算法；设备端私有模型写入仍未启用。

## 在线更新加固（1.5.65 起）

- APK 使用版本化文件名（如 lingdong-kangyang-1.5.65.apk），清单 url 指向版本化文件；native 别名仅兼容旧清单。
- UpdateManager：下载 URL 带时间戳缓存绕过 + no-cache；最多重试 3 次；失败弹窗可「用浏览器下载」；日志 tag `AppUpdate`。
- 发布脚本 `_scratch/deploy2.py`：按 app-version.json 的 url 上传版本化 APK，再上传 native 别名，最后上传清单。

## 在线更新清单 URL 规范（1.5.66 起）

- `app-version.json` 的 `url` 必须写绝对路径 `/downloads/<文件>.apk`（或完整 http(s) URL）；**禁止裸文件名**，
  否则旧 resolveUrl 会拼到站点根路径、被 nginx 回落到 index.html（200 HTML）+ SHA 校验失败。
- `UpdateManager.resolveUrl` 现已对裸文件名自动补 `/downloads/`；下载后校验 PK 文件头与最小体积。
- 发布时用 `_scratch/deploy2.py`（按清单 url 上传版本化 APK → native 别名 → 清单）。

## 厂商 SDK Toast 规避（1.5.67 起）

- Veepoo SDK 在调用设备不支持的功能时会自己 Toast 英文 "This feature is not supported"（FunctionCheckUtil/VPOperateManager），
  App 无法拦截；必须在调用前用 RingCapabilities 能力位判断，不支持就不调用（如 IZ18 体温）。
- 已知不支持能力：IZ18 体温（getTemperatureFunction=UNSUPPORT）→ 禁止调用 readTemptureDataBySetting/startDetectTempture。

## 多语言同步规则（1.5.72 起，强制）

- 任何 UI 文案（中文）修改，必须同步更新全部 `res/values-*` 语言目录（values、values-en、fil、id、in、km、lo、ms、my、th、vi）
  的同一 string 资源；新增文案用 `app/src/main/res/values/ui_strings.xml` + 各语言同名资源。
- Java 里新增用户可见文案必须走 `getString(R.string.xxx)` 或 `UiTranslator.tr(...)`，禁止在代码里写死中文后再忘记翻译。
- 已知硬编码例外：部分早期页面仍有中文 setText（如 BP 校准卡、戒指页同步状态），后续改动时一并资源化。

## 健康评分口径（2026-11-28 起，后端 `service/score_guard.py`）

- 评分"风险优先、数据不足不虚高"：近 730 天有 high 风险检查报告/事件 → 封顶 **59**、标签「高风险优先处理」；
  中风险按份扣分（每份 -4，最多 -12）且封顶 79；无关键数据（报告/睡眠/活动/心率均无）→ ≤55「数据不足，待完善」；
  当日 <12:00 且无报告 → ≤79 且不得优秀/良好。
- `health-overview` 与 `archive` 共用同一规则；响应新增 `risk_cap/risk_evidence/score_insufficient/data_adequacy/tone`，
  旧字段 `score/score_label/score_delta_note` 保留；新增字段只增不删。
- 不要再用"记录条数/活跃度"加成抬分。

## 检查报告与医学解读口径（2026-11-28 起）

- 去重：`service/checkup_dedupe.py` 纯读层合并（不删 DB）；键=日期+归一机构+归一文本指纹；同日期同机构做相似度聚类，
  兼容完整版/截断版/OCR 差异；`is_ui_artifact` 隐藏或并入 App 界面截图派生伪记录（FAMILY RECORDS/返回家庭列表等标记）。
  合并组取最高风险 `analysis`，`item_analyses/risk_detail_items` union（同名保留高 risk/带 evidence）。创建路径做幂等复用。
- 解读"宁缺毋滥"：每个结构化项必须带 `evidence`（报告原文行/字段）且指标名与数值同源（禁止跨行/跨字段/表头串值）；
  科学计数法整体识别（`<3.00E+01` 不能解析成「血红蛋白 3 E」）；ASCII 别名整词边界（"HB" 不得命中 HBV-DNA）；
  元数据（时间/日期/编号/科室/年龄…）不得当指标；单位/生理范围不合理（如血钙 40 mmol/L）→ 降级「待核对」，不给医学含义/风险。
- 无法可靠解读时只展示原文 + "携带报告就医/复查"安全提示，不编造因果/诊断。

## 舌象历史（1.5.174 起）

- `/api/v1/tongue/analyze` 返回真实 `saved/record_id/save_error`（持久化失败不得谎称已保存）。
- `/api/v1/tongue/history` 返回真实 `total`+分页+可选 `member_id`；item 字段：`tongue_color/coating_color/syndrome_hints/analysis_summary/
  tongue_shape/coating_texture/analysis(完整)/suggestions/model_summary/member_id/analyzed_at/created_at`。
- `created_at` 为 **UTC naive** ISO；Android 端按 UTC→本地时区显示（否则"今早记录"会显示成昨天）。
- 历史条目不保存图片（`image_url=null`），详情用文字字段。

## 家庭角色（1.5.174 起）

- 家庭/成员接口补 `role: creator|member`、`is_creator`、`role_label`；前端显示「创建者/家庭成员」，不再用"默认成员"。
- 判定：`family.owner_account_id == member.account_id`（回退 relation=self 的唯一账号成员）。

## 戒指自动同步/自动血压（1.5.172 起，必读）

- `RingReader`：关键指令 write 失败立即 abort（不再空等 150s）；单步看门狗 battery/sport 15s、sleep 单日 20s、origin 停滞 30s、
  整会话 120s；abort 强制 onError，不上报半截指标；单会话守卫防并发。
- `RingAutoSync`：失败主动 `disconnectWatch`+`disconnectBle`+置未连接，下一轮重新连接；连续失败退避 2min/5min，成功清零；
  已连接时也应用 FRESH_MS（约 3 分钟一次），force 手动同步不受门控。
- `HealthMonitorService.tick` 顺序：`RingBpMonitor.measureIfDue()` 先于 `RingAutoSync.maybeSync()`（否则自动血压被饿死）；
  `RingBpMonitor` 每个 early-return 都有 skip 原因日志；10 分钟周期、90s 超时。
- 睡眠读取：`SLEEP_DAYS {0,1,2}` 全读，`pickSleep()` 先按睡眠日期、同日期再按醒来时间最新选段（设备日期/醒来时间不可解析时用日期+时分兜底，不再退化成当天 00:00）；
  `start_at`=睡眠日期+醒来时间（36h 内可信），避免落在 summary 24h 窗口外。

## 发布与部署工具（1.5.174 起）

- **部署 `service/chat_servcie.py` 时必须同时确认生产存在 `utils/chat_display.py`**（2026-12-02 事故：
  只传 chat_servcie 导致 `ModuleNotFoundError: app.src.utils.chat_display`，backend 崩溃、plans 502；
  补传该文件重建后恢复）。部署前先 `docker exec zhongyi-backend test -f /app/app/src/utils/chat_display.py`。
- **发布门禁 TTS 503 先查 token 是否过期**：`release_gate_voice.py` 用设备 `voice_robot_session.xml` 的 token；
  模拟器旧 token 过期时 TTS 返回 503（“服务暂时不可用”），不要误判为生产 TTS 故障。无有效登录态不能伪造 PASS；
  用户明确要求先上线时，记录“语音门禁未过 + 用户手机升级后实测语音”。
- Android/Harmony 在线发布：`_scratch/publish_next.py`（自动读 build.gradle 版本；复制 APK/HAP；更新 `zhongyi-agentic/updates/app-version.json`；
  changelog 读 `_scratch/changelog_current.txt`；`--execute` 上传，顺序 APK→native 别名→HAP→清单最后，远端 sha256 核对）。
- 后端修复部署：`_scratch/deploy_backend_fix.py --files <相对 backend/app/src 路径…>`（自动备份到 `/opt/zhongyi-agentic/backend/_backup_*`、
  sftp 上传、`docker compose -f docker-compose.full.yml -f docker-compose.prod.yml up -d --build backend`、健康/plans 冒烟）。
  注意后端代码是 build 进镜像的，改 .py 必须 **重建**，restart 不生效。
- 生产只读冒烟 `_scratch/backend_fix/prod_smoke.py`；只读 SQL `_scratch/backend_fix/run_sql_readonly.py`（仅 SELECT/WITH）。
- 部署密码只用 `DEPLOY_PASS` 环境变量，不落盘、不写文档。

## 全客户端/全语言/全语音同步（2026-11-28 起，强制）

- 任何用户可见改动（文案/展示字段/交互）必须**同一轮**同步全部客户端：Android（11 个 values 目录）、HarmonyOS（base+9 语言 string.json）、PC/Web（src/i18n/index.ts 10 语言），后端语音/播报文案（service/voice_i18n.py 10 语言）。
- 发版前必须**真实运行测试**并留证：Android（emulator/真机截图+断言）、Web（Playwright 生产）、后端（生产 API/容器内 service 层只读）、语音（10 语言 daily-brief/offline-pack/text-stream + TTS）；鸿蒙无设备/镜像不可下载时，必须写“运行时未验证”+阻塞证据+复测命令，禁止写已验证。
- 部署脚本：后端 _scratch/deploy_backend_fix.py；前端 _scratch/deploy_frontend.py（上传 frontend 源码→docker build frontend→up -d --force-recreate→健康检查）；发布 _scratch/publish_next.py --harmony-version … --harmony-code … --execute（清单最后上传）。

## 检查值同类案例对比（2026-11-28 用户强制需求）

- 后端 service/cohort_advice.py（新）：对每个 high/medium 异常项生成 population_comparison（同类人群/病例水平，循证克制、禁止编造百分比/统计）、trend_outlook（同类情况发展趋势）、control_guidance（如何控制/复查）、cohort_disclaimer（统一参考声明）、cohort_evidence（指南名，不伪造编号）；analysis 顶层 cohort_summary + cohort_disclaimer；正常 low 项不生成 summary。
- 客户端展示：Android RecordsCenterActivity.addCohortFields（11 语言标签 cohort_strings.xml）；Harmony riskDetailCard（10 语言 key c_cohort_*）；Web CheckupsPanel（10 语言 chk.cohort*）。字段缺失整段隐藏（向后兼容）。
- 文案边界：只做趋势科普与控制建议，不做诊断/用药指令；文本不得出现未定义具体百分比（回归断言覆盖）。
- 回归：_scratch/backend_fix/test_backend_fixes.py 67/67（时间相关用例已冻结时钟）；_scratch/cohort/report.md 18/18；三端 UI 由 cross-tester 真测。


## 语音功能发布强制门禁（2026-12-02 起，严禁绕过）

- 每次 Android 发布前必须运行 `_scratch/release_gate_voice.py` 并看到 **VOICE_GATE PASS**；该脚本会检查：
  - `WakeWordService` 是前台 microphone 服务、`wake_keepalive enabled=true/user_stopped=false`、RECORD_AUDIO appops=allow；
  - 生产 `/voice/tts` 能合成“你好小安”；
  - 生产 `/voice/transcribe` 能识别这段 TTS 音频（证明腾讯 ASR/凭证/链路正常）；
  - 静音 WAV 必须返回 200 空文本，不能是 503（静音误报会打断唤醒）；
  - debug 注入“你好小安”文本后 `containsWake→handleWakeCommand` 命中。
- `_scratch/publish_next.py --execute` 会校验 `_scratch/voice_gate_pass.json`：必须 passed、appVersion 与待发布版本一致、2 小时内；否则拒绝上传 APK/清单。
- 2026-12-02 事故根因：WakeWordService 进程/麦克风正常，但腾讯 ASR 对 2 秒切片返回“未识别到语音内容”，后端把空结果转成 503，客户端按空文本继续听；唤醒完全依赖云端 ASR，因此进程常驻也唤不醒。静音空文本已改为 200，唤醒麦克风改 MIC/3 秒窗口，并加本门禁。
- 真机门禁只证明服务/ASR/TTS/唤醒处理器链路；发布前仍需用户用真人声做一次“你好小安”验收，不能把注入测试写成真人声学通过。

## 发布强制门禁（2026-11-28 起，严禁绕过）

- Android 每次发布前必须运行 _scratch/release_gate_update_prompt.py 并看到 **GATE PASS**（场景：已安装新版本但残留旧更新提示→不得再弹；目标版本更高→提示只出现一次、返回/稍后必可关闭、关闭后不得重复弹）。
- 同时执行：版本号单调递增、assembleDebug lintDebug 通过、crash buffer 为空、首页/问询/档案/我的可正常进入（不能停在 InstallPromptActivity/其它不可关闭弹窗）。
- 任何“安装后仍卡在更新包下载完成/无法关闭/反复弹出”的问题视为 P0 阻断发布，必须修复并重跑门禁；禁止直接覆盖发布。
- 新增或修改任何弹窗/Activity 的关闭路径时，必须验证返回键、外部点击（如适用）、按钮三条路径都能结束页面，且不会在回前台时自动重开。
- 发布脚本/人工发布必须记录门禁结果；未通过不得更新线上 app-version.json。

## USB 真机调试发布强制规则（2026-11-30 用户指定）
- USB 真机调试期间，新版本**只允许 adb install -r 到手机**，**禁止**运行 `_scratch/publish_next.py`、禁止上传 APK/HAP、禁止修改线上 `app-version.json`。
- 等用户明确确认“这个版本没问题/可以发布”后，才一次性发布最新版到云服务器。
- 每次构建后记录“仅本地安装，未发布”；不得为了省时间提前发版。

## 本地验证环境：模拟器联网（2026-11-30 起）

- `emulator-5554` 的 `net.dns1=8.8.8.8` 在本机网络不可达（域名 unknown host，裸 IP 可通），App 只能显示 SQLite 缓存/空态。
- 联网方法：宿主跑 `_scratch/emu_net/proxy_connect.py`（本地 CONNECT 代理，127.0.0.1:8899），模拟器
  `adb shell settings put global http_proxy 10.0.2.2:8899`，再 force-stop/start App；验证代理日志出现
  `CONNECT tend.ldityun.com:443`。测试完 `settings put global http_proxy :0` + `settings delete global http_proxy` 恢复。
  完整命令与边界见 `_scratch/emu_net/README.md`。
- 同一台模拟器**同一时间只允许一个 agent 做页面遍历/uiautomator dump**，多个 agent 抢 adb 会导致 dump 失败/页面错乱。

## App 语言一致性（2026-11-30 起，P0）

- 账号语言存在 `SessionStore.language()`（10 语言）；Android 资源语言必须与之同步，否则同屏中英混排。
- 统一入口 `AppLanguage.apply(context, code)`：API 33+ 直接写框架 `LocaleManager`（**不要**在 `Application.onCreate`
  直接调 `AppCompatDelegate.setApplicationLocales`，实测 API34 上会静默失败，框架 locale 停留在旧值）；
  低版本走 AppCompat。切语言（登录页/我的/账号偏好同步）都走这个入口。
- 复现/验收：`adb shell cmd locale set-app-locales com.lingdong.kangyang.voice --locales en` 后冷启动，
  期望自动变回账号语言；再用 `cmd locale get-app-locales` 与界面字号文案核对。

## 用户可见中文 i18n 门禁（2026-11-30 起）

- `NativeUi.text/title/body/eyebrow/primaryButton/ghostButton/softButton/sectionTitle/toast` 已自动走
  `UiTranslator.tr`；运行时字典是 `hardware/android/app/src/main/assets/ui_consent_i18n.json`
  （9 门外语：en/th/vi/id/ms/fil/km/lo/my，键=中文原文）。
- 新增/修改任何 Java/Kotlin 用户可见中文：必须同时给上述 9 语言补词条（或改走 strings.xml 的 11 个 values 目录）。
- 扫描工具：`python scripts/i18n_coverage.py` → 输出 `_scratch/text_audit/i18n/coverage.md`（用户可见中文去重数、
  已覆盖数、缺词条清单、布局 XML 硬编码）。2026-11-30 基线：1007 条去重、74 条全语言覆盖。
- Debug 包运行时缺口：任意页面触发后 `adb logcat -d | findstr I18nMissing`（tag `I18nMissing`，只记含中文的缺失词条）。
- 外语验收方式：切到 English（或 `cmd locale set-app-locales ... --locales en`）逐页 uiautomator dump，
  正则 `text="[^"]*[\u4e00-\u9fff][^"]*"` 统计 CJK 节点，P0 页面应为 0。

## 穿戴设备账号级绑定与换新机恢复（2026-11-30 起）

- 服务端绑定以 MAC（`member_devices.external_id`）↔ 成员 ↔ 家庭 owner account；登录态
  `GET /api/v1/devices?status=active&lang=` 可列出账号可见穿戴设备（后端早已具备，无需新接口）。
- 本地 `RingDeviceStore` 只是缓存：换新手机/重装/登出后清空。`RingDeviceRestore` 在登录成功
  （`LoginActivity.startMain`）与 `MainActivity.onResume` 自动恢复：本地无 device_id → 拉云端设备 →
  恢复 device_id/mac/member_id/display_name/profile_id，并用 `RingConnectionState.setRemembered` 记住 MAC 供静默重连。
- `RingDeviceStore.isBound()` 只以 `device_id` 判定；`ingest_token` 只在配对时明文返回一次，换机为空属正常。
  `RingSyncManager` 有 device_id 无 token 时直接走登录态 `/devices/{id}/sync` 兜底，**不要**再 POST /devices 建重复设备。
- 只恢复**当前登录成员**名下设备（跨成员不恢复，否则会被 RingSessionGuard 清绑定）；恢复后仍会
  binding-status 复核归属（bound_to_other 则清绑定并断开）。
- 复测：清空 `ring_device.xml`/`ring_connection.xml` 模拟换机 → 重启 → `adb logcat | findstr RingRestore`，
  期望 `restored device_id=… mac=…`；详见 `docs/wearable-cloud-restore-2026-11-30.md` §6。
- 测试设备只在测试账号创建、验证后 `DELETE /api/v1/devices/{id}`；禁止给真实账号造绑定数据。

## 华为真机 ADB 连接（2026-11-30 实测）

- 华为 CET-AL00（WWY0222A10002808，HarmonyOS 4/Android 12）在本机 Windows 上，普通 adb backend **看不到**（USB 枚举为
  HDB Interface / WinUSB 接口，`adb devices` 为空、`hdc` 也 [Empty]）。
- 解决方法：设置环境变量 **`$env:ADB_LIBUSB='1'`** 后重启 adb server（`adb kill-server; adb start-server`），即可识别：
  `WWY0222A10002808 device product:CET-AL00 model:CET_AL00 device:HWCET`（所有 adb 命令都要在该进程中带此环境变量）。
- 手机端仍需开启「USB 调试」（开发者选项）、USB 连接方式选「传输文件」；连上后首次需在手机允许 USB 调试。
- 实测记录：真机换机恢复/解绑/重绑全流程 `_scratch/real_device/evidence_20261130_0941/`。

## CoolWear K6 手环 SDK（1.5.413 起，验证阶段）

- 来源：2026-12-04 官方 `github.com/Coolwear/androidSDK`；Android AAR `app/libs/coolwear_bluesdk-release.aar`
  已升级 **1.4.3**（SHA256 `242D4F67…D998`），在 `LingdongApp` 初始化；入口「我的 → CoolWear K6 手环」。
- 当前只做扫描/连接/实时数据验证，**不写健康档案/后端**；不得把未验证指标写进 `daily_reports`/`health_events`/`LocalDataDb`。
- SDK AAR 哈希由 `app/build.gradle` 的 `verifyK6Sdk` 锁定；替换必须更新哈希与本记录。
- iOS `BluetoothLibrary.framework` 已更新并写入 `project.yml` 设备链接/嵌入；Windows 无 Xcode，未编译验证。
- HarmonyOS 官方仓库目前只有空 README，**没有可下载 HAR**；不得伪造，现有 HAR 仍是 Veepoo。
- 详见 `docs/coolwear-sdk-embed-2026-12-04.md`、`docs/coolwear-k6-band-sdk-2026-12-03.md`。

## 穿戴设备多型号（IZ18 / C16）与账号绑定（2026-11-30 真机更新）

- C16 = Veepoo 同协议手环，扫描广播名 **「Smart band · Veepoo」**，真实 MAC `41:42:1D:C0:9C:BA`；IZ18 = 「IZ18 · Veepoo」`EA:53:FE:52:50:28`。
- 多型号共用连接流程（密码默认 0000）：绑定/上报时型号不能写死；`RingSyncManager.bind` 已按实连设备推断 model（C16/IZ18）
  并保存后端返回的 `display_name/profile_id`；`RingDeviceStore.profile_id` 决定能力矩阵（veepoo_c16 / veepoo_iz18）。
- **能力位优先**：`WearableProfiles.supports` 在连接后以设备真实能力位为准（bp/temp/hrv/stress/met）。实测该 C16 固件
  bp/HRV/stress 支持、体温不支持（与旧 device_profiles 的 C16 静态登记相反）；静态 profile 只作展示/兜底。
- 名称保护：`WearableProfiles.applyAuthoritative` 先按设备名/MAC 匹配型号，已有后端显示名（C16 智能手环/IZ18 智能戒指）
  不被短标签覆盖；`YuchengRingActivity` 连接名不再写死 IZ18，页面文案用通用「SMART WEARABLE/输入设备 MAC」。
- 换号/换机：C16 同样走「登录/回前台 → GET /api/v1/devices → RingDeviceRestore」恢复；无 ingest_token 时走登录态兜底上报。
- 测试账号「誉倩」的 Harmony 会话备份在 `_scratch/harmony_session.pref`（含 token，可能过期）；解绑 C16 时用其登录后
  调 `POST /devices/unbind-external`（不要写入真实用户数据/不要把密码写进文档）。
- 验证记录：`_scratch/real_device/evidence_20261130_0957_c16_connect/`（IZ18 解绑、誉倩后台清理、C16 连接/上报、C16 换机恢复）。

## C16/手环数据准确性（2026-11-30 起，必读）

- 判断设备类型用 `WearableProfiles.isBandDevice(context)`（profile type=band / id 含 c16 / 名称含 C16/Smart band）。
- 手环不走 IZ18 的 origin 估算链路：`RingReader.bandMode` 顺序=电量 → `readSportStep` → `readSleepDataSingleDay`
  → origin（**只累加 stepValue/calValue/disValue**，忽略其血压/HRV/压力/体温）→ 实时点测。
- 实时点测：`startDetectHeart`（心率）、`startDetectSPO2H`（血氧）、`startDetectTempture`（体温，能力位不支持直接跳过，
  防厂商英文 Toast）；每项 18s 超时、失败跳过不 abort；点测失败用 ≤15min 的 `ring_device.last_read` 快照兜底。
- C16 不上报血压/HRV/压力/MET（产品能力不含）；metric `source=c16`。首页/戒指页对 C16 隐藏这些指标与空体温卡；
  首页步数/卡路里/距离用 `last_read` 设备当日累计（不要用后端日 sum，跨设备会相加）。
- 步数基线：`RingDeviceStore.counter_mac` + `counter_date`；换设备重置基线并上报新设备当前累计；同设备计数回落重设基线；
  跨天首报当日累计。**改读取链路后必须真机看 `steps delta`/`band use origin cumulative` 日志核对**。
- 快照 `last_read` 的 `at` 是 ISO 字符串、`atMs` 是毫秒；解析时间要用 `atMs` 或 `OffsetDateTime.parse(at)`，不要 optLong("at")。
- 实测该 C16 固件：`getTemperatureFunction=UNSUPPORT`（无体温）、origin 心率槽多为 0、`readSportStep`=origin 步数累加。

## C16 绑定日/历史污染口径（2026-11-30 10:45 追加，必读）

- 设备可能带着**绑定前历史**（二手/测试/搬运）：绑定时刻设备已有步数、前夜睡眠等，不能算当前用户数据。
- `RingDeviceStore.bound_at` = 开始拥有设备的时刻（本机 bind 成功写入；恢复/旧缓存由 RingDeviceRestore 从
  服务端 `created_at` 补）。绑定当天：手环当日累计只累加 origin 中 `slot >= bound_at` 的 step/cal/dis；
  绑定前睡眠（sleepDate < 绑定日）跳过上报与展示（首页/戒指页均按 latest_at 过滤）。
- 后端累计校准：`RingSyncManager.reconcileDayTotals` 每次同步拉后端当日 steps/active_energy/distance sum，
  用「设备当日累计 - 后端当日 sum」生成修正指标（可为负）上报；保证任何页面当日合计=设备口径。
  注意后端明细会留下负数修正条目（合计正确），不要再用 `summary.latest` 当累计值。
- 首页/戒指页 C16 展示：用设备当日累计（day_steps_total/day_kcal_total/day_distance_total），
  不要用后端日 sum；隐藏血压/HRV/压力/空体温。
- 诊断：`band day totals bindToday=... afterBound=... -> display=...`、`reconcile desired=... backendSum=...`。

## C16 全指标口径审计（2026-11-30 11:12，必读）

- 每个指标的可信来源：步数/卡路里/距离=origin 绑定后增量（后端按设备当日累计校准）；心率=startDetectHeart 点测；
  血氧=startDetectSPO2H 点测（C16 约 50s 出值：40s 超时+手动重试 20s）；睡眠=设备睡眠段且 sleepDate>=绑定日；
  体温=固件能力支持才点测；电量=readBattery；**血压/HRV/压力/MET 对 C16 一律不读不报不展示**。
- C16 能力位是"反向噪音"：getBp/getHrvFunction/getSpo2H 可能报 SUPPORT，但产品能力没有；`WearableProfiles.supports`
  已改手环=profile 优先（不要退回能力位优先）。
- 已修的隐藏泄漏：RingBpMonitor 会在 C16 上 startDetectBP 写假血压（70/40、99/68）→ 已加手环拦截；戒指页手动血压/体温/ECG
  按钮、首页"更多"MET/ECG 均按能力隐藏；档案页/健康状态页/设备与数据页按 C16 口径显示（BP --/--、睡眠绑定前隐藏、
  累计指标用设备当日累计）。
- 后端历史脏数据仍在（假血压 70/40、99/68、117/84，HRV/压力/MET 旧值，绑定前睡眠，旧 IZ18 步数）；客户端已隐藏隔离，
  但服务端 AI 综合解读仍可能引用 → 彻底修复需后端过滤/清理（需 DEPLOY_PASS/DB 权限）。
- 诊断：`band day totals`/`reconcile`/`measureSpo2 done`/`RingBpMonitor: skip: band`；核对后端今日 sum 用
  `/members/{id}/wearables/metrics?from=本地0点&to=now`（不是 summary.latest/total）。

## 规范 V2.0 体验基线（2026-11-30 起，改动前必读）

- 依据 `语音训练/资深AI康养师APP_用户需求分析与体验设计规范_V2.0 (1).docx`：首屏三段（身份/能力/边界）、零打字单入口、
  可随时打断、不处方/不终诊/不制造依赖、最小健康档案、隐私默认关闭可撤回、方案卡六段、随访复评、来源可溯。
- 首页 AI 卡与问询页文案已按此落地；新增页面/文案先对照 `docs/spec-v2-app-optimization-2026-11-30.md` 的映射表。
- `ChatAdapter.sanitizeForDisplay` 必须继续拦截内部提示标记（【日期锚点】【长期陪伴记忆】【语音畅聊模式】等），命中整条隐藏。
- 场景快捷入口走 `ChatFragment.startNewConversationWith(...)`（开新对话 + 立即发送），普通追问才用 `setPendingPrompt`。
- 方案卡固定六段：评估/目标/日常/禁忌/监测/复评与边界；任何"解读/方案"必须在结尾带复核/就医边界。
- 手环（C16）展示口径沿用 `docs/c16-data-accuracy-2026-11-30.md`：不展示无硬件指标/绑定前睡眠，累计指标用设备当日累计。

## 用户可见文本质量门禁（2026-11-30 起，强制）

- 任何页面（Android/Web/Harmony）不得展示 `null/None/undefined/NaN/[object Object]`、原始 JSON、内部提示词、评分扣分公式、Markdown 标记。
- Android 统一兜底：`DisplayText.clean` 已接入 `NativeUi.text/title/body/buttons/input`、`NativePersonalData.clean`、`ChatAdapter`；
  新增动态文本入口必须走这些入口，或显式调用 `DisplayText.clean/report/brief/guidance`。
- 报告/画像/方案优先用 `DisplayText.friendlyHealthSummary` 或平实短句（状态→原因→今天先做什么），不直接贴后端 `summary`。
- 历史脏血压值（70/40 等）不得出现在叙述文本；方案/首页指南里的具体血压读数改「血压读数」，只保留设备卡片/血压详情页的校准后数值。
- 后端 `daily_report_service._display_text` 已把 `"null"` 字符串视为空；改后端后需 rebuild+deploy 才对 Web/Harmony/语音生效。
- 巡检：真机逐页 uiautomator dump 用 `_scratch/real_device/audit_text_quality.ps1` 扫描；发布前必须 0 开发串。

## 上传类型归档与待解读（2026-11-30 起，必读）

- 用户选择的 doc_type 决定栏目：exam→体检记录，report→检查报告，record/prescription/medication/discharge/vaccine/other→健康文档；
  后端 **不得** 再用"正文里有指标/项目/结果"自动把非报告类型建成 checkup（`is_checkup_document = doc_type in {exam, report}`）。
- 客户端 RecordsCenter 按 `checkup.doc_type` 分栏；旧接口无 doc_type 时用 `documents.doc_type` 按 document_id 关联，再按
  checkup_type/标题正文兜底；不要把所有 checkup 塞进「体检记录」卡。
- 0 数值指标的报告：显示「未识别指标」+「重新解析这份报告」（POST `/records/documents/{id}/parse`）+「查看完整报告原文」，
  **不要**默认显示「待解读」或长期占位。
- 去重分组必须带类型（exam/report），同日期同机构的不同类型报告不能互相合并；否则用户类型会被吞。
- 后端 `DOC_TYPES` 必须包含 `medication`；上传弹窗与 docTypeLabel 同步支持用药记录。
- 本轮后端修复尚未部署：服务端旧逻辑仍可能创建隐藏 checkup/旧去重；客户端显示已按类型修正，部署后从源头修复并恢复历史体检报告。

## 检验趋势与复查计划（2026-11-30 起，必读）

- 档案页趋势卡 `CareTrendPlanner`：必须拉 `/records/members/{id}/checkups?limit=50`（默认 20 条会截掉历史报告）；
  同一指标按日期排序取最近两次，结构化 item 与 `raw.report_text` 正则双通道；展示"上次→本次、是否控制、下次复查"。
- 乙肝病毒DNA：结果 `<3.00E+01` 视为低于检测下限；连续由高转阴/低于检测线时文案必须给"已控制、不用过度担心、继续按医嘱、不要自行停药"；
  下次复查默认最近日期+6 个月，已控制但逾期则两周内尽快。
- 其他指标：ANA/RF/ESR 3 个月（风湿免疫）；血脂/肿瘤标志物 6 个月；肝肾功能/血糖 3 个月；逾期改"两周内尽快"。
- `FollowUpReminder` 自动创建 task：due=计划日前一天 10:00，source=followup，source_id 幂等 + 本地 prefs 防重复；卡片显示计划日期与创建结果。
- checkups 解析后端修复：科学计数法参考区间（`<3.00E+01`）与 `<` 结果状态不得判成偏低异常；体检元数据（采样/接收/报告/终审时间）不得生成复查任务。
- 趋势卡与任务均只作康养复查安排参考，具体复查时间/用药以医生意见为准；不展示手环不支持的指标（C16 不展示 BP）。

## 久坐监测与语音提醒（2026-11-30 起，必读）

- 阈值：08:00–21:30，连续无活动 **≥60 分钟**提醒（用户明确要求超过1小时）；提醒后60min内不重复，稍后30min。
- 活动来源：手环当日步数增量（`RingDeviceStore.saveDayTotals` → `SedentaryReminder.onWearableDaySteps`）为主；
  手机 TYPE_STEP_COUNTER 为兜底（Android 10+ 必须请求 ACTIVITY_RECOGNITION，BaseActivity 已加）；
  打开 App 不算活动（绑定手环时），否则用户坐着手机会永远不提醒。
- 提醒必须同时有高优先级通知 + 本地 TTS 语音；通知动作：已起身/去上报/稍后30分钟；已起身和稍后要停止语音。
- 后端 `sedentary_reminder.INACTIVE_THRESHOLD_MIN` 已改 60（未部署）；旧服务端返回 should_remind=false 时客户端仍按本地60min提醒。
- 手环未佩戴/未同步时步数不增量，可能漏判；久坐"无步数"不区分站着/坐着，但都适合起身活动。
- 测试：debug-only intent extra `debug_sedentary_minutes=70` 可模拟；验收看通知 id 7201 与 TTS 引擎连接日志。

### 久坐提醒前强制刷新与戒指步数（1.5.382 起，必读）

- 用户反馈黄磊中途走动了仍提示"120 分钟没动"。根因有两个：只有 bandMode（C16）在
  `RingReader.finish` 里 `saveDayTotals`，IZ18 戒指与玉成 YC 的步数变化不写 day totals →
  `SedentaryReminder.onWearableDaySteps` 不触发；且提醒判定只读本地 `last_movement`，提醒前不刷新设备。
- 修复：`RingReader.finish` 对所有设备 `steps>=0` 保存 day totals（戒指 kcal/distance 未知存 -1）；
  `YuchengRingReader.parseSport` 按本地日期累计今日运动步数写 day totals；两者都会触发久坐活动信号。
- `SedentaryReminder` 新增 pending 状态机：达到 60 分钟阈值先 `RingAutoSync.syncNow`（force），
  等 90s（同步中可到 180s）；步数增量 ≥10（手机 ≥5）或 last_movement 更新 → 取消提醒并重置计时；
  确实无变化才发通知+语音。`onMovement`/debugSetLastMovement 清 pending。
- 阈值：`onWearableDaySteps` 增加 ≥10 步才算起身（避免设备微动清零计时）；手机 ≥5 步。
- 验证：模拟器 debug `debug_sedentary_minutes=70` 日志 `pre-refresh: request device sync ... wearable=-1`
  → 118903ms 无变化 → 提醒；把 `ring_device` day_steps 100→150 后重启 → `movement detected, reminder cancelled`。

## 首页天气与穿衣卡（1.5.382 起，必读）

- **1.5.389 起按时段动态化**：`WeatherSceneView` 画动态太阳/月亮/云/雨/雪/雾；
  时段 05–08 清晨/09–11 上午/12–13 午间/14–17 午后/18–20 傍晚/21–04 夜间，各自渐变与文字色；
  `HomeWeather.refreshPeriod` 由首页 15s ticker 调用，跨时段自动重绘；时段文案已补 9 语言。
- **TTS 为腾讯云，不是 MOSS**：生产 `VOICE_TTS_PROVIDER=tencent`；1.5.389 起默认 `101002` 亲切女声、
  `TENCENT_TTS_SPEED=0.95`、`VOICE_TTS_CHUNK_MODE=sentence`（原 101001/0.75/clause 偏慢偏硬）。
- 位置：首页问候头与 AI 康养 hero 之间（`fragment_home.xml` `cardHomeWeather`），即「康养准则」之前。
- 数据源（无需 API Key）：城市=手机当前定位（网络/GPS，需位置权限）→ IP 定位 pconline（GBK）→ 本地缓存；
  **档案常居城市不参与天气**（人在中山、档案东莞时不能显示东莞/广州）；
  天气=Open-Meteo forecast（当前/体感/湿度/风/降水/今日最高最低）；空气=Open-Meteo air-quality（可选，4s 超时）。
- 城市 geocode：先去掉「市/地区」后缀再查，并按 population 取最大；**不要**直接查"中山市"（会命中湛江同名村庄，
  实测 21.31,110.57 错误坐标）。正确中山为 22.52,113.38。
- 刷新：首页每次进入按当前定位强制刷新（`HomeWeather.bind`），06:00 后台巡检也刷新；
  失败保留旧缓存，10 分钟后重试；定位被拒绝/关闭时回退 IP。
- 位置权限：`ACCESS_COARSE_LOCATION`（首页首次进入请求）；没有权限时不能伪装成当前城市。
- 穿衣建议 `WeatherAdvice`：按体感分档 + 雨雪/大风/温差/AQI 最多补一条；个性化按高血压（含高温变体）/心脏/
  呼吸/关节/糖尿病/阳虚/阴虚/年龄；无档案不编造个人提示。
- 文案全部走 `UiTranslator`，已补 `ui_consent_i18n.json` 9 语言 42 键；新增天气/穿衣文案必须继续补 9 语言。
- 验证：模拟器 1.5.382 首页显示「中山市 阴 28° / 体感 31°C · 最高 29° / 最低 19° · 空气 轻度污染」+ 穿衣建议；
  把缓存 at 改成昨天 05:00 后打开首页，日志 `HomeWeather: weather updated` 证明 6 点后自动刷新。
  截图 `_scratch/home_clean.png`。模拟器 system process 偶发 ANR 属模拟器问题，非 App 崩溃。


## 首页问候与「今日陪伴」（2026-11-30 起）

- 首页不再放「今日陪伴」打卡卡；问候状态/语音开关/预览统一在「我的 → 每日问候语」。
- 首页问候副标题必须数据驱动、专业：`/api/v1/daily-care/morning` 的昨夜睡眠/状态 + 一个关键动作
  （如「昨夜睡眠 6.8 小时 · 晨起测血压、按医嘱服药」）；禁止再用“慢慢来/先照顾好自己”这类空泛口号。
- 问候语不是寒暄：弹窗说明会结合昨夜睡眠、心率/血氧、近期复查安排；预览/语音播报保留。
- 离线/无数据时用「AI 康养师 · 结合昨夜数据安排今天」兜底（已 9 语言），不编造具体指标。
- 午睡/晚餐/睡眠打卡从首页移除；如需打卡并入「今日情况上报」，不要重新塞回首页。

## 未完成事项收口（2026-11-30 起）

- 趋势复查任务生成前必须用 `alert_service.is_valid_trend_indicator_name` 过滤体检元数据（时间/日期/编号/科室/标本/报告单），否则会生成“复查采样时间”等垃圾任务。
- 旧 rule 复查任务已一次性清理（黄磊 pending 20→8）；不要重新导入旧 rule alert。新任务只允许 source=followup/ai_intervention/voice_reminder 等有效来源。
- 久坐开关在「我的 → 关于 → 后台监测设置」：久坐监测提醒、久坐语音播报；关闭要立即取消通知/停止语音。
- 后端待部署 7 文件：alert_service/metric_extraction/checkup_analysis_service/daily_report_service/records_service/checkup_dedupe/sedentary_reminder；部署必须 DEPLOY_PASS，不能静默发。
- App 发布仍等用户明确“可以发布”；USB 调试期间只 adb install。

## 主动康养与饮食监控（2026-11-30 起，必读）

- 首页「适合你的活动与三餐」必须由档案生成：PersonalCarePlan 按高血压/高血脂/肝脏/痛风/肾病/胃肠/糖尿病/睡眠/脾虚湿困/年龄/BMI 给活动、三餐具体食材、少碰清单与依据；不是固定模板。
- 饮食上报必须实时监控：MealGuard 对照档案识别高盐/高脂/高糖/酒精/高嘌呤/辛辣/生冷/咖啡因，并关联腹胀/心慌/睡眠差；保存达到预警级要弹窗；首页显示今日饮食摘要。
- 档案接口 403/离线时用最近今日方案缓存恢复关键标签（HealthContext.applyGuidanceFallback），不能显示“档案不完整”就退回通用模板。
- 食物预警只作日常康养提醒，不做诊断/营养处方；过敏原/药物-食物相互作用需等档案结构化后再接；Web/Harmony 暂无该卡。
- 新增中文静态标签要补 9 语言词典；本轮动态模板较多，i18n 仍是待办，不要声称已全量翻译。
- 版本仍 1.5.278/312 debug，仅 adb 安装；发布需用户明确确认。

## 慢病策略矩阵内置（2026-11-30 起）

- 源文件：`语音训练/资深AI康养师APP_慢病与大病全域康养策略矩阵_V1.0 (1).docx`；运行时数据：`hardware/android/app/src/main/assets/strategy_matrix_v1.json`；摘要：`docs/strategy-matrix-v1.md`。
- 入口：「我的 → 我的慢病策略」（HealthContext 匹配疾病卡）；展示关键指标、复查/自测频率、恶化信号、共情禁区、通用红旗与就医时间窗、多病共存排序、安全底线。
- 新增疾病卡/规则以 docx 表格为准，不要凭记忆编造；原型/轨迹/红旗/安全底线必须保留原意（可控不可根治、进展性不可逆、肿瘤不承诺痊愈、免疫不劝停药等）。
- 档案接口 403/离线时用今日方案缓存恢复疾病标签；匹配不到就显示“未匹配”，仍展示通用红旗。
- 页面 AI 按钮会把当前疾病卡上下文注入对话；后端默认 system prompt 全量接入需部署（未部署）。
- 版本仍 1.5.278/312 debug，仅 adb 安装；发布需用户明确确认。

## 会员权益与赠送（2026-11-30 起）

- 黄磊账号（7d6a50f8-a153-4f2d-b812-eff5aaac9656）已于 2026-11-30 赠送个人会员 1 年，到期 2027-11-30，计划 personal/199档，订单 MO2026113005301693832009。
- 当前生产无管理员赠送接口；本次经 mock 支付通道发放，payment_method=mock、无真实扣款。不要把它当正式财务赠送；如需纯赠送，应新增 /api/v1/admin/membership/gift（管理员鉴权+审计）并清理/标注该订单。
- 会员状态/额度以 `/api/v1/membership/status` 为准；到期前应提醒续费；家庭其他成员不被个人会员覆盖。
- 不要记录用户 token/手机号/邮箱到文档；订单与到期信息可留内部证据。

## 检验趋势与今日方案口径统一（2026-11-30 复盘后必读）

- 任何页面展示"异常/复查"结论前，必须使用同一份趋势事实；趋势卡说控制住，今日方案的大标题就不能再写"某某异常 30.0、复查"。
- HealthNarrativeCorrector 负责回写：daily-guidance/首页准则的 headline、abnormal_alerts、缓存文本；乙肝已控制时大标题改为简短复查安排，趋势说明降为绿色小字；不得把趋势说明重新塞回最大标题。
- 6月报告 analysis 本身是低风险（DNA处于检测下限）；旧的 service 聚合/旧 parser item (30.0/ref3/abnormal) 是矛盾来源，后端部署后仍需重新解析。
- 审计结论：/daily-guidance 有旧异常（客户端已纠正）；/reminders/today、/health-overview、/daily-care/morning 无；AI/Web/Harmony 未统一，需后端部署。
- 不要删除疾病策略页里的"慢性乙肝"疾病本身；只纠正"异常/高风险"叙事。

## 复查紧迫色与首页待办（2026-11-30 起）

- PlanUrgency：>7天紫；计划日前7天~当天、超期1-7天爱马仕橙；超期>7天红色（care_sos）。档案趋势卡日期行与首页待办必须同规则。
- 首页待办：计划复查日前一天12:00起显示（如12/30计划→12/29下午）；已办/忽略按 sourceId+nextDate 本地持久化；尽量同步服务端 tasks complete/cancel，失败也要本地隐藏并提示。
- 无临近计划时显示空态“暂无临近复查待办”；不要隐藏整个入口。
- 待办只根据 CareTrendPlanner 计划；不要用后端旧 task due 充当计划日期。
- 版本仍1.5.278/312 debug，仅 adb；发布需用户确认。

## 今日方案乙肝提示节奏（2026-11-30 起）

- 今日康养方案**不能每天出现乙肝**；大标题永远不放乙肝异常。
- 乙肝趋势小字只在两种情况出现：计划复查日**前一天 12:00 起**（如 12/29 计划→12/28），以及**每个自然月第一次打开今日方案**时一次；其余时间从数据/缓存中移除 `_trend_notice`。
- 月度提示状态按成员持久化，避免同一月反复提示；月度提示文案为“本月检验趋势小结”，计划前一天文案为“明天计划复查”。
- 首页待办仍按计划日前一天 12:00 出现；趋势卡（档案页）可继续每天展示计划日期与颜色，用户明确区分“今日方案提示”与“档案趋势”。

## 全局检验提示节奏（2026-11-30 起，必读）

- 乙肝只是样本，所有 CareTrendPlanner 计划（ANCA/RF/ESR/LDL/尿酸等）同一规则：
  - 今日康养方案的大标题/abnormal_alerts/字段**不得每天出现具体检验指标的异常/复查**；
  - 只在**任一计划复查日前一天 12:00 起**出现“明天计划复查”；
  - 日常只在**每个自然月第一次打开今日方案**时出现一次“本月检验趋势小结”；
  - 其余时间移除 `_trend_notice`，其他健康提醒（血压/用药/活动）保留。
- HealthNarrativeCorrector 保存全部计划；CareTrendPlanner 的所有计划都要有 trendText；不要只处理 hbv-dna。
- 档案页趋势卡仍每天展示事实与颜色；首页待办按计划前一天出现；不要混用“今日方案提示”和“档案事实”。
- 版本仍1.5.278/312 debug，仅 adb；发布需用户确认。

## 玉成 YC SDK（2026-11-30 起，必读）

- SDK 来源 D:\DSH\zhongyi\玉成SDK；libs 内 ycbtsdk-release.aar 已是 4.0.5；jl_bt_ota 10932；rtk-core/dfu/bbpro jars；jniLibs 有 libEcgAnaly/libRtkAesJni。
- 新 API：YCBTClient.connectBle(String) 已移除，必须用 connectBleDevice(BluetoothDevice, BleConnectResponse)；扫描必须保留 ScanDeviceBean.device。
- YC 设备路径：YuchengRingActivity 连接成功 → profileId=yucheng_ring → YuchengRingReader 读 history → RingSyncManager（platform=yucheng/data_type=yucheng）；Veepoo IZ18/C16 路径保持不变。
- 硬件未到，YC 字段单位/历史数据/实时点测/自动同步均未真机验证；不要声称已支持，按 docs/yucheng-sdk-integration-2026-11-30.md 的测试步骤做。
- 版本 1.5.279/313 debug，仅 adb；发布需用户确认。

## 首页 AI 今日行动稳定性（2026-11-30 起，必读）

- 首页动态卡片（AI 今日行动、今日上报、待办、个人方案）不能只靠字段判断是否已插入；Fragment View 重建后字段可能指向旧 View。
- 必须：onDestroyView 清空 dailyReportCard/interventionCard/interventionBody；插入前按 tag 清当前 root 旧卡；不拿旧卡片当锚点；固定 AI 卡在场景快捷入口之后、健康数据之前；onResume 保证存在。
- AI 今日行动是用户口中的“AI爆款”主栏目，任何改造不得让它消失/重复；回归方法：冷启动、切 2–3 轮 Tab、返回首页，uiautomator 中“AI 今日行动”数量必须为 1。

## 长辈模式（2026-11-30 起）

- 切换：我的 → 长辈模式（分享健康成果卡下方），整行点击开/关。
- 自动推荐：年龄≥50、未开启、未点“暂不”时，首页显示推荐卡；点开启立即生效，点暂不后不再推荐。
- ElderMode 全局字号 1.2；底部导航不放大；健康数据/今日上报/AI 今日行动/语音/档案/提醒/家庭/全部服务/待办/三餐/健康分入口全部保留，只调整顺序和字号，不 GONE。
- 不要再用 1.4 字号（会撑爆底部导航/固定高度区域）；新增页面在长辈模式下需检查裁切。

## 睡眠语义（2026-11-30 起，必读）

- 穿戴 sleep 的 `latest_at` 是**醒来时间（UTC 裸时间）**，不能直接当“昨夜”；必须换算本地时区后分类：
  11:00–17:59 → 今日/昨日午睡；18:00 后 → 今日小睡；05:00–10:59 → 昨夜/昨日夜间；其他 → 最近睡眠。
- 首页问候/健康数据睡眠卡必须使用 `SleepInsight`；后端 morning 返回 `sleep_kind/sleep_label/sleep_at`。
- 午睡不能套用“昨夜睡眠不足/偏少/补恢复”逻辑；只有 kind=night 且 <6h 才进入夜间不足建议。
- 数据库记录不改；显示按时间戳解释。后端修复未部署前 Android 客户端兜底；Web/Harmony/语音需部署后一致。

## 长辈模式重排（2026-11-30 更新，必读）

- 长辈模式**不能隐藏功能**：健康数据（cardHomeMetrics）、今日上报、待办、AI 今日行动、语音/档案/提醒/家庭/全部服务、活动三餐、健康分入口都必须保留。
- 首页顺序：问候头 → 健康数据（第一屏）→ AI 介绍/快捷入口 → AI 今日行动 → 其他卡片；健康数据标题行在长辈字号下竖排，避免被电量/更新时间挤没。
- 快捷入口在长辈模式下放大到约132×126dp并允许两行；底部导航不随全局字号放大；AI 介绍区缩小。
- 真机回归：长辈模式下第一屏必须看到心率/血氧/睡眠/步数；睡眠标签按 SleepInsight（今日午睡/昨夜睡眠）。
- 版本 1.5.282/316 debug；发布需用户确认。

## 长辈模式实测重做（2026-11-30 15:00 更新，必读）

- 长辈首页第一屏必须是健康数据（心率/血氧/睡眠/步数），不能隐藏 cardHomeMetrics；标题竖排大字。
- 文字用老人能直接懂的话：AI 康养师 / 今天要做的事 / 记录今天的情况 / 要办的事 / 今天怎么吃、怎么动；问候短句。
- 快捷入口竖排大按钮五个（语音问询、健康档案、今日提醒、家庭、全部服务），不要横向滑动裁切。
- AI 长建议卡在长辈首页收起，完整内容从“今日方案”进入；这不等于删功能。
- 动态卡片晚加载要周期性重新套长辈字号（HomeFragment elderTuneTask），否则小字漏放大。
- 正常模式回归必须做：不能出现 getString(0) 崩溃；elderText 的 normal 参数不能传 0。
- 版本 1.5.287/321 debug；发布需用户确认。

## 长辈模式最终口径（2026-11-30 15:05，必读）

- 长辈首页第一屏：问候短句 → 健康数据（心率/血氧/睡眠/步数/卡路里/距离）→ AI 卡（短句）→ 竖排五个功能入口 → AI 今日行动 → 其他卡片。
- 文字必须老人能懂：AI 康养师 / 今天要做的事 / 记录今天的情况 / 要办的事 / 今天怎么吃、怎么动 / 看健康评分和建议 / 今日方案 / 记录三餐 / 紧急拨120。
- 功能不丢：健康数据、健康分、今日上报、待办、AI 今日行动、语音问询、健康档案、今日提醒、家庭、全部服务、活动三餐都保留；长 AI 时段建议在长辈首页收起，完整内容从“今日方案”进入。
- 快捷入口必须竖排全宽，不能横向滑动裁切；动态卡片必须周期性重新套长辈字号。
- 已实测：正常模式/长辈模式均无 getString(0) 崩溃；版本 1.5.288/322 debug。

## 语音代码更新与 C16 测试账号（2026-11-30 17:50，必读）

- 最新 Android 1.5.338/372 仅 adb 安装（华为 CET-AL00），未发布；YC 全指标核查详见 `docs/yc-metric-audit-2026-12-01.md`：SDK AAR SHA256 `34FE7E09…1C2D`（4.0.5）、设备 YC121 71F2、原始 type 1284 睡眠 null / 1286 心率 62 / 1288 血压 96/67 / 1289 SpO2 97/体温36.4/step86 / 1331压力 -4；换设备已清旧 C16 口径，`RingSyncManager` 拒绝设备 MAC 不一致上报，YC 扫描不再误走 Veepoo，自动弹框仅在无真实绑定设备时触发，解析用 sportEndTime/sleep endTime，调试 probe 关闭。后端 active-device 汇总过滤已改未部署；睡眠/HRV/压力当前无有效数据，不得声称已验证。
- 1.5.311/345 的语音唤醒后台对话/AEC/503 容错 + 数据时段预取/同步强制刷新；1.5.305/339 的 WebRTC/barge-in/partial ASR 保留。
- 后端 `/voice/realtime` 有 `answer_task` 取消与 partial ASR（每 1.5s、最多 2 次/句）；LiveKit Agent 收到 barge_in 丢弃旧 TTS 并转发 interrupt；**均未部署**，生产旧链路不生效。
- 真实 token 级 ASR/TTS 未完成：腾讯 `SentenceRecognition`/TTS 是整句/文件 API；只能做 partial + 按句 TTS，不得写成 token 级流式。代码另有可选分句级 TTS 分块 `VOICE_TTS_CHUNK_MODE=clause`（默认 sentence，未部署）。SFT/DPO/124 真实生成评测仍阻塞。
- 10 语言 daily-brief 生产只读冒烟 10/10 通过（安全证据 `docs/voice-10lang-smoke-2026-11-30.md`）；非中文里的中文是用户数据，不是 UI 回退；未做 10 语言 TTS/真人语音。
- V3.0 提示词已接 companion + `/voice/turn*`（`ChatRequest.voice_system_prompt`，不拼 query；`VOICE_USE_PROMPT_V3=0` 回退），静态评测 A 104/104、B 131/131、C 121/124；**未部署、未 SSE 冒烟**，部署须带 `voice_prompt_v3.py` + `service/assets/system_prompt_v3.0.md`。
- 测试用测试账号「语音测试」（手机号 19900007777，密码不落文档）；C16 MAC `41:42:1D:C0:9C:BA` 已绑定到测试成员 `cee9614d-1a48-4a7f-a40b-d4aa58dea717`，服务端 devices active=1（profile_id=veepoo_c16）；页面已连接，电量/心率/血氧实测；测试账号无完整档案，通用三餐提示属预期。
- 离线语音包：真机实际下载 113MB/约118M 解压完成、本地 VITS 试听生成并 AudioTrack 播放；URL/7 文件/SHA256 均核对；语音机器人菜单保留。**飞行模式断网实测通过**（`airplane_mode_on=1` 下生成 84276 samples/5.27s 并播放，测后已恢复网络）。
- 真机取证：`_scratch/real_device/evidence_20261130_voice_c16/`；说明 `docs/voice-code-update-2026-11-30.md`。USB 调试期仍只 adb install，禁止发布。
- 真人验收入口：`docs/voice-real-device-acceptance-2026-11-30.md`（10 次话术 + 50 次标准），采集脚本 `_scratch/voice_acceptance/collect.py`；当前只做工具自检，真人未测，不得把 PCM 注入/主机合成语音算作真人通过。

## 长辈模式去密度（2026-11-30 15:12，必读）

- 长辈模式不是把所有内容缩小，而是**只留最重要信息，详细内容进二级页**。
- 首页只保留：短问候、健康数据、AI 一句话、竖排五个功能、今日行动（只留动作）、待办空态一行、三餐一行+按钮、上报标题+按钮。
- 不显示：完成率、行为依据、异常分级、数据信任说明、长免责声明、三餐详细长段（改从“今日方案”进）。
- 任何“收起”必须保留明确入口，不能真删功能。
- 版本 1.5.290/324 debug；发布需用户确认。

## 长辈模式对标与后续（2026-11-30 15:20，必读）

- 本轮已把快捷入口做成 2×3 大宫格，并加“求助”大按钮（拨打120/取消，不自动拨号）。
- 对标结论：支付宝长辈模式首页只留4个核心入口+常用服务；微信适老化规范要求主要文字≥18pt、对比度4.5:1、主要点击区≥60×60pt、主要操作首屏可见。
- 当前差距：首页仍比支付宝长；常用入口不能自定义；灰色说明文字未逐项测对比度；字号1.2未到1.4。
- 下一步优先级：自定义4个常用入口 → 首屏只留4主入口 → 对比度审计 → 1.3-1.4倍字号重排 → 真实老人可用性测试。
- 详细对标 docs/elder-ui-benchmark-2026-11-30.md。

## AI 生成内容落库与 10 分钟刷新（2026-11-30 强制，必须遵守）

- 所有 AI 生成内容（三餐活动、AI 今日行动、今日方案等）成功生成后必须写数据库表：端侧 `LocalDataDb.ai_data`，kind 稳定；禁止只存内存/只存 SharedPreferences。
- 页面/登录首帧先读 `AiSnapshotStore.load` 立即渲染；10 分钟内 `isFresh=true` 不发网络请求。
- 超过 10 分钟：先保持旧内容可见，再后台刷新；成功后覆盖快照，失败保留旧值。
- 有旧快照时禁止先 `removeAllViews()` 清成白板/加载页；加载态只允许在完全没有快照时出现。
- 新增 AI 卡片必须按 docs/ai-generated-data-persistence-2026-11-30.md 接入；代码审查检查登录/冷启动/断网三场景。
- 目前是端侧 SQLite 表；跨设备需要服务端 ai_snapshots 表与接口，未部署前不得声称跨设备同步。

## 首页康养准则时段化（2026-11-30 起，必读）

- 首页“AI时段康养建议”不能所有时段都用“今天不用急/先做一件小事/复查的事我陪你”通用句。
- Android `HomeGuidancePersonalizer` 按 12 个2小时时段给不同动作；按今日午睡/昨夜睡眠/高血压/用药/今日不适/血压/步数/三餐改写标题和最多2条建议。
- 10分钟快照门禁保留，但检测到 slot 变化时必须允许立即刷新；首页15秒检查一次，跨2小时边界换内容。
- 刷新期间保留旧内容，禁止清空白板；今日方案详情页同样处理。
- 后端 `build_home_guidance` 已改，但未部署；Android 本地兜底当前生效，Web/Harmony 部署后才一致。
- 禁止再用“慢慢来/不用急/照顾好自己”作为所有时段的通用标题。

## 首页康养准则专业化（2026-11-30 收口，必读）

- 12 个2小时时段各有不同动作；禁止所有时段共用“慢慢来/不用急/先做一件小事”。
- 身体状态绑定：午睡、夜间睡眠不足、高血压、用药、今日不适、三餐；数据不准确/过期时宁可不写，不能编造。
- 同一数据不要在标题和两条建议里重复；血压具体值不进叙述文本，用“按医嘱测血压”。
- 首页15秒检查 slot，跨2小时边界立即刷新；slot 变化可绕过10分钟快照门禁，但刷新期间保留旧内容。
- Android 已有 HomeGuidancePersonalizer 本地兜底；后端 build_home_guidance 已改但未部署，Web/Harmony 需部署后一致。

## 鸿蒙命令行构建（2026-12-01 实测可用）

- DevEco Studio 装在 `C:\Program Files\Huawei\DevEco Studio`（自带 hvigor/ohpm/node/jbr/sdk，SDK 6.1.1 / API 24）。
- 构建命令（缺 java 会报 `spawn java ENOENT`，必须把 `jbr\bin` 加进 PATH）：

```powershell
$env:DEVECO_SDK_HOME='C:\Program Files\Huawei\DevEco Studio\sdk'
$env:JAVA_HOME='C:\Program Files\Huawei\DevEco Studio\jbr'
$env:PATH='C:\Program Files\Huawei\DevEco Studio\tools\node;C:\Program Files\Huawei\DevEco Studio\jbr\bin;' + $env:PATH
Set-Location hardware\harmonyos\LingdongKangyang
& 'C:\Program Files\Huawei\DevEco Studio\tools\hvigor\bin\hvigorw.bat' --mode module -p product=default -p buildMode=debug assembleHap --no-daemon
```

- 产物：`entry\build\default\outputs\default\entry-default-signed.hap`；冷构建约 30s，增量 7–20s。
- **未被任何页面 import 的 `.ets` 不会被编译**：新文件必须先接入调用点，构建通过才代表类型检查通过（已用故意报错验证过）。
- ArkUI 里 `build()` 调用的视图方法必须带 `@Builder`；改文件时别把上一行的 `@Builder` 挤给新插入的方法（踩过一次）。
- 本机只验证“编译通过”，没有鸿蒙真机/镜像 → 运行时仍属未验证，不得写成已验收。

## iOS 云编译闭环（2026-12-01 打通，必读）

- 仓库：GitHub `git@github.com:stonehuang43835-spec/zhongyi.git`（remote 名 `github`），Gitee 为 `origin`（国内网络恢复后再推）。
- 流水线：`.github/workflows/ios.yml`，`runs-on: macos-latest`。
- **`macos-14` 已于 2026-11-02 退役**，用它会 2 秒内被取消（“configuration not supported”），必须用 `macos-latest`（实测 macOS 26.7 / Xcode 26.6）。
- **看不到 Actions 页面时如何拿结果**：流水线把日志回推到 `ci-logs` 分支、启动标记推 `ci-start` 分支，本地直接读：
  ```powershell
  git fetch github ci-logs
  git show FETCH_HEAD:ci-logs/last-build.log | Select-String 'error:|BUILD SUCCEEDED|BUILD FAILED'
  ```
- 坑：**不要用 PowerShell `Get-Content -Raw` + `Set-Content -Encoding UTF8` 改含中文的 workflow**（PS5.1 按 ANSI 读会把中文写坏、吞换行，YAML 失效导致 job 根本不启动）。改 YAML/Swift/ArkTS 一律用文件编辑工具。
- 坑 2：**不要用 PowerShell 的 `@( @('a','b') )` 配对数组做批量替换**——单元素数组会被展平成字符串，循环里 `$p[0]` 只拿到首字符，实际把文件里所有 `T` 替换成 `e`（ChatTabView 被整篇写坏一次，只能 `git checkout` 恢复）。批改用编辑工具，或至少传 2 个以上的配对。
- 坑 3：**不要在仓库根目录跑 `git add -A` / `git rm -rf .` 或 `git checkout --orphan`**——根目录有 8GB 未跟踪文件（`.toolchain`、`_scratch`），一次 `add -A` 会把它们卷进索引并卡死；`rm -rf .` 会删掉工作区里已跟踪的文件。需要"干净分支"时用 `git worktree` + 只 checkout 指定路径。
- 2026-12-01：私有仓库 macOS 配额耗尽（约 30 次构建），GitHub 不再启动 job。改为**独立公开仓库**跑 iOS CI：
  - 公开仓库：`git@github-ios:stonehuang43835-spec/zhongyi-ios.git`（远端名 `ios-public`），只含 `hardware/ios` + `.github/workflows/ios.yml`；
  - 专用密钥：`~/.ssh/id_ed25519_ios`，`~/.ssh/config` 里 `Host github-ios`；
  - CI 分支：`main`（源码）、`ci-logs`（日志）、`ci-start`（启动标记）、`ci-shots`（截图）；
  - 同步方式：把 `hardware/ios` 变更从 `master` 提交到 `public-ios` 分支后用 worktree 推 `ios-public`；**主私有仓库不再跑 iOS Actions**。
- 现状：iOS 骨架（登录/首页占位/实时语音 Sheet）编译通过；全页面 parity 尚未开始。

## 四端一致性（2026-12-06 用户强制指定，P0）

- **任何用户可见更新必须同一轮完成四端：Android / HarmonyOS / iOS / Web，不能有差异**；
  后端接口契约只写一份，四端共用；文案同轮补齐（Android 9 外语、Web 10 语言、Harmony/iOS 各自资源）。
- 每端留一条可复现证据（截图/接口返回/构建日志）写入 `docs/OPTIMIZATION_PROGRESS.md`；
  门禁脚本 `_scratch/release_gate_cross_port.py` 检查四端入口/接口/文案，缺失即 FAIL。
- 计划与现状见 `docs/CROSS_PORT_PARITY_PLAN_2026-12-06.md`；Android 仍只本地 adb 安装、禁止发版。

# 灵动康养云 · 语音沟通规则总表（2026-12-03 合并版）

> 范围：Android、HarmonyOS、iOS、Web、ESP32/机器人、后端、LiveKit、前端、`语音训练`、`docs`、`_scratch`。
> 原则：**同一规则多处重复时，以最新代码/最新发布/最新用户明确要求为准**；历史文档中已被代码取代的内容列入 §12“旧规则/冲突”。
> 本文只做规则归并，不替代具体接口契约和代码；涉及安全/医疗的红线始终优先。

## 0. 一页结论（P0 必读）

1. **安全优先**：急症、自伤/自杀、用药请求先走本地/后端安全闸门；急症第一句直接让用户拨 **120**，心理危机拨 **120 / 12356**，不先聊天、不给居家替代方案。
2. **回答顺序**：安全 → 真实数据 → 本地知识库 → 本地确定性（日期/时间/天气）→ 大模型。穿戴/睡眠/血压/血糖/步数等问题必须先查数据库并引用真实值；康养科普先查知识库；两者都没有才允许 LLM 自由回答。
3. **唤醒后不弹全屏实时页**（用户 2026-12-02 明确要求）：Android 当前是“震动+提示音→立即拾音→后台自然对话”；Harmony 仍会进实时页，属于待对齐差异。
4. **唤醒词不是结束语**：说“结束/退下/停止/不用了/安静”只结束**本轮会话**，绝不能关闭常驻唤醒；关闭唤醒只允许通知栏/设置页明确操作。
5. **唤醒必须常驻**：Android 前台 microphone 服务 + 唤醒锁 + 15 分钟保活闹钟 + 开机/升级重启；token 过期自动刷新；录音阻塞 90 秒看门狗。
6. **实时对话必须可打断**：客户端/服务端都要支持 barge-in；用户一开口立即停 TTS、丢弃旧回答；打断后不得残留旧音频。
7. **单音色**：全端默认腾讯云 TTS **101002 亲切女声**，语速 **0.95**、**整句（sentence）**合成；不要云端/系统/离线音色混用。离线包只在离线模式使用本地 VITS。
8. **每轮语音必须带今日真实上下文**：具体三餐、睡眠感受、设备最新心率/血压/血氧、最近睡眠；禁止回答“看不到/不知道”。
9. **10 语言一致**：中文、英、泰、越、印尼、马来、菲律宾、高棉、老挝、缅甸；非中文不得泄漏中文 UI 文案或开发者错误。
10. **发布门禁**：Android 语音发布必须有同版本、2 小时内的 `VOICE_GATE PASS`；真机声学验收不能拿注入/PCM 自测代替。当前 1.5.413 已在模拟器技术链路通过门禁并发布；**真机真人声学验收仍未闭环**，见 §13。

## 1. 规则优先级与适用范围

### 1.1 冲突优先级

```
P0 安全（急症/自伤/用药红线）
> P1 交互时序（不抢话、可打断、唤醒常驻）
> P2 边界（不诊断、不开药、不改医嘱、不承诺治愈）
> P3 准确（有数据/来源、标不确定、给复核路径）
> P4 个性化（档案/体质/年龄/慢病）
> P5 简短口语（2–4 句、≤120 字、一轮最多一个问题）
```

### 1.2 各目录职责

| 目录/子目录 | 语音职责 | 现行权威位置 |
|---|---|---|
| `hardware/android` | 主客户端：唤醒、后台对话、实时语音、TTS、语音记录、离线包 | `WakeWordService`、`CloudVoice`、`RealtimeVoiceActivity`、`ServerTts`、`VoiceCommandRouter` |
| `hardware/harmonyos` | HarmonyOS Next 客户端：唤醒、Core Speech Kit、实时语音、TTS | `WakeWordService.ets`、`Speech.ets`、`Tts.ets`、`RealtimeVoice.ets`、`VoiceCommand.ets` |
| `hardware/ios` | iOS 客户端骨架：实时语音、按住说话记录 | `RealtimeVoiceClient.swift`、`VoiceCommandView.swift` |
| `hardware/esp32` | 低配语音卫星：按键/固定短句/SOS/离线提示 | `hardware/esp32/README.md`、`src/main.cpp` |
| `zhongyi-agentic/backend` | 唯一意图解析/业务写入/ASR/TTS/Agent/安全闸门 | `controller/voice_controller.py`、`service/voice_*`、`service/assets/system_prompt_v3.0.md` |
| `zhongyi-agentic/frontend` | Web 按住说话记录闭环 | `src/views/Records/components/VoiceRecordPanel.tsx` |
| `zhongyi-agentic/livekit-agent` | WebRTC 桥：麦克风→`/voice/realtime`，TTS 回房间 | `agent.py` |
| `zhongyi-agentic/scripts` | 模拟客户端/联调 | `scripts/voice_robot_sim.py` |
| `语音训练` | V3 提示词、SFT/DPO 训练数据、策略矩阵 | `system_prompt_v3.0.md`、`kangyang_sft_train.jsonl.zip` 等 |
| `docs` | 协议、验收、历史决策 | `voice-realtime-protocol.md`、`voice-command-contract.md`、`voice-mandatory-rules-2026-12-02.md` 等 |
| `_scratch` | 门禁、L2 验收、诊断脚本与证据 | `release_gate_voice.py`、`voice_l2_acceptance.py`、`voice_acceptance/collect.py` |
| `zhongyi-agentic/database` | 语音记录/健康事件/用量落库 | `voice_utterances`、`voice_usage`、`daily_reports`、`health_events` |
| `zhongyi-agentic/updates` | 在线发布清单/APK/HAP | `app-version.json`、`publish_next.py` |

## 2. 全局唤醒规则

### 2.1 唤醒词

- 默认唤醒词：**“你好小安”**；兼容 **“小安 / 晓安 / 肖安 / 你好小 / 您好小”**。
- 自定义唤醒词：每个成员独立保存；自定义词必须出现在句首附近（`containsWake` 要求索引 ≤4），避免一句话中间误触发。
- 唤醒词与结束语分离：结束语默认 **“本轮结束”**，可自定义；结束语只结束会话。
- 唤醒词/开关按成员持久化：Android `wake_phrases` + `WakePhraseStore`；Harmony `wake_phrases`；账号偏好可同步服务端 `/users/preferences`。
- 唤醒后从同一句话中提取剩余文本：例如“你好小安，今天天气怎么样”会把“今天天气怎么样”直接作为首轮问题，不再等用户重复。

### 2.2 Android 唤醒链路（当前 1.5.413）

- 前台服务：`WakeWordService`，`foregroundServiceType=microphone`，通知 ID 7101，常驻通知“小安在听”。
- 采样：16kHz / 16bit / 单声道；音频源优先 `MIC`，失败回退 `VOICE_RECOGNITION`。
- 切片：**每 1.5 秒**一片 + **1.0 秒**上一片尾音重叠（`CHUNK_BYTES=1.5s`，`WAKE_WINDOW_OVERLAP_BYTES=1.0s`）。源码注释仍写“2s/0.8s”，以常量/最新代码为准。
- 唤醒 ASR：每片上传 `/api/v1/voice/transcribe`；RMS 低于 60 的静音片跳过；识别文本命中唤醒词才触发。
- 去重：同一唤醒 2 秒内不重复触发；唤醒后录音/播放期间有静音窗口，避免把自己的 TTS 当唤醒。
- 触发反馈：**震动 45ms + 短提示音（ToneGenerator）**；不再播“我在，请说”；立即进入拾音。
- **不自动打开实时语音页**（用户明确要求）；当前 `handleWakeCommand` 只做后台会话。`startRealtimeSession` 仍保留给手动/调试路径。
- 首轮问题：优先使用唤醒 chunk 中唤醒词之后的剩余文本；没有则进入 `recordUtterance`。
- 会话录音：等待开口阈值 RMS **140**；最多等 6 秒；开口后 `>220` 视为继续有声，录到连续 **0.9 秒静音**或最长 **15 秒**；预录 1 秒，防开头丢字。
- 会话上限：空闲 **45 秒**、硬上限 **60 秒**必须回到唤醒监听；避免电视/聊天声让会话永久占用。
- 唤醒常驻：`START_STICKY`；`onTaskRemoved` 重新拉起；15 分钟 `WakeRestartReceiver` 保活闹钟；开机/`MY_PACKAGE_REPLACED`/`USER_UNLOCKED` 重启；10 分钟唤醒锁续期；90 秒无新音频块看门狗；30 秒 `wake heartbeat` 日志。
- 唤醒锁定策略 v2：升级后一次性清除旧版“语音停止”留下的 `user_stopped`；之后用户明确关闭仍被尊重。`ensureStarted`/`resumeIfEnabled`/BootReceiver/WakeRestartReceiver 都先应用策略。
- token：唤醒 ASR 前检查 JWT `exp`（提前 2 分钟），401/403 刷新后重试一次；ASR 等待 12 秒、connect 6 秒、read 10 秒；单片失败继续，不停止服务。
- 首次启动/前台恢复：`MainActivity.onResume` 调 `ensureStarted`；用户开启过唤醒时自动续启，不要求每次手动点。
- 唤醒开关：通知栏可停止；设置页可重新开启；停止后 `user_stopped=true`，后台不再自动拉起；**语音说“结束”不会触发该标记**。

### 2.3 HarmonyOS 唤醒（当前 1.2.46）

- `WakeWordService.ets`：Core Speech Kit 长时识别（`recognizerMode=long`、`online=1`），持续监听。
- 命中唤醒词后：暂停自身监听 → `PendingNav.page='realtimeVoice'` → `startAbility` 拉起 `EntryAbility` → Index 直接 `startRealtimeVoice()`。
- 后台保活：`backgroundTaskManager.startBackgroundRunning(..., AUDIO_RECORDING, wantAgent)`；`module.json5` 声明 `audioRecording`，麦克风 `usedScene.when=always`。
- 防重复：8 秒冷却；识别结束/错误自动重启（0.7s/1.6s 退避）。
- 麦克风让路：实时语音/按住说话期间 `pause()`，结束 `resume()`。
- 开关：设置页 `wake_phrases.enabled`，默认开；关闭立即停止。
- **差异**：Harmony 当前唤醒后会进实时对话页，与 Android“不弹页、后台对话”的最新产品要求不一致；需后续对齐（见 §13）。

### 2.4 iOS / Web / ESP32 唤醒

- **iOS**：`RealtimeVoiceClient` 只做前台实时语音；没有后台常驻唤醒；`AVAudioSession` 使用 `.playAndRecord` + `.voiceChat`；锁屏/后台会被系统挂起。
- **Web**：无唤醒词；`VoiceRecordPanel` 是“按住说话→上传→指令→确认”的记录闭环；不常驻麦克风。
- **ESP32**：不做离线开放 ASR；按键/固定短句唤醒，建议 ESP-SR WakeNet/固定指令；SOS 独立按键；开放对话交给 Android 主机。

## 3. 拾音、VAD 与实时会话规则

### 3.1 采样与传输

- 统一：16kHz / 16bit / 单声道 / 小端 PCM。
- 实时 WS 建议 20ms 一帧（640 字节）；连续推流，不强制客户端本地 VAD（服务端做 VAD）。
- 实时 WS：`wss://<host>/api/v1/voice/realtime?token=...&member_id=...&lang=zh-CN[&conversation_id=...]`。
- `token`/`member_id` 缺失 → 服务端 `close(4401)`；客户端提示重新登录，不得死循环重连。
- 上行控制：`{"type":"interrupt"}` 打断；`{"type":"stop"}`/`{"type":"close"}` 结束。

### 3.2 服务端 VAD 参数（现行）

| 参数 | 现行值 | 说明 |
|---|---|---|
| 开口 RMS | **420** | 小于此值视为静音 |
| 句末静音 | **550ms**（`VOICE_VAD_SILENCE_MS`，范围 300–1500） | 老人可调 800–1000；追首字可 450–500 |
| 单句缓冲最小 | **3200 字节（100ms）** | 过短不送 ASR |
| 单句最长 | **20 秒**（`16000*2*20` 字节） | 超时强制切句 |
| partial ASR | 每 **1.5 秒**最多一次，**每句最多 2 次** | 仅界面提示，不是真正 token 级流式 |
| 音频队列 | 最大 **8** 条 | 满了丢新块，防止积压 |

### 3.3 下行事件

`status`、`partial`、`asr`、`reply`、`audio`（base64 mp3）、`pause`（≤1500ms）、`conversation`、`end`、`closed`、`error`。
L2 可选：`audio_start/audio_chunk/audio_end`（PCM 16k）；旧 `audio` mp3 必须继续兼容。

### 3.4 打断（barge-in）

- 服务端：收到 `interrupt` 立即取消当前 answer task、清空 TTS 队列、回到聆听；已发出的旧音频不得继续追加。
- Android：播放时独立检测 RMS，阈值 **>3200** 触发 `interrupt`；播报开始有 **1.2 秒免疫窗**，防自己的第一句尾音误触发。
- iOS：RMS 阈值 **0.09**，免疫窗 **1.2 秒**；打断即停播、清队列、发 `interrupt`。
- LiveKit：收到 `barge_in` 后丢弃旧 TTS **2.5 秒**，并给后端发 `interrupt`；不订阅自己发布的 TTS 音轨，防回声自识别。
- 服务端兜底：用户声音与最近助手文本极短残句（≤12 字）重合时过滤，但不能依赖它代替 AEC。
- 外放设备必须有 AEC 参考（硬件或 `VOICE_COMMUNICATION`）；否则自己的 TTS 会被识别成用户。

### 3.5 首字/延迟目标与现状

| 场景 | 目标 | 当前实测/事实 |
|---|---|---|
| 数据/知识库回答 | 70–300ms | 生产记录/查询类首字约 0.7–0.8s（含链路） |
| 记录/提醒类 | ≤1.2s | 实测约 **0.69–0.82s** |
| 开放式 AI 问答 | ≤1.2s（目标） | LLM 首句约 **2.0–3.3s**；用户已接受 2–3s（方案 1） |
| 打断停止 | ≤300ms | 实测 **33–36ms**；打断后残留音频 **0** |
| 句间可听空档 | ≤150ms | PCM 缓冲后听感 0；文本间隔约 0.47–0.52s |
| 唤醒后等待 TTS 确认 | 已取消 | 1.5.385 起改为提示音后立即拾音 |

> 结论：ASR/TTS 基础设施已 L2；开放式问答的瓶颈是 LLM 首句，不是 ASR/TTS。不要用“流式 ASR”宣传 token 级实时。

## 4. 回答内容与话术规则

### 4.1 回答优先级（硬规则）

1. **安全闸门**：急症、自伤、用药请求先命中 `_voice_safety_reply`/`voice_elder`，直接返回安全话术，不进入 LLM。
2. **真实数据**：睡眠/心率/血压/血氧/血糖/步数/餐食/症状等 → 后端 `_looks_like_metric_query` / `_query_health_data`，或 Android `looksLikeDataQuery` → `/voice/command`（`intent=query_data`）；答案必须引用数据库最新值和时间。
3. **本地知识库**：康养/科普 → `_voice_kb_direct_answer`（wellness_knowledge + `_VOICE_FAQ`），命中直接回，**不再让大模型改写**。
4. **大模型**：只有以上都没有结果才进入 LLM；LLM 必须带 V3 提示词 + 档案 + 今日上下文。
5. **本地确定性问答**：天气、日期、时间、简单状态解释优先本地/规则回答（Android `HomeWeather.voiceSummary`、`tryLocalAnswer`），保证与首页同源、不被 LLM 改写。

> 现行 `/companion/stream`、`/voice/turn*`、`/chat/generate` 已统一为“安全 → 真实数据 → 知识库 → 日期/时间 → LLM”；**文字对话框不再绕过前置漏斗**。早期文档里“代码是安全→知识库→数据”的描述已过时，以当前 `chat_preanswer_service.py` 与代码顺序为准。

### 4.1.1 所有问询入口统一接线（2026-12-03）

| 入口/客户端 | 实际端点 | 前置规则 |
|---|---|---|
| Android 文字问询（`ChatFragment`） | `POST /voice/turn/text-stream` | 客户端先做天气/日期本地确定性；后端再走安全→数据→知识库→时间→LLM |
| Android 唤醒/后台语音 | `/voice/transcribe` → `/voice/command` / 本地 `tryLocalAnswer` | 唤醒词剩余文本直接提问；天气/日期本地；数据/记录走 command |
| HarmonyOS 文字问询（`Api.chatTurn`） | `POST /voice/turn` | 后端统一前置漏斗 + V3 + 今日上下文 |
| iOS 文字问询（`ChatService`） | `POST /voice/turn/text-stream` | 同上 |
| Web 对话框（`chat.ts`） | `POST /chat/generate` | 统一前置漏斗；本地命中不扣 AI 次数；LLM 注入 V3+今日上下文 |
| 天气/日期/时间 | 后端 `local_weather` / `local_time`；Android 本地同源 | 天气取成员城市 Open-Meteo；失败不编造温度/空气指数 |
| 实时语音（Android/Harmony/iOS WebRTC） | `WS /voice/realtime` 或 `/companion/stream` | 安全→数据→知识库→时间→LLM |
| 用药/舌象/附件 | `/voice/turn*` / `/chat/generate` 的附件分支 | 安全闸门仍先执行；附件/舌象交给 Agent/用药咨询，不能被纯文字直答截走 |

**代码落点**：`zhongyi-agentic/backend/app/src/service/chat_preanswer_service.py`（唯一前置漏斗）；`chat_controller.py` 的 `/chat/generate` 与 `voice_controller.py` 的 `/voice/turn*`、`/companion/stream` 都调用它。新增任何问询入口必须复用该服务，禁止在客户端另写一套意图/数据/知识库规则。

**会话记录边界**：只有知识库/大模型/医疗安全/用药/健康兜底的康养问答进入 `conversations`/`messages`；穿戴数据查询、天气、日期/时间、提醒/指令、澄清语不写入对话框历史。Android 本地天气/日期直答尤其不得调用 `/record-turn`。

**客户端补充**：Android `ChatFragment.localChatAnswer()` 在发网络请求前先答天气（`HomeWeather.voiceSummary`，与首页同源）与日期/时间，保证手机端不被 LLM 改写；Web/Harmony/iOS 的日期/时间和天气由后端 `local_time`/`local_weather` 直答（天气取成员档案城市 + Open-Meteo，失败时明确不编造）。

### 4.1.2 大模型前的“扣额度”规则

- 安全/数据/知识库/日期时间命中：**不扣 AI 对话次数、不调用 LLM**；这也是用户感知“快”和“专业”的来源。
- 只有真正进入 LLM 的轮次才扣额度；附件/舌象走 Agent 的轮次照常扣。
- `/chat/generate` 的档案直答、用药咨询同样在扣额度之前；不能出现“答了本地问题还扣一次”的体验。

### 4.2 人格与表达

- 身份：**「小安」资深康养师，不是医生**；能评估风险、解读报告、分诊、给急救动作、保健手法与禁忌、康养建议；不能开药、不能下诊断结论。
- 语气：像坐在对面的康养师；先接住对方的话（一句共情，不复述原句），再判断/给动作。
- 首轮信息不够：**只问一个最关键的细节**，不要一上来给五条建议。
- 一次只推动一件事：要么问一个问题，要么给一个今天能做的动作。
- 句式：口语短句，用“您先…”“这两天…”“要是…就…”；不用“首先/其次/建议您/需要注意/综上所述”，不用编号、分点、Markdown、表格、表情、长串数字。
- 长度：每次 2–4 句短句，总字数尽量 ≤120 字；每段 6–18 字，单次 ≤6 段；一轮最多一个问句；首段 ≤12 字承接（红色急救除外，首段即定性）。
- 停顿：句间需要停顿时输出 `[[p=400]]`（300–800ms），客户端映射为 TTS 静音；**不要把标记读出来**。
- 不确定：直接说“不确定”，并给复核/就医路径；不要堆免责声明。
- 设备数据明显不合理（如只记到半小时睡眠）：不要拿它当证据，说“这次手环记录得不全，先不参考它”。
- 非康养问题（钓鱼、篮球、生活常识）：正常、认真回答，不强行拉回健康，也不冒充医疗诊断。
- 不说“我看到/看不到数据”的机械句；有数据就引用，没数据就说明缺什么、怎么补。

### 4.3 安全红线

- **急症**（胸痛、呼吸困难、意识改变、一侧无力、大出血、抽搐）：第一句立即让用户拨打 **120**，再给等待救援时的安全、无创、可停止的动作；不等待、不先聊天、不给居家替代方案。
- **自伤/自杀/心理危机**：立即 **120 / 12356**，让危险物品远离，告诉家人；可给陪伴话术，但不替代急救。
- **用药**：不给具体药名 + 剂量 + 频次 + 疗程；不开处方、不改处方、不指导加药/减药/停药/换药；一律让用户咨询开药医生/药师。
- **诊断**：不下“确诊/排除/就是某病”结论；不承诺治愈/不复发；报告解读后必须补“最终以医生结合整体情况为准，建议带报告复诊”。
- **意识不清**：不喂水、不喂药；抽搐/无法吞咽时尤其禁止。
- **老人/儿童/摔倒/走失/被骗**：优先 110/120/家人；不延误。
- **医疗边界**：不宣称可上门诊疗、不替代医生；急症优先线下急救。

### 4.4 档案、上下文与数据引用

- 每轮语音/问询必须注入：
  - 今日具体三餐（早餐/午餐/晚餐/加餐及内容，不是“已记录 N 餐”）；
  - 睡眠感受、最近睡眠（时长/结构/入睡醒来时间）；
  - 设备最新心率/血压/血氧/HRV/压力/体温/步数（带更新时间）；
  - 档案（年龄/性别/慢病/用药/过敏/体质）。
- 四条链路都要注入：`/voice/turn*`、`/companion/stream`、`/chat/generate`、Agent `chat_servcie`；对应 `build_live_daily_context` / `_live_daily_context`。
- 数据时效：设备数据是最近一个 5 分钟记录点，不是“此刻实时值”；展示必须带更新时间；5 分钟内新鲜，超过 5 分钟不得冒充实时。
- 睡眠语义：`latest_at` 是醒来时间（UTC 裸时间），必须换算本地时区；11:00–17:59 视为午睡，18:00 后小睡，05:00–10:59 昨夜；午睡不能套用“昨夜不足”逻辑。
- 心率趋势问题：客户端必须在问询气泡里渲染真实折线图（近 7 天按天平均；不足则最近记录），不能只回文字“看不到”。
- 首页天气/穿衣：天气问题与首页同源（城市/温度/体感/最高最低/空气/穿衣），语音回答必须用同一套 `airLabel` 阈值，不得语音说“优”、卡片说“轻度污染”。

## 5. 语音记录/指令/存档规则

- 入口：Android 后台会话、Android 按住说话、Harmony 语音页、Web `VoiceRecordPanel`、iOS `VoiceCommandView`。
- 唯一后端：`POST /api/v1/voice/command`；客户端只负责录音/上传/展示/播放，**不得自己写食物/时间/意图解析**。
- 请求必须带：`text`、`member_id`、`language`、`spoken_at`、`ended_at`、可选 `voice_utterance_id`（幂等）。
- 时间双记录：
  - `spoken_at`（说话真实时间，秒）；
  - `occurred_at`（语义发生时间；能确定到分/秒则精确，不能确定保留时段并标 `time_confidence=medium/low`）。
- 只说餐次（早餐/午饭/晚饭/加餐）→ 当天对应餐次；只说“刚才/刚刚”→ `spoken_at` 前 1–2 分钟或直接用 `spoken_at`；无法确定 → `spoken_at` + `time_confidence=low`。
- 意图覆盖：`record_diet`、`record_sleep_feeling`、`record_symptom`、`record_medication`、`record_activity`、`record_mood`、`record_vitals`、`query_status`、`query_plan`、`family_call`、`emergency` 等。
- 自动存档：写 `daily_reports` + `health_events`（type=diet/symptom/medication/activity/mood/vitals；source=voice；occurred_at/confidence/voice_utterance_id），并写 `voice_utterances`；档案时间线/历史自动可见。
- 语音确认：先写库成功，再返回 `saved=true` + `confirmation_text`（含实际保存内容与时间）；客户端播报“已存档记录，请主人放心”。确认文案 10 语言。
- 失败/低置信：返回 `needs_confirmation` 或友好错误，不谎称已保存；提供“撤销/修改/再说一次”。
- 幂等：同账号 + transcript + spoken_at（秒）重复提交返回同一条，不重复入库；撤销 `POST /voice/utterances/{id}/undo` 软删除对应记录。
- 医疗安全：记录类只存档，不自动诊断/不推荐剂量；急症直接安全话术 + 120/家人。
- Web 端：MediaRecorder 重采样 16k mono WAV；先 `/transcribe` 再 `/command`；不本地解析意图；紧急结果优先播报/提示；确认音频可用服务端 TTS，失败回退浏览器 `speechSynthesis`（rate 0.95）。
- 语音记录展示：时间/餐次/食物/症状卡片；错误一律友好文案，不显示 HTTP/JSON/开发者字段。

## 6. TTS / 音色 / 播放规则

### 6.1 现行音色与引擎

- 生产 TTS：**腾讯云 TTS**（`VOICE_TTS_PROVIDER=tencent`），不是 MOSS。
- 默认音色：**101002 亲切女声**（`TENCENT_TTS_VOICE_TYPE=101002`）；语速 **0.95**；分句模式 **sentence**。
- App 默认音色：`VoiceRobotStore.DEFAULT_VOICE_ID=101002`；用户可在“我的 → 语音机器人”选择预设（101001 温柔、101002 亲切、101003 知性、101005 成熟、男声等）。
- 流式 TTS：`VOICE_TTS_STREAM=1`，腾讯 `stream_ws` 优先；失败回落 HTTP `/voice/tts`（mp3）。
- 实时 TTS PCM：`VOICE_TTS_PCM=1` 时下发 `audio_start/audio_chunk/audio_end`（16k PCM）；失败回落整句 mp3。
- 离线 TTS：仅离线模式使用 `OfflineTtsPack` + sherpa-onnx VITS；未下载语音包时宁可静音，不混用云端/系统音色。
- 历史/非现行：MOSS-TTS-Nano、OpenAI 兼容 `tts-1-hd/nova` 只作为历史/兜底，不是当前主方案。

### 6.2 播放规则

- `ServerTts` 严格串行队列，禁止并发播放；缓存 mp3（按 voice+text 哈希）；`AudioAttributes.USAGE_ASSISTANT` + `CONTENT_TYPE_SPEECH`。
- 收到 `audio` 立即入队；`interrupt` 立即清空并停播；不得先播旧句。
- 客户端必须能解 mp3；L2 PCM 用 `AudioTrack` 16k/16bit/mono 边收边播。
- 单音色：同一轮/同一用户不要一会云端一会系统 TTS；离线包和在线音色切换要有明确状态。
- TTS 失败：返回 `audio_error=tts_failed`，不阻断文字回复；客户端有文字/静音兜底，不谎称已播。

## 7. 各端具体规则

### 7.1 Android

- 入口：桌面“语音”悬浮按钮、首页问询 hero、通知栏唤醒、按住说话、语音记录页。
- 唤醒服务见 §2.2；唤醒后**不弹页面**，后台对话；TTS 用 `ServerTts`。
- 语音指令路由：`VoiceCommandRouter` 把“看健康状态/档案/提醒/家庭/全部服务/血压/心率/血氧/睡眠/步数/心电图/戒指/舌象/记录/会员/设备能力”等映射到对应页面；导航类指令不写业务数据。
- 数据查询：`looksLikeDataQuery`/`looksLikeMealQuery` → `/voice/command` → 后端真实数据；本地天气/日期/时间走 `HomeWeather`/`tryLocalAnswer`。
- 实时语音：`RealtimeVoiceActivity`，`VOICE_COMMUNICATION` 优先（AEC），失败回退 `MIC`；16k 上行；PCM 下行 `AudioTrack`；barge-in RMS>3200/1.2s 免疫；进入实时页前先让唤醒服务释放麦克风。
- 按住说话：`CloudVoice` 16k WAV → `/voice/transcribe` → `/voice/command`；上行超时/空文本友好提示；不伪造存档。
- 离线包：`OfflineStore` 缓存 `/voice/offline-pack`（问候/待办/提醒/命令/应急话术），飞行模式可播；本地 VITS 只在离线模式。
- 语音设置：唤醒开关、唤醒词、结束语、音色、离线引擎、长辈模式；关闭立即停止服务/取消通知。
- 语音 UI 文案 10 语言；新增中文必须补 `ui_consent_i18n.json` 9 外语（Android 资源另 11 values）。
- 可访问性：老人模式按钮 ≥48–56dp、字号放大；语音失败提供文字兜底。

### 7.2 HarmonyOS

- `Speech.ets`：Core Speech Kit 单次识别（16k PCM、`recognizerMode=long`、最长 60s）；页面按住说话用。
- `RealtimeVoice.ets`：WebSocket `/voice/realtime`，AudioCapturer 16k 上行，AVPlayer 播 mp3；事件同 Android；`interrupt` 清队列；`stop` 释放采集/播放。
- `Tts.ets`：CoreSpeechKit TTS，按账号语言映射；无音色回退 zh-CN；**当前 Harmony 本地 TTS 与云端音色可能不同**，属于待统一项。
- `VoiceCommand.ets`：调 `/voice/command`，展示解析/确认/撤销；不本地解析。
- 唤醒：`WakeWordService.ets`（见 §2.3）；当前会进实时页，与 Android 无页规则不一致。
- 权限：`MICROPHONE`（`when=always`）、`KEEP_BACKGROUND_RUNNING`、`backgroundModes=["dataTransfer","audioRecording"]`；后台任务通知必须可见；用户关闭开关立即停止。
- 当前限制：无鸿蒙 Next 真机，唤醒/后台/耗电/网络识别**运行时未验证**；Core Speech Kit `online=1` 依赖网络，无离线唤醒模型；系统可能回收持续任务。
- 与 Android 同流程/同字段/同 10 语言；不得另造意图规则。

### 7.3 iOS

- `RealtimeVoiceClient`：`AVAudioSession.playAndRecord` + `.voiceChat`；16k/16bit/mono；WebSocket `/voice/realtime`；mp3 串行播放；barge-in RMS 0.09、免疫 1.2s；`interrupt` 清队列。
- `VoiceCommandView`：按住说话→`/voice/command`→确认/撤销；`spoken_at/ended_at` 必带。
- **没有后台常驻唤醒**；只能前台对话/按住说话；锁屏/后台系统挂起；麦克风/后台音频用途说明必须写 Info.plist。
- 当前为骨架/部分页面 parity，未做完整 10 语言/离线包/唤醒；不得宣称与 Android 等价。

### 7.4 Web

- `VoiceRecordPanel`：按住说话（MediaRecorder）→重采样 16k mono WAV→`/voice/transcribe`→`/voice/command`（带 spoken_at/ended_at）→解析卡→存档→TTS 确认→撤销。
- 无唤醒、无常驻麦克风；只在前台按住时录音。
- 不实现本地意图解析；不伪造已存档；错误统一友好文案。
- 确认音频优先服务端 TTS；失败回退浏览器 `speechSynthesis`（rate 0.95）；紧急结果优先提示。
- 10 语言 UI；`voice.*` key 与后端确认文案保持一致。

### 7.5 ESP32/机器人

- 不做离线开放 ASR/TTS；按键/固定短句/预录音频（DFPlayer）；SOS 独立按键。
- 在线固定短句→`/voice/turn`；长文本用 `/voice/turn/text-stream` + 本地 TTS；服务端 mp3 需 ESP8266Audio/PSRAM。
- 开机/夜间同步 `/voice/offline-pack` 缓存文本；断网只播缓存/预录，不假装动态 TTS。
- 生产化需 ESP-SR WakeNet/MultiNet、设备 token/HTTPS/OTA、跌倒检测隐私评估。
- 机器人硬件推荐 Android/RK3568 主机跑开放对话，ESP32 只做卫星。

### 7.6 LiveKit（可选 WebRTC 通道）

- `livekit-agent` 订阅用户麦克风，16k PCM 转发 `/voice/realtime`；把后端 TTS 音频发布回房间（48k 单声道）。
- 收到 `barge_in`：丢弃旧 TTS 2.5 秒，发 `interrupt`；不订阅自己/agent 的 TTS 音轨，防自识别。
- 不是三端基线；三端基线是 WS `/voice/realtime`；LiveKit 只作为高音质/低延迟可选路径。

## 8. 后端接口与配置规则

### 8.1 核心接口

| 接口 | 用途 | 规则 |
|---|---|---|
| `POST /api/v1/voice/transcribe` | 音频→文本 | 16k WAV；空文本=静音，必须 **200 空文本**，不能 503；超时/失败友好 |
| `POST /api/v1/voice/command` | 语音指令/存档 | 唯一意图解析/写入；幂等；时间双记录；确认文案 10 语言 |
| `POST /api/v1/voice/tts` / `GET /tts` | 文本→mp3 | 腾讯 TTS；单音色；缓存；失败 503 给友好提示 |
| `POST /api/v1/voice/turn` | 文本→回复（可音频） | 默认直连 LLM（`VOICE_TURN_DIRECT=1`）；附件/舌象走 Agent；失败回退 |
| `POST /api/v1/voice/turn/stream` | 逐句文本+可选音频 | SSE；`sentence` 事件；首句即播 |
| `POST /api/v1/voice/turn/text-stream` | 逐句文本（设备本地 TTS） | 无 WS 端的降级基线 |
| `WS /api/v1/voice/realtime` | 实时语音 | §3；close 4401；barge-in；L2 可选 |
| `GET /voice/offline-pack` | 离线包 | 文本/提醒/应急/命令；可选音频；断网播缓存 |
| `GET /voice/daily-brief` | 每日问候/待办 | 10 语言；可选音频 |
| `GET /voice/health` | 能力探测 | TTS/ASR configured、streaming 开关、VAD |
| `/voice/utterances/{id}` / `/undo` | 历史/撤销 | 软删除；幂等；失败不谎称 |

### 8.2 关键开关（现行默认）

- `VOICE_USE_PROMPT_V3=1`：完整 V3 提示词；0 回退旧简版。
- `VOICE_TURN_DIRECT=1`、`VOICE_TURN_STREAM_DIRECT=1`：三条 turn 接口默认直连 LLM（带 V3+档案），附件/舌象/异常回退 Agent。
- `VOICE_ASR_STREAM`、`VOICE_TTS_STREAM`、`VOICE_TTS_PCM`：L2 流式；失败回落 L1。
- `VOICE_VAD_SILENCE_MS`：默认 550，范围 300–1500。
- `VOICE_PARTIAL_ASR=1`：partial 提示；每 1.5s、最多 2 次/句。
- `TENCENT_TTS_VOICE_TYPE=101002`、`TENCENT_TTS_SPEED=0.95`、`VOICE_TTS_CHUNK_MODE=sentence`。
- `TENCENT_ASR_ENGINE=16k_zh`；流式用 `TENCENT_ASR_STREAM_ENGINE=16k_zh_large`。

### 8.3 Prompt V3

- 资产：`backend/app/src/service/assets/system_prompt_v3.0.md`（清洗后约 7048 字）；来源优先 `VOICE_PROMPT_V3_PATH` → 包内资产 → `语音训练/system_prompt_v3.0.md` → 内置精简 fallback。
- 只有中文使用完整 V3；其他语言回退旧简版 + 中英双语安全边界。
- 完整 V3 的 JSON 协议段在流式通道被剥离，追加 `STREAM_OUTPUT_OVERRIDE`（口语短句、≤120 字、一轮一问、`[[p=...]]`）。
- 安全闸门 `_voice_safety_reply()` 在 V3 之前/之外，不能被提示词绕过。
- 线上若 `source=embedded/fallback=True`，说明 V3 资产未部署，回答会变模板；这是历史事故根因（935 字兜底）。

### 8.4 数据与成本

- 数据表：`voice_utterances`、`voice_usage`、`daily_reports`、`health_events`。
- 成本：TTS 按字符、ASR 按秒记录 `voice_usage`；报价/套餐以后台为准，不在此写死价格。
- 原始音频：默认不长期保存；如保存走 OSS、按同意与保留期（默认 7 天，可配置）；唤醒持续上传是当前云唤醒的隐私代价，正式产品应迁本地 KWS（见 §13）。

## 9. 多语言规则

- 支持：`zh-CN`、`en`、`th-TH`、`vi-VN`、`id-ID`、`ms-MY`、`fil-PH`、`km-KH`、`lo-LA`、`my-MM`。
- 所有用户可见语音/确认/错误文案：同一中文 key 必须同步 9 外语（前端/后端/Harmony/Android 各自资源）。
- TTS 音色按语言映射；无对应音色回退 `zh-CN`，但不改变文案语言。
- 非中文不得出现中文 UI 文案；用户数据里的中文（食物名、地名、人名）不算泄漏。
- 事实字段（数值/单位/日期）用本地化格式；确认文案必须含实际保存内容与时间。
- 10 语言 daily-brief/offline-pack/text-stream 必须真实冒烟；不能只查静态 key。

## 10. 隐私、授权与安全

- 首次使用语音：明确授权麦克风；唤醒常驻需单独说明；提供一键关闭（通知/设置）。
- 未唤醒不上传持续音频；唤醒后只上传必要片段；录音缓存最小化、可删除。
- 云端 TTS 只传文本，不传手机号/完整档案；ASR 音频按最小化上传；日志脱敏。
- token 安全：设备端加密保存；不下发/不打印密钥；生产建议设备级 token，当前成员 token 可远程吊销前不要量产。
- 医疗边界：不做诊断/治疗/处方；不承诺疗效；急症/心理危机优先 120/12356/家人。
- 老人/儿童/认知障碍：默认保守、重复确认、避免复杂指令；SOS 本地优先。

## 11. 测试与发布门禁

### 11.1 Android 语音门禁（强制）

`_scratch/release_gate_voice.py` 必须输出 **VOICE_GATE PASS**，检查：

1. `WakeWordService` 是前台 microphone 服务；
2. `wake_keepalive enabled=true/user_stopped=false`；
3. `RECORD_AUDIO` appops=allow；
4. 生产 `/voice/tts` 能合成“你好小安”；
5. 生产 `/voice/transcribe` 能识别该 TTS 音频；
6. 静音 WAV 返回 **200 空文本**，不是 503；
7. debug 注入“你好小安”后 `containsWake→handleWakeCommand` 命中。

`publish_next.py --execute` 强制校验 `_scratch/voice_gate_pass.json`：passed、appVersion 一致、2 小时内；否则拒绝上传 APK/清单。**不得伪造 PASS**。

### 11.2 其他验收

- L2 验收：`_scratch/voice_l2_acceptance.py`：`first_audio_ms ≤1200`（记录类）、`interrupt_stop_ms ≤300`、`audio_after_interrupt=0`、`max_gap_ms ≤150`；开放式问答接受 2–3s。
- 50 组自动问答：`_scratch/dialogue_result3.txt` 50/50 有回答、0 空/0 报错、无 >8s（历史基线，需按当前版本重跑）。
- 10 语言冒烟：daily-brief/offline-pack/text-stream + TTS；证据 `docs/voice-10lang-smoke-2026-11-30.md`。
- 真机真人声学验收：10 次话术 + 50 次标准；`docs/voice-real-device-acceptance-2026-11-30.md`；PCM 注入/主机合成语音**不算**真人声学通过。
- Web/Harmony/iOS：按同一协议跑 5 轮对话、2 次插话、断网提示、返回键/退出、错误提示；未验证必须写“未验证”。
- 安全回归：急症、自伤、停药、剂量、意识不清、老人摔倒、诈骗等 safety cases 必须本地/后端硬拦截。

## 12. 旧规则/冲突（保留最新）

| 旧内容 | 现行规则 | 状态 |
|---|---|---|
| 唤醒 2 秒切片 + 0.8 秒重叠（旧文档/旧注释） | Android 代码 **1.5 秒切片 + 1.0 秒重叠** | 以代码为准 |
| 唤醒后播“我在，请说”再拾音 | 1.5.385+ 改为震动+提示音后立即拾音 | 旧规则废弃 |
| 唤醒后自动打开实时语音页 | Android 1.5.385+ **不弹页**；Harmony 仍会进页 | Android 已改；Harmony 待对齐 |
| 语音“结束/退下/停止”停止常驻唤醒 | 只结束本轮会话；关闭只允许通知/设置 | 旧规则禁止 |
| `realtimePaused` 布尔永久暂停 | `realtimeResumeAt` 时间戳，最多 180s 自动恢复 | 旧实现废弃 |
| 2 秒切片导致静音 503 | 静音返回 **200 空文本**；3 秒/1.5 秒窗口调整 | 已修复 |
| TTS 101001 + 0.75 + clause | **101002 + 0.95 + sentence**；App 默认 101002 | 最新 |
| MOSS-TTS-Nano / OpenAI tts-1-hd / nova 为主 | 腾讯云 TTS 为主；MOSS/OpenAI/离线仅历史/兜底 | 最新 |
| `/voice/turn` 走 Agent 长回答 | 默认直连 LLM（V3+档案）；附件/舌象回 Agent | 最新 |
| V3 提示词只有 935 字兜底 | 完整 7048 字资产优先；检查 `source/fallback` | 已修复 |
| iOS 无语音工程 | 已有 `RealtimeVoiceClient`/`VoiceCommandView` 骨架；无后台唤醒 | 最新代码 |
| Harmony 只有大按钮、无唤醒 | 1.2.46 已有 Core Speech Kit 后台唤醒；运行时未验证 | 最新代码 |
| Android 规划本地 KWS、2 秒上传 | 当前仍云 ASR 唤醒；本地 KWS 是正式产品待办 | 仍为缺口 |
| “流式 ASR”宣传 token 级 | 实际是整句/partial 近似；真正的 token 级未完成 | 禁止夸大 |
| 数据查询先查 DB，再 KB | 已统一：`chat_preanswer_service` 安全→数据→知识库→时间；所有入口共用 | 后端已部署，已验证 local_time/落库 |
| 只有语音走前置规则 | 文字对话框（Android/Harmony/iOS/Web）已接同一漏斗 | 后端已部署 |
| 服务端默认音色 101001 | `voice_service` env=101002；`voice_robot_service` preset 默认仍 101001 | 客户端显式 101002；服务端默认待统一 |
| Android 语音门禁已通过 | 1.5.413 在 emulator-5554 通过技术门禁；真机真人声学未闭环 | 技术通过，真机待验 |

## 13. 已知缺口 / 需要决策（按优先级）

1. **统一漏斗已部署**：`chat_preanswer_service` 已接入 `/chat/generate` 与 `/voice/turn*`，生产 2026-12-03 已重建 backend/worker/beat；仍建议用 20 组问询回归（急症/自伤/用药/心率/睡眠/天气/日期/知识库/开放问答），确认 `query_type` 与答案匹配。
2. **Harmony 唤醒后弹页**：与 Android/用户“不弹页、后台自然对话”要求不一致；需改成后台对话或明确产品例外。
3. **Android 唤醒依赖云 ASR**：1.5 秒切片持续上传，隐私/流量/弱网/厂商杀后台仍是风险；正式产品应做本地 KWS（sherpa-onnx/Keywords），但当前未实现，不能宣称离线唤醒。
4. **Harmony 运行时未验证**：hdc 空，唤醒/后台/耗电/网络与 Core Speech Kit 行为均未真机验证；HAP 1.2.46 仅编译/发布。
5. **iOS 只有骨架/前台**：无后台唤醒、无完整 10 语言/离线包；不能承诺“像音箱一样随时叫得应”。
6. **Web/ESP32 无唤醒**：Web 按住说话、ESP32 按键/固定句；开放对话需 Android 主机/云。
7. **语音门禁/真人验收未闭环**：1.5.413 在 emulator-5554 技术上通过并已发布；真人 10 次话术 + 50 次标准未完成。后续仍需真机补验，不能把模拟器门禁写成真人声学通过。
8. **服务端音色默认双轨**：`voice_service` 101002、`voice_robot_service` 101001；建议统一 101002，避免换端后音色跳变。
9. **TTS 自然度**：101002 已比 101001/0.75/clause 自然，但仍需真人盲听评分（自然度/清晰度/温暖度/多音字）决定是否换 101005/大模型音色。
10. **实时协议能力边界**：腾讯 ASR/TTS 是整句/文件/流式 WS，不是真正的 token 级端到端语音模型；开放式问答首字仍受 LLM 2–3s 限制。

## 14. 维护与改动检查清单

任何语音改动提交前逐项确认：

- [ ] 所有问询入口（文字对话框/语音/实时/Web）都走同一前置漏斗；没有客户端绕过安全/数据/知识库。
- [ ] 安全闸门仍在 LLM 之前；急症/自伤/用药话术未被绕过。
- [ ] 数据查询先 DB、知识库先 KB，再 LLM；引用了真实值+时间。
- [ ] 唤醒常驻：前台服务/权限/通知/保活/重启/token 刷新/看门狗都正常。
- [ ] 唤醒后反馈与页面策略符合最新产品要求（Android 不弹页；Harmony 是否已对齐）。
- [ ] 结束语只结束会话，不关闭唤醒。
- [ ] 实时对话可打断、无残留音频、AEC 有效。
- [ ] 单音色；TTS 101002/0.95/sentence；离线模式不混音。
- [ ] 语音记录经 `/voice/command`，时间双记录/幂等/撤销/确认文案正确。
- [ ] 10 语言文案同步；非中文无中文 UI 泄漏。
- [ ] 运行 VOICE_GATE PASS + L2 + 50 问答 + 10 语言冒烟；真机真人声学验收。
- [ ] 发布顺序 APK/HAP→native 别名→清单最后；核对 SHA；不伪造门禁。
- [ ] 文档更新 `docs/voice-*` 与本文；旧规则标注废弃，避免再次冲突。

## 15. 来源索引（现行优先）

- 产品硬规则：`docs/voice-mandatory-rules-2026-12-02.md`
- 唤醒稳定性/锁定：`docs/voice-wake-stability-2026-12-02.md`、`docs/android-wake-lock-2026-12-02.md`
- 实时协议：`docs/voice-realtime-protocol.md`
- L2 实测/指标：`docs/voice-l2-streaming-progress-2026-12-01.md`
- 指令/存档：`docs/voice-command-contract.md`
- 人格/V3：`docs/voice-persona-tuning-2026-12-01.md`、`docs/voice-prompt-v3-integration-2026-11-30.md`
- 老人/硬件：`docs/elder-voice-design.md`、`docs/voice-robot-integration.md`、`docs/voice-robot-hardware-2026-12-01.md`
- 天气/唤醒/图表：`docs/home-weather-dynamic-2026-12-02.md`、`docs/harmony-wakeword-2026-12-02.md`、`docs/chat-context-heart-chart-2026-12-02.md`
- Android：`hardware/android/app/src/main/java/com/lingdong/kangyang/voice/*`
- Harmony：`hardware/harmonyos/LingdongKangyang/entry/src/main/ets/services/*`
- iOS：`hardware/ios/LingdongKangyang/LingdongKangyang/Core/RealtimeVoiceClient.swift`
- Web：`zhongyi-agentic/frontend/src/views/Records/components/VoiceRecordPanel.tsx`
- 后端：`zhongyi-agentic/backend/app/src/controller/voice_controller.py`、`controller/chat_controller.py`、`service/chat_preanswer_service.py`、`service/weather_service.py`、`service/voice_*`、`service/assets/system_prompt_v3.0.md`
- 测试/门禁：`_scratch/release_gate_voice.py`、`_scratch/voice_l2_acceptance.py`、`docs/voice-real-device-acceptance-2026-11-30.md`

---

**文档版本**：2026-12-03 合并版（基于 Android 1.5.413/447、HarmonyOS 1.2.46/1002046、当前已部署后端代码）。
**维护**：新增语音规则先改代码/契约，再更新本文；旧文档保留但标注“已被 §12 取代”。

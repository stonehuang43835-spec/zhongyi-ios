# 语音链路延迟与截断修复（2026-12-13 夜间）

> 触发：用户 2026-12-12 反馈「ESP 分析/播报类回答超过 12 秒」「手机端唤醒后回复缓慢、偶发 5–10 分钟后才回、回复中途截断」。
> 约束：USB 真机调试期——ESP **只改源码 + 离线构建验证，未烧录**；Android 只 `adb install -r`，未发版。
> 登记册：`VOICE-004`、`VOICE-005`、`ESP-034`、`CHAT-023`。

## 1. 真实分段耗时（生产实测，2026-12-13 00:0x–00:4x，同一账号 8830ddb9）

| 环节 | 测量方式 | 改前实测 |
|---|---|---|
| 网络基线 | `GET /health`、`/voice/health` | 170ms / 127ms |
| 查询类全链路 | `/voice/turn/text-stream`「我的血压是多少」×3 | 首句中位数 **163ms**（183/163/160） |
| 分析类全链路 | `/voice/turn/text-stream`「帮我分析一下我最近血压和睡眠的情况」×3 | 首句中位数 **10308ms**（10308/13238/8898） |
| 分析类（手机语音链路） | `/voice/companion/stream` 同一问句 | **响应头 7988ms 才到，41 条 sentence 全部同一毫秒到达** |
| 取数端点 | 档案 / overview / 今日上报 / checkups / 文档 | 487 / 756 / 142 / 859 / 206 ms |
| LLM 首 token（thinking 关闭） | apiyi 网关，deepseek-v4-flash | **1733–2152ms** |
| LLM 首 token（thinking 默认） | 同上 | **3448–14649ms**（reasoning 占用 700–1260 字） |
| TTS 首帧 | `/voice/tts` 单句 | 675–1287ms |

**结论：12 秒不是单点慢，是「前置取数 + 整段生成 + 播放层截断」叠加。**

## 2. 根因（文件:行，改前）

| # | 位置 | 根因 |
|---|---|---|
| 1 | `voice_controller.py:2946`（原 `/companion/stream` 分析分支） | `await _comp_dialog(...)` 在**返回 StreamingResponse 之前**把整段答案生成完 → SSE 响应头 7.9s 才下发，全部句子同一毫秒到达 |
| 2 | `voice_controller.py:3064-3088` | 返回前还串行 await 档案(0.5–5.5s)+陪伴记忆+`_live_daily_context`(1–4s)+心理上下文 |
| 3 | `voice_controller.py:3900` / `:1233` | `/turn/text-stream` 返回前 await `_live_daily_context()`，`_direct_voice_prompt_and_llm` 内部**又查一次** → 同轮最多 3 次装配 |
| 4 | `chat_preanswer_service.py`（分析让路 `return "", ""` 在函数末尾） | 分析类问句先把 identity/profile/records/artifact/综合评估/评分/用药/体检/提醒/今日状态/舌象/餐食/定位/下钻/泛指标/数据 全跑完才命中 |
| 5 | `dialog_voice_bridge.py:96-108`（原 `_stream_answer`） | `buf += piece` 到流结束才 return；所谓流式只降低首字节等待 |
| 6 | `xiaozhi_gateway.py:1125-1130`（原 MCP 主线） | `speak_short()` 结尾发 `tts stop` 把设备打回 Listening，随后只发 `sentence_start` → 设备只在 Speaking 收 Opus 帧（`application.cc:867`），**整段音频被静默丢弃** |
| 7 | `WakeWordService.java:1740`（原 `shouldSpeakVoiceSentence`） | `count >= 3 \|\| chars >= 220` 就丢句 → 400–480 字六段回答只播前 2–3 句 |
| 8 | `WakeWordService.java:1831`（原 `waitTtsIdle()`） | 固定 6s 上限，长播报未播完就进入下一轮 → `speakDirect` 里 `serverTts.stop()` 掐断 |
| 9 | `WakeWordService.java:1174` | `setReadTimeout(20000)`，长分析流被读超时掐断 |
| 10 | `ServerTts.java:203 fetch()` | token 过期后每句 TTS 都 401 → 整句静默跳过（无刷新重试） |
| 11 | `WakeWordService.java:1190` | `companion/stream` 401 只是 `onError` 结束本轮，不刷新 token |
| 12 | `MetalioClaw4/main/application.cc:164` | 垫句固定 3000ms（素材本身 2.94s） |
| 13 | `MetalioClaw4/main/application.cc:893` | 垫句只由 `tts start` 取消，MCP 主线不发 → 垫句必播 |

## 3. 修复（文件:行，改后）

### 后端

| 文件 | 改动 |
|---|---|
| `app/src/service/dialog_voice_bridge.py` | `_stream_answer()` 新增 `on_sentence`：每凑满一整句立刻回调（首句放宽到逗号且 ≥6 字），返回值仍是完整文本；`answer_through_dialog()` 新增 `on_sentence` 参数并合并只含【标题】的短句 |
| `app/src/service/xiaozhi_gateway.py:1075-1220` | MCP 主线补发 `tts start`（修掉音频帧被丢）；详细模式改用 `on_sentence` 逐句合成下发，`spoken_parts` 统计句数；short 模式仍整段收敛 |
| `app/src/controller/voice_controller.py:2946-3020` | `/companion/stream` 分析分支改为「生产任务 + asyncio.Queue + 生成器内逐句 yield」；异常/空答有兜底帧 |
| `app/src/controller/voice_controller.py:3126-3182` | `/companion/stream` 档案/记忆/实时上下文/心理上下文改为 `_build_profile_text()`（缓存 + 单路超时），在帧生成器内装配 |
| `app/src/controller/voice_controller.py:3956-4035` | `/turn/text-stream` 的 `_live_context()` 一轮只装配一次（4s 超时），`_build_chat_request()` 帧内装配 |
| `app/src/controller/voice_controller.py:1210-1245, 1360-1400` | `_direct_voice_prompt_and_llm/_reply/_stream` 新增 `live_context` 透传，避免重复查询 |
| `app/src/service/chat_preanswer_service.py:229-252` | 安全闸门后：含「分析/评估/解读」且 `is_care_analysis_query()` → 立即返回空，交给模型链路 |
| `app/src/service/xiaozhi_mcp.py:526-571` | `_answer_dialog_choice()` 新增 `on_sentence` 并在 detailed 模式透传 |
| `app/src/controller/voice_controller.py:1674-1716` | `_guard_voice_sentence._accept()` 长度上限 120 字→`VOICE_SPOKEN_MAX_CHARS`（默认 1800）；安全替换全保留 |
| `app/src/controller/voice_controller.py:3290/3306/3305` | `/companion/stream` 段数上限 8→24、免声明预算 100→1800（旧值把第 9 句起全丢，是「播到一半没了」的主因之一） |

### Android

| 文件 | 改动 |
|---|---|
| `WakeWordService.java:1754-1775` | `shouldSpeakVoiceSentence` 上限 24 句/1600 字，只过滤来源/免责声明句（**不再截断正文**） |
| `WakeWordService.java:1851-1900` | 新增 `estimateTtsMs()`（260ms/字，5s 底，180s 顶）；`waitDirectTts`/`waitTtsIdle()` 按字数等待 |
| `WakeWordService.java:1164-1242` | `chatTurnStream` 读超时 20s→120s；401/403 刷新 token → 更新 ServerTts → 立即重试一轮 |
| `WakeWordService.java:1724-1780` | 新增 `speakAnswerSentence()`/`stopPadForAnswer()`/`thinkingPadQueued`：正文首句先掐垫句（垫句与正文共用单线程 TTS 队列，旧实现要等垫句播完） |
| `WakeWordService.java:1802-1820` | 垫句延迟 500ms→1200ms（正常问句 1–2s 出首句，多数情况不播垫句） |
| `ServerTts.java:53-100, 203-260` | token 改 `volatile` + `updateToken()`；`fetch()` 401/403 抛 `AuthError` → 刷新后重试同一句 |

### ESP（只改源码 + 离线构建，未烧录）

| 文件 | 改动 |
|---|---|
| `main/application.cc:162-176` | 垫句 3.0s→1.5s |
| `main/application.cc:896-913` | `tts start` **或** `sentence_start` 到达即 `CancelRecordPad()` |
| `main/application.cc:867-888` | `OnIncomingAudio`：Listening 收到首帧 → 先进 Speaking 再入解码队列 |
| `main/application.cc` includes | 新增 `<memory>` |

## 4. 回归证据

| 证据 | 路径 | 结果 |
|---|---|---|
| 后端逐句回调单测 | `_scratch/night/test_stream_answer_incremental.py` | **5/5 PASS**（首句 117ms 先于流结束 241ms；返回值完整；短首句不单独成句） |
| 问题登记册门禁 | `_scratch/release_gate_known_issues.py` | **ISSUE_REGISTRY_GATE PASS（138 checks）** |
| 语音路由回归 | `_scratch/voice_routing_regression.py` | **11/11 PASS**（`--data-only` 11 项）/ **12/12 PASS**（含 health 全量） |
| 语音发布门禁 | `_scratch/release_gate_voice.py` | **VOICE_GATE PASS**（device R5CY92FPJMR / 1.5.475 / tts 200 / asr 200 / wakeDetected true） |
| ESP 离线构建 | `_scratch/night/esp_build.log` | **exit 0**，`build/xiaozhi.bin` 8570688 B，**未烧录** |
| 生产改前基线 | `_scratch/night/probe_text_stream_latency.py`、`probe_stream_compare.py`、`probe_data_endpoints.py`、`probe_llm_latency.py`、`probe_tts_latency.py` | 见 §1 表 |

### 4.2 门禁脚本改动说明

`_scratch/voice_routing_regression.py::check_meal_query` 补了**时间窗判定**：
凌晨跑门禁时「我早上吃什么了」会命中 `_query_meal_record()` 的「现在还没到早餐时间」分支
（这是正确行为），旧断言按白天写死 → 必然假失败。现在只在“已到早餐时段”才要求回复含具体食物，
并打印 `NOTE meal_query: 当前时间未到早餐时段…`。检查强度未降低（仍校验 meal=true、有 query reply、不落 unknown）。

> **改后数字无法在本轮取得**：本轮无生产部署凭据（`DEPLOY_PASS` 未配置、SSH 仅公钥且被拒），
> 生产仍是旧代码。改后实测需用户授权部署后补测，命令已备好：
> `python _scratch/night/probe_text_stream_latency.py` 与 `python _scratch/night/probe_stream_compare.py`。

### 4.1 真机证据（Android，仅 `adb install -r`，未发版）

设备 `R5CY92FPJMR`（SM-S9280，`1.5.475 / 508`）装入本轮 debug APK 后，
用 debug-only 入口注入同一句分析问句（`VoiceGateActivity --es mode text 小安，帮我分析一下我最近血压和睡眠的情况，要注意什么`）：

```
12-13 00:48:50.534  session first text from wake chunk: 帮我分析一下我最近血压和睡眠的情况要注意什么
12-13 00:48:50.535  session routing flags data=false meal=false record=false health=true healthTopic=true
12-13 00:49:01.823  session health stream: 【结论】黄叔叔，您目前是“血压持续偏高、睡眠偏短偏浅”的状态…
…（共 17 句，000:49:01.823–…836 全部下发）
12-13 00:49:03.6 → 00:49:57.0  NuPlayerRenderer 连续 6 段播放（onDrainAudioQueue → onQueueEOS）
```

**两条截断根因已消除（旧代码必然复现）**：
1. `session health stream` 共 **17 句**——旧实现 `count >= 3` 时只播前 3 句、其余 14 句全部丢弃；
2. 播放持续 **约 56 秒**（00:49:03–00:49:57）——旧实现 `waitTtsIdle(6000)` 第 6 秒就进入下一轮，
   `speakDirect()`→`serverTts.stop()` 把正在播的句子掐断。

**但首句仍是 11.3 秒**（00:48:50.534 → 00:49:01.823），且 17 句时间戳集中在 13ms 内 ——
这恰好证明**后端仍是旧代码**（未部署）：整段生成完才一次性下发。部署后才会有逐句到达。

### 4.3 第二轮真机实测（垫句优化后，01:02）

第一轮发现「请稍等，我正在思考」与正文共用 `ServerTts` 单线程队列、`stopThinkingPrompts()`
删不掉已入队垫句 —— 正文必须等垫句播完。已修（`speakCloud → speakAnswerSentence → stopPadForAnswer`，
垫句延迟 0.5s→1.2s）。第二轮实测：

```
01:02:13.381  session heard: 帮我分析一下我最近血压和睡眠的情况要注意什么
01:02:14.583  thinking prompt start        ← 1.2s 后才起垫句
01:02:22.395  session health stream: 【结论】…
01:02:22.397  thinking pad stopped before answer   ← 垫句被掐，正文立即接上
01:02:22.398… 后续 15 句连续下发（共 16 句）
01:02:21.9 → 01:03:15.3  NuPlayerRenderer 连续播放
```

- 正文首句 01:02:22.395（唤醒后 **9.0s**，其中后端整段生成占 8s，仍是旧代码）；
- `thinking pad stopped before answer` 证明垫句不再抢占播放队列；
- 16 句全部下发 + 播放持续到 01:03:15（约 53 秒），无中途掐断。



## 5. 未解决 / 需用户确认

1. **生产部署**：`_scratch/deploy_backend_fix.py` 需要 `DEPLOY_PASS`。本轮未部署，因此线上仍是旧行为。
   **这解释了为什么真机第二轮首句仍是 9.0 秒**——后端还是把整段生成完才一次性下发。
   部署后首句预期降到 2–4 秒（LLM 首 token 1.7–2.2s + TTS 首句 0.7–1.3s），
   最终数字必须部署后重新测，命令已备好。
2. **ESP 烧录**：用户明确禁止。改动已通过 `idf.py build`（exit 0），真机 COM4 验收
   （wake→stt final→tts sentence_start→首个二进制音频帧→tts stop）待用户确认后执行。
3. **ESP 分区告警**：构建日志提示 `ota_1` 分区容不下 8.57MB 镜像（`overflow 0x42c740`），
   属既有布局问题（改前同样存在），烧录时必须只写 `0x200000`，不得整片擦除。
4. **`meal_query` 回归**：脚本原先在凌晨跑会命中「还没到早餐时间」分支而假失败，
   已补时间窗判定（不降低检查强度），现 **11/11 与 12/12 均 PASS**。
5. **四端一致性（未闭环）**：本轮按“Android 为基准”修完 Android + 后端。现状：
   - HarmonyOS：`Api.ets:3403 chatStream()` 已实现，但唯一调用点 `Index.ets:5324` 所在的
     `chatWithFallback()` **无任何调用者**（死代码），实际仍走非流式 `/voice/turn`
     且聊天链路不播报；
   - iOS：`ChatService.swift:21` 收流，`ChatTabView.swift:349` **只把句子拼进气泡、不播报**；
   - Web：两个流式接口均**未使用**（只用 transcribe/command/undo/tts）。
   这三端的接线是独立工作量，本轮未做，已在报告里明确说明，不计入“已修复”。
6. **Android 真机只 `adb install -r`，未发版**：`app-debug.apk` 93,059,167 B（01:01 构建），
   设备 `R5CY92FPJMR` 版本号仍是 `1.5.475 / 508`（未 bump）。
   回退用 `_backup/20261213-0000/hot-files/android-release-apk/lingdong-kangyang-1.5.475.apk`。
7. **备份目录事故（我的失误，必须记录）**：`_backup/20261213-0000/hot-files/` 里我原本
   存的是改动前副本，收尾时**误用改动后的文件覆盖了一部分**。已做的补救见
   `_backup/20261213-0000/BACKUP_INCIDENT_AND_RECOVERY.md`：
   - `WakeWordService.java`(96085B)、`ServerTts.java`(13840B)、`application.cc`(66420B)、
     `chat_preanswer_service.py`(37061B) 已恢复/重建为**无本轮标记的原始字节数**；
   - 其余 4 个后端 .py 放的是 12-12 旧快照（无本轮改动，但早于今晚基线），
     精确还原只能走“生产容器 `docker cp`”或“子模块 git”。
   被覆盖那批已隔离到 `hot-modaloverwrite/`，**不要用于恢复**。

---

## 6. 第二轮（2026-12-13 07:15–08:30）：两个生产 P0

### 6.1 VOICE-006｜分析回答丢失全部个人数据

**现象**：生产 `/turn/text-stream` 分析类回答变成「目前我这边还没有您近期的血压数值和睡眠记录」，
而同账号 6 小时前（01:18）的回答里明确有「最近一次血压 151/102 mmHg（12-12 11:22）」——
**是我上一轮改动引入的回归**。

**根因（文件:行）**：
- `voice_controller.py:4040`（原）外层 `wait_for(..., timeout=4.0)`，而
  `_live_daily_context()` **内部本身就有 4.0s 预算** → 边界相等，内层收尾时外层先取消，
  **整份上下文被丢弃**；
- `voice_controller.py:3174`（原）`_build_profile_text()` 把「档案 → 记忆(2.0s) → 实时上下文 → 心理」
  写在**同一个 try** 里 → 记忆超时也会连坐吃掉实时上下文。

**修复**：外层 4.0s → **12.0s**（`:3243`、`:4121`）；`_build_profile_text()` 改四段独立 try + 独立超时；
新增**请求级档案缓存** `_cached_full_record()`（contextvars），把同轮 3 次 `get_full_record`
（`_live_daily_context` / `_build_profile_text` / `_direct_voice_prompt_and_llm`）合并成 1 次，
省首响 1–6 秒。

**回归**：`_scratch/night/test_live_context_regression.py` **7/7 PASS**
（断言外层超时必须 > 内层预算 1.5 倍、`get_full_record` 只有 memo 内 1 处直接调用）。

### 6.2 VOICE-007｜分析链路 127ms 直接返回 error（跨文件版本不一致）

**现象**：生产 `/voice/companion/stream` 对**任何**分析问句在 127–177ms 返回
`{"type":"sentence","text":"这次没接上分析服务，请稍后再问一次。"}` + `query_type=error`，
手机与 ESP 的分析问句全部受影响。

**根因**：`on_sentence` 是跨文件成对改动（controller/gateway 调用，bridge 接收）。
只部署调用侧时 `answer_through_dialog(..., on_sentence=)` 抛
`TypeError: unexpected keyword argument 'on_sentence'`，被 `except Exception` 变成一句“没接上”。

**修复**：两个调用点加**向后兼容降级**——TypeError 且提到 `on_sentence` 时不带回调再调一次
（退化为整段下发，慢但正确）并告警；**与 on_sentence 无关的 TypeError 继续抛出**（不吞真实缺陷）。

**回归**：`_scratch/night/test_bridge_compat.py` **10/10 PASS**。

### 6.3 真机门禁不稳定的真因

`release_gate_voice.py` 用**真机** `R5CY92FPJMR`，而我手跑默认是**模拟器** `emulator-5554`，
两者结果不同才显得“时好时坏”。复现后确认两类：
- `wake_only`：`am force-stop` 后只等 2.5s，服务偶发未进 listening → **测试时序竞态**，
  已加一次有界重试（两次都失败才判 FAIL，并在日志标注首次为竞态）；
- `health_symptom`：**依赖线上返回真实分析流**，而线上正是 §6.2 的 bug（169ms 返回
  `query_type=error`），所以它在部署前**必然失败**。这不是我修复后的残留问题：
  本地 `test_bridge_compat.py` 已证明兼容分支正确，部署后应恢复 PASS。

### 6.4 本轮门禁状态（如实记录）

| 门禁 | 状态 |
|---|---|
| `release_gate_known_issues.py` | **PASS（138 checks）** |
| `release_gate_cross_port.py` | **PASS（22 checks）** |
| `release_gate_update_prompt.py`（真机） | **GATE PASS** |
| `voice_routing_regression.py`（11 项，真机） | **10/11**：`health_symptom` 因线上 §6.2 bug 失败（部署后应恢复） |
| `release_gate_voice.py`（真机） | **FAIL**，原因同上（内含 routing 回归） |
| `test_live_context_regression.py` | **7/7 PASS** |
| `test_stream_answer_incremental.py` | **5/5 PASS** |
| `test_bridge_compat.py` | **10/10 PASS** |

> 结论：**唯一的阻塞项是生产部署**。部署后 11/11 与 VOICE_GATE 应同时恢复，
> 命令已备好：`$env:DEPLOY_PASS='<密码>'; python _scratch/night/deploy_and_verify.py`。




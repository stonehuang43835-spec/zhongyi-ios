# 语音 L2 升级进度（2026-12-01）

目标：把生产语音链路从 L1（整句 ASR + 按句 TTS）升到 L2——腾讯云实时语音识别 + 实时语音合成，首字 ≤1.2s、打断 ≤300ms、句间 gap ≤150ms。

## 一、已用真实 API 验证（密钥取自 `语音训练/SecretKey.csv`，未打印）

| 项 | 结果 |
|---|---|
| 实时语音合成 `wss://tts.cloud.tencent.com/stream_ws` | 握手 **149ms**，首包音频 **328ms**（含握手），mp3 共 **19,296 字节**，总耗时 1,138ms，`final=1 code=0` |
| 实时语音识别 `wss://asr.cloud.tencent.com/asr/v2/{appid}`，`engine_model_type=16k_zh_large` | 首个 partial **902ms**（发送开始后），共 9 次 partial，final 文本准确（自测句“你好小安，我今天早上吃了粥和鸡蛋，头有点晕”） |
| 一句话 TTS `TextToVoice` | 成功，7,344 字节 mp3 |
| 一句话 ASR `SentenceRecognition` | 成功，识别出中文（把上一条音频回灌） |

结论：**两块流式能力在现有账号上已开通可用**，不需要再申请其它产品。

## 二、踩过的坑（写代码必须避开）

1. **TTS stream_ws 签名是 HMAC-SHA1**，不是 SHA256；签名原文 `GETtts.cloud.tencent.com/stream_ws?` + 按 key 排序的 `k=v&…`，再 base64。
2. **ASR 的 `nonce` 必须是整数**，传 UUID 会报 `4001 strconv.ParseInt`。
3. **ASR 的 final 帧可能不带文本**，要用最后一条 partial 兜底，否则 final 文本为空。
4. TTS 语速参数是 `(v-1)*2` 映射，`TENCENT_TTS_SPEED=0` 会变成最慢 -2；老人建议 0.75。

## 三、下一步

1. 后端新增 `service/tencent_stream_tts.py`（异步生成器，边收边吐音频块）与 `service/tencent_stream_asr.py`（PCM 分帧上行、partial 回调）；
2. `requirements` 增加 `websockets`；
3. `/voice/realtime` 改为：ASR partial 实时下发、TTS 边收边发、打断时取消 answer_task + 清音频队列；开关 `VOICE_ASR_STREAM` / `VOICE_TTS_STREAM`，失败回落 L1；
4. 部署（需用户执行 DEPLOY_PASS），跑首字/打断/句间 gap 验收。

## 四、证据

- `_scratch/tencent_stream_tts_probe.py`（TTS 握手/首包）
- `_scratch/tencent_stream_asr_probe.py`（TTS→PCM→ASR 端到端）
- `_scratch/tencent_probe.py`（一句话 TTS/ASR）
- 均为只读探针，密钥不落盘、不打印。

## 五、Round 1 进展（2026-12-01）

已完成并本地实测：

| 改动 | 结果 |
|---|---|
| 新增 `service/tencent_stream_tts.py` | 签名 HMAC-SHA1；`stream_audio()` 逐块产出 + `synthesize()` 聚合；实测 8,208 字节 / 689ms，流式首块 **258ms** |
| 新增 `service/tencent_stream_asr.py` | `StreamingAsr.start/push/finish/close`；nonce 整数、final 空文本用 partial 兜底；实测 final 文本正确、10 次 partial、首个 partial ~0.9s |
| `controller/voice_controller.py` | `/voice/realtime` 接入：说话即开流式会话、逐帧 push、静音 `finish()` 取文本；TTS 优先 `stream_ws`、失败回落 HTTP；`interrupt` 仍取消 answer_task + 清队列；异常路径保留整句 ASR |
| `.env_example` / `_scratch/apply_tencent_env.py` | 增加 `VOICE_ASR_STREAM` / `VOICE_TTS_STREAM` 等 4 个变量 |
| `py_compile` | 三个文件均通过 |

### 部署命令（需要 DEPLOY_PASS，用户执行）

```powershell
cd D:\DSH\zhongyi
$env:DEPLOY_PASS='服务器密码'
python _scratch\deploy_backend_fix.py --files service/tencent_stream_tts.py service/tencent_stream_asr.py controller/voice_controller.py
```

部署后：先 `python _scratch\apply_tencent_env.py` 写环境变量（若还没写），再真机测首字/打断/句间 gap。

### 尚未完成（阻塞项）

1. 生产部署：需用户执行 `DEPLOY_PASS` 命令；
2. 真机验收：需手机/设备连生产 WS，测首字 ≤1.2s、打断 ≤300ms、gap ≤150ms；
3. 客户端目前按“一条 audio 事件一个完整 mp3”播放，流式分块播放（进一步降首音）留到下一轮改 Android。

### Round 1 补充发现

- 生产 `/api/v1/voice/health` 已显示 `tts.configured=true`、`asr.configured=true`（provider=tencent），说明服务器上**已有腾讯密钥**；`apply_tencent_env.py` 默认保留已有密钥，只有 `--force-keys` 才用 CSV 覆盖。
- 一句话 ASR 用 `TENCENT_ASR_ENGINE=16k_zh`，流式识别改用独立变量 **`TENCENT_ASR_STREAM_ENGINE=16k_zh_large`**，避免两者互相影响。
- 当前 TTS 仍是“整句合成完再下发一条 audio”，客户端首音仍受整句音频时长限制；要压到 ≤1.2s，下一轮需把 TTS 改成 **PCM 分块 + 客户端 AudioTrack 边收边播**（协议加 `audio_chunk`，保留旧 `audio` 兼容）。

## 六、Round 2 进展（2026-12-01）

| 改动 | 说明 |
|---|---|
| 服务端 `speak()` | 新增 `audio_start` / `audio_chunk`（base64 PCM 16k）/ `audio_end` 事件；失败回落整句 mp3 `audio`；`VOICE_TTS_PCM` 默认 **0**，需显式开启 |
| 协议文档 | `voice-realtime-protocol.md` §3/§4/§6 已补 L2 事件与开关说明 |
| Android 客户端 | `RealtimeVoiceActivity` 新增 `AudioTrack` 流式播放（16k/16bit/mono/STREAM、后台写线程、`audio_start/chunk/end` 处理、打断即 flush、首块耗时日志） |
| 兼容 | 旧 `audio` mp3 路径完全保留；服务端 `VOICE_TTS_PCM=0` 即回到旧行为，无需改 App |
| 验证 | 后端 `py_compile` 通过；Android `assembleDebug` **BUILD SUCCESSFUL**（APK 89.9MB） |

### 上线顺序（重要）

1. 先发 App（支持 `audio_start/chunk/end`）；
2. 再在服务器 `.env` 置 `VOICE_TTS_PCM=1` 并重建 backend；
3. 回滚只需 `VOICE_TTS_PCM=0`，不用回退 App。

### 仍未完成

1. 生产部署（需 `DEPLOY_PASS`）；
2. 真机验收：首字 ≤1.2s、打断 ≤300ms、句间 gap ≤150ms；
3. 验收通过后再考虑把 `/voice/turn` 等其它 TTS 路径也切到 PCM 分块。

## 七、Round 3 进展（2026-12-01）

| 改动 | 说明 |
|---|---|
| VAD 可调 | 新增 `VOICE_VAD_SILENCE_MS`（默认 550，范围 300–1500）；老人语速慢调 800–1000，追首字调 450–500 |
| 验收脚本 | `_scratch/voice_l2_acceptance.py`：自动合成问题音频→按实时节奏推流→测量 `first_partial/asr/first_reply/first_audio`、`max_gap`、`interrupt_stop_ms`、`audio_after_interrupt`；`--selftest` 已验证音频链路（3.2s PCM） |
| 回滚脚本 | `_scratch/apply_tencent_env.py --rollback`：把 `VOICE_ASR_STREAM/VOICE_TTS_STREAM/VOICE_TTS_PCM` 置 0 并重建，立即回 L1；dry-run 已验证 |
| 免密部署探测 | 本机 `~/.ssh/id_ed25519` 未被服务器授权（`Permission denied (publickey,password)`），部署仍必须 `DEPLOY_PASS` |

### 部署 + 验收命令（用户执行）

```powershell
cd D:\DSH\zhongyi
$env:DEPLOY_PASS='服务器密码'
python _scratch\deploy_backend_fix.py --files service/tencent_stream_tts.py service/tencent_stream_asr.py controller/voice_controller.py
python _scratch\apply_tencent_env.py

# 验收（token/member 只放环境变量）
$env:VOICE_TEST_TOKEN='<access_token>'
$env:VOICE_TEST_MEMBER='<member_id>'
python _scratch\voice_l2_acceptance.py
```

通过标准：`first_audio_ms ≤ 1200`、`interrupt_stop_ms ≤ 300`、`audio_after_interrupt = 0`、`max_gap_ms ≤ 150`。

### 已知待优化

- 句间 gap 目前是“上一句音频发完 → 下一句 TTS 握手+首包”的串行成本（约 250–400ms）；若实测超 150ms，下一轮做 **TTS 预取流水线**（上一句播放时先合成下一句）。

## 八、Round 4 进展（2026-12-01）

| 改动 | 说明 |
|---|---|
| `/voice/health` 增加 `streaming` | 返回 `asr_ws` / `tts_stream` / `tts_pcm` / `vad_silence_ms`；部署后**curl 一眼就能确认开关是否生效**，不需要 token |
| 服务端分段计时 | 每轮输出 `[voice-l2] vad->asr=..ms asr->first_audio=..ms total=..ms`，验收可直接看服务端日志 |
| 编译 | `voice_controller.py` py_compile 通过 |

### 部署后的自查（不需要 token）

```powershell
curl -s https://tend.ldityun.com/api/v1/voice/health
# 期望 Data.streaming = {"asr_ws": true, "tts_stream": true, "tts_pcm": true, "vad_silence_ms": 550}
```

### 当前唯一阻塞

- 服务器 SSH 需要密码：本机 `id_ed25519` 未被授权（`Permission denied (publickey,password)`）；
- 生产 `.env` 写入 + 容器重建 + 真机/WS 验收，都必须由用户执行 `DEPLOY_PASS` 命令；
- 在此之前，所有代码与脚本已就绪，无法产生生产侧验收数据。

## 九、上线与实测（2026-12-01 12:20，已完成部署）

### 上线过程与两次线上事故（已修复）

1. **502 事故 #1**：第一次部署只传了 `voice_controller.py`，而它 import 的 `service/voice_stream_chunker.py` 从未上过服务器 → 容器启动 `ModuleNotFoundError` 崩溃循环（restart 14 次）。补传该文件后恢复 200。
2. **ASR 鉴权失败**：服务器原有 `TENCENTCLOUD_SECRET_ID` 是无效值（`AuthFailure.SecretIdNotFound`），apply 脚本默认保留已有密钥导致没覆盖。改用 `apply_tencent_env.py --force-keys` 写入 CSV 中已验证的密钥后恢复。
3. 当前 `/api/v1/voice/health` 200，`streaming={"asr_ws":true,"tts_stream":true,"tts_pcm":true,"vad_silence_ms":550}`。

### 实测（生产 WS + 测试账号，脚本 `_scratch/voice_l2_acceptance.py`）

| 指标 | 记录/查询路径 | 开放式 AI 问答 |
|---|---|---|
| 首字（说完→首个音频） | **690ms** ✅ | 2036–3273ms ❌ |
| 打断停止 | **36ms** ✅ | — |
| 打断后残留音频 | **0** ✅ | — |
| 可听句间静默（按 PCM 时长估算） | 0（首轮） | **0** ✅（文本间隔 0.5–1.3s，但音频已缓冲，听感无空档） |
| ASR final（VAD 后） | 258–319ms | 298ms |
| 流式 TTS 首包 | 315–355ms | 同 |
| 流式 ASR 首个 partial | 842–1016ms | 同 |

### 结论与瓶颈

- **L2 基础设施已上线并生效**：腾讯流式 ASR/TTS 都在生产跑通，失败回落 L1 的代码路径保留。
- **记录/提醒类**（走 `/voice/command`）首字 **0.69s**，已达标；
- **开放式问答**首字 2.0–3.3s，**瓶颈在 LLM 首句**，不在 ASR/TTS。服务端分段计时：
  `profile=33ms`、`llm_start=533ms`、`first_sentence=2457ms`（LLM 自身约 1.9s）。
- 要达到 1.2s，必须换更快模型（或更短 prompt + 预取）——当前 `deepseek-v4-flash` 首句 1.9s，靠调参到不了 1.2s。
- 可继续优化但收益有限：精简 prompt/跳过 KB 匹配可省 0.3–0.5s；TTS 已无问题（首包 0.3s）。

## 十、最终验收（2026-12-01 13:20，用户选择「方案 1：接受问答 2–3s」）

生产 WS + 测试账号，脚本 `_scratch/voice_l2_acceptance.py` 最后一次结果：

| 指标 | 目标 | 记录/查询类 | 开放式 AI 问答 | 结论 |
|---|---|---|---|---|
| 首字（说完→出声） | ≤1200ms | **816ms** | 2560ms（LLM 2.1s） | 记录类达标；问答按用户决定接受 |
| 打断停止 | ≤300ms | **33ms** | — | 达标 |
| 打断后残留音频 | 0 | **0** | — | 达标 |
| 可听句间空档 | ≤150ms | **0** | **0** | 达标（文本间隔 0.47–0.52s，但音频提前缓冲，听感无空档） |

服务端分段（同轮）：`vad->asr=91ms`、`asr->first_audio=589ms`、`total=681ms`；流式 TTS 首包 **312ms**；流式 ASR 首个 partial **866ms**。

**改进项（已上线）：**
- LLM 客户端复用缓存 `_companion_llm()`：每轮少建一次 ChatOpenAI，冷启动首句 3.0s → 热路径 2.1–2.6s；
- `VOICE_TTS_PCM=1` + Android `AudioTrack` 流式播放；`VOICE_ASR_STREAM=1` 流式识别；
- 失败自动回落 L1；`--rollback` 一键关闭三个开关。

**仍存在的边界（不再优化）：** 开放式问答首字由 LLM 首句决定，`deepseek-v4-flash` 约 1.9–3.3s；要进 1.2s 只能换更快的模型/端到端语音模型，属于产品选型，不在本轮范围。







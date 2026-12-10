# 语音代码级更新与真机验收（2026-11-30）

## 本轮完成（代码级）

### 1. WebRTC/实时页插话停播

- Android `RealtimeVoiceActivity`：检测到用户插话后除本地停止 TTS，还向服务端发送 `{"type":"interrupt"}`。
- Android `LiveKitVoiceActivity`：
  - 订阅 `RoomEvent.ActiveSpeakersChanged`，本地用户说话且小安正在说话时：
    - 立即把远端 Agent 音轨 `setVolume(0.0)`；
    - 通过 LiveKit Data 发送 `{"type":"barge_in"}`；
    - 1.4 秒内无继续说话恢复音量。
- LiveKit Agent `agent.py`：
  - 收到 `barge_in` 后丢弃当前轮旧 TTS 音频 2.5 秒；
  - 向现有 `/voice/realtime` 后端发送 `{"type":"interrupt"}`。
- 后端 `/voice/realtime`：
  - 新增 `answer_task`，收到 interrupt 时取消当前 answer/TTS 生成、清空待处理队列，回到聆听；
  - 保持原有 VAD/结束语/安全闸门逻辑。

### 2. 近流式 ASR 代码

- `/voice/realtime` 语音段内每 1.5 秒、最多 2 次，对当前缓冲做 partial ASR，事件 `{"type":"partial","text":...}`。
- Android 实时页显示“识别中… 部分识别结果”，句末 `asr` 到达后覆盖。
- 这是**分段 partial**，不是供应商 token 级流式 ASR；腾讯 `SentenceRecognition` 是整句 API，真正 token 级仍需 WebSocket 实时识别接入。

### 2.1 可选分句 TTS 分块（代码级，未默认开启）

- 新增 `service/voice_stream_chunker.py`：长句按 `，、` 再切，短句保持整句；短于 6 字碎片合并。
- `/voice/turn/stream` 可按 `VOICE_TTS_CHUNK_MODE=clause` 使用；默认 `sentence`，不改变现有音质。
- 纯函数测试：长句切为 3 块；`好的。` 保持 1 块；无标点长句不硬切。
- 这是**分句级**，仍不是 token 级 TTS；只是降低首音延迟的可选代码。

### 3. WebRTC 正式入口

- `VoiceActivity`：WebRTC“实时语音 · 推荐”为主按钮；WebSocket“兼容模式”保留为回退。
- 11 语言词条已补齐 `ve_livekit_primary` / `ve_voice_fallback`。

### 4. V3.0 提示词

- 后端 `voice_prompt_v3.py` + 包内资产；companion 通道使用 V3；三接口通过独立字段注入。
- `/voice/turn`、`/voice/turn/stream`、`/voice/turn/text-stream` 通过 `ChatRequest.voice_system_prompt` 注入 V3（不拼用户 query），临床安全闸门仍只扫 query。
- `VOICE_USE_PROMPT_V3=0` 可回退旧简版。
- 静态评测：A 104/104、B 131/131；C 121/124（3 条既有用例资产不一致）；未做真实 LLM/SSE 冒烟。
- GPU 训练、SFT/DPO、真实 124 例生成评测仍阻塞。

### 5. 离线语音包 / 语音机器人

- 服务端离线包 `https://tend.ldityun.com/downloads/offline/sherpa-tts.zip` 实测 HTTP 200；
- 下载 113,197,888 bytes，SHA256 `150666085b1021c317e44d7f8fe9367028b5fe2040e2eece18e8b4710473f886`；
- zip 7 个文件与 `SherpaTts.PACK_FILES` 完全匹配：`vits-zh-hf-fanchen-C.onnx` / `tokens.txt` / `lexicon.txt` / `phone.fst` / `date.fst` / `number.fst` / `new_heteronym.fst`；
- 真机 `我的 → 语音机器人` 页面可打开，离线包按钮存在；菜单保留。
- **真机已走完下载/解压/离线播报**：
  - 设备内 `files/sherpa-tts` 共 7 文件、约 118M；
  - 日志 `SherpaTts: local VITS TTS ready, speakers=187 sampleRate=16000`；
  - 试听生成 `samples=80194 audioSec=5.01`，`AudioTrack` 进入 started，实际本地播放；
  - UI 显示“离线语音包已下载并启用：固定女声，不连云端”。
  - **飞行模式断电断网实测通过**：`cmd connectivity airplane-mode enable`（`airplane_mode_on=1`）后点击试听，日志仍出现
    `SherpaTts: local VITS TTS ready`、`generated samples=84276 audioSec=5.27`、`AudioTrack start`、`played textLen=31`；
    测完已恢复 `airplane_mode_on=0`。这条证明断网时离线包可用。

## 2026-12-01 唤醒/播报修复

- 用户反馈唤醒后弹全屏页、没有“我在”、问话只播“根据”。
- `WakeWordService.handleWakeCommand()` 不再先 `startRealtimeSession()`；改为后台先播 `ve_wake_ack`（我在，请说），再进入后台对话监听。全屏实时页只保留手动入口。
- `RealtimeVoiceActivity`：音频源改 `VOICE_COMMUNICATION`（不支持回退 MIC），播放前 1.2 秒插话宽限，插话阈值 2600→3200，避免自己的 TTS 被当插话截断。
- `CloudVoice`：503 按“没听清”处理，不再抛 JSONException。
- Android **1.5.307/341**，仅 adb，未发布；SHA256 `529B83A2…08D9DB`。
- 合成唤醒冒烟：进入 `session standby listening`，MainActivity 保持，无自动全屏页；本地 TTS `played textLen=7`。真人仍未验收；生产 `/voice/transcribe` 当前偶发 503，需恢复后复测。

## 真机验收（华为 CET-AL00，2026-11-30 17:50）

- 安装最新 APK：**1.5.305 / 339**（SHA256 `124F6EDB…65B94`），`adb install -r`，未发布。
- 测试账号登录：`语音测试`（手机号 19900007777，测试账号；不写密码）。
- C16 绑定：
  - MAC `41:42:1D:C0:9C:BA`；
  - 页面状态“智能穿戴设备已连接（Veepoo）”；
  - 电量 76–77%；档案最新：心率 72bpm、血氧 99%、更新于 17:27；
  - 首页健康数据卡显示电量 76% 与 C16 数据；
  - 服务端 `GET /api/v1/devices?status=active` 返回 1 台 active 设备：`external_id=41:42:1D:C0:9C:BA`、`profile_id=veepoo_c16`、`member_id=cee9614d-1a48-4a7f-a40b-d4aa58dea717`。
- WebRTC 入口：显示“实时语音 · 推荐”主按钮、“兼容模式”回退。
- LiveKit 页：生产 `/api/v1/voice/livekit-token` 200，页面成功加入房间并显示“已连接，请直接说话”。
- 未验证：真人对着麦克风说“你好小安”锁屏唤醒、真人插话停播、真人 50 次连续对话（本轮没有可靠声源/未等到人工）。WebRTC 页虽连上，但 barge-in 的真人声学未测。

## 部署边界

后端/Agent 代码均**未部署**：`voice_controller.py`、`chat_schema.py`、`chat_servcie.py`、`tcm_service.py`、`chat_controller.py`、`voice_prompt_v3.py`、`assets/system_prompt_v3.0.md`、`livekit-agent/agent.py` 需一起 rebuild 镜像/重启 Agent；否则：
- interrupt 只在旧后端，插话后旧回复可能继续；
- partial ASR 不生效；
- V3 不生效；
- LiveKit barge-in 的 Agent 丢弃逻辑不生效。

生产 `/health` 已实测 healthy；测试账号登录与 livekit-token 均 200。部署必须用户提供 `DEPLOY_PASS`/正式发布窗口，不能静默发。

# Qwen-Audio-Live 接入（灵动康养语音试点）

> 版本：2026-12-03；状态：后端桥接 + Android 后台会话已完成，真机 50 轮/发布待用户声学验收。
> 供应商文档：<https://help.aliyun.com/zh/model-studio/qwen-audio-live>

## 1. 目标与结论

- 目标：在保留腾讯 ASR/TTS 兜底的前提下，用 Qwen-Audio-Live 把语音交互做到“说完即答、可打断、不弹页面”。
- 结论：`/api/v1/voice/qwen` 已可完成真实 16k 语音上行、24k 音频下行、字幕、单轮结束保留会话、说“本轮结束/下次再聊”关闭会话。
- 实测：一句 2 秒语音，语音发完约 **2 秒内**开始回音频；单轮问答可拿到真实睡眠数据（8 小时 11 分）。
- 手机端：`QwenVoiceSession` 在 `WakeWordService` 内后台运行，不启动 `RealtimeVoiceActivity`。

## 2. 供应商参数（华北2 业务空间）

| 项 | 值 |
|---|---|
| WebSocket | `wss://llm-f83y7kz31abr35wa.cn-beijing.maas.aliyuncs.com/api-ws/v1/live?model=qwen-audio-3.1-live` |
| 前台模型 | `qwen-audio-4.0-realtime-preview` |
| 轮次模式 | `turn_detection.type = duplex` |
| 任务模式 | `delegation.type = client` |
| 上行 | 16 kHz / 16 bit / mono PCM，`session.input_audio.append` |
| 下行 | 24 kHz / 16 bit / mono PCM，`session.output_audio.delta` |
| 音色 | 默认 `yunshu` |

**注意**：`qwen-audio-3.1-live` 不支持 `duplex`，必须用 `qwen-audio-4.0-realtime-preview` 作为 `session.model`；
`3.1-realtime-flash` 会报 `Frontend provider does not support the requested turn mode`。

## 3. 后端桥接

文件：`zhongyi-agentic/backend/app/src/controller/voice_controller.py`（`@router.websocket("/qwen")`）。

- 鉴权：客户端带 `token` + `member_id`，与 `/voice/realtime` 一致。
- 建连：服务端用 `QWEN_API_KEY`（或 `DASHSCOPE_API_KEY`）连 Live；`QWEN_WORKSPACE_ID` 默认上述空间。
- 音频：
  - 客户端二进制帧入队，服务端 `audio_pump` 每 20 ms 发一帧 `session.input_audio.append`，抵消 TCP 合包造成的 Qwen 端突发；
  - `session.output_audio.delta` 转成客户端事件 `audio_start / audio_chunk / audio_end`，`rate=24000`。
- 轮次：`session.turn.end` 只结束本段音频，不关会话；`session.closed/error` 才发 `end`。
- 结束：输出字幕命中“本轮结束/下次再聊/退下了”时发送 `end` 并关闭上游，停止按秒计费。
- 真实数据：建会话前调用内部 `/voice/command` 预取昨晚睡眠、最近血压/心率/今日步数，写入 Qwen `instructions`，避免“看不到数据”。
- 日志：`[voice-qwen] data context=...`、`downstream event=...`、`downstream fail: ...`。

## 4. Android 后台会话

文件：`hardware/android/app/src/main/java/com/lingdong/kangyang/voice/QwenVoiceSession.java`。

- `WakeWordService.handleWakeCommand` 唤醒后调用 `startQwenVoiceSession()`，不启动任何 Activity。
- `AudioRecord`：16 kHz、mono、`VOICE_COMMUNICATION`（优先，带 AEC），640 字节/帧。
- 发送：`ws.send(ByteString)`；25 ms/帧保守节流，启动后丢 250 ms 积压缓冲。
- 播放：收到 `audio_start` 初始化 24 kHz `AudioTrack`；`audio_chunk` Base64 解码写入。
- 收尾：`end/error/断开/180 秒上限` → 释放麦克风与播放器 → 回调 `WakeWordService` 恢复常驻唤醒。
- 没有页面、没有通知变化；失败时回退现有 `handleWakeCommand` 旧链路。

## 5. 回答规则（与 2026-12-03 规则总表一致）

1. 安全：Qwen 指令要求急症第一句拨 120、不诊断/不处方/不改药；
2. 真实数据：预取 `/voice/command` 结果进系统指令，个人数据不得回答“看不到”；
3. 知识库：现有 `/companion/stream` 已按 **安全 → 数据 → 知识库 → LLM** 排列；
4. 大模型：仅在 Qwen 会话内做口语化回复；
5. 不弹页面：Qwen 走后台服务，`RealtimeVoiceActivity` 只保留手动调试入口。

## 6. 配置与回滚

生产 `backend/.env`（不提交仓库）：

```
QWEN_API_KEY=<rotate-after-test>
QWEN_WORKSPACE_ID=llm-f83y7kz31abr35wa
QWEN_LIVE_ENDPOINT_MODEL=qwen-audio-3.1-live
QWEN_LIVE_MODEL=qwen-audio-4.0-realtime-preview
QWEN_LIVE_VOICE=yunshu
```

2026-12-07 起，PC 管理端「模型配置中心 → 实时语音（Qwen-Audio-Live）」可直接维护：
主服务商阿里云百炼（`QWEN_API_KEY` + 业务空间 ID）、接入点模型 `qwen-audio-3.1-live`；
API易 `qwen3.5-omni-flash-realtime` 作为备选服务商入口保留。改完点「保存并生效」即时注入进程环境。

回滚：

- Android：`WakeWordService.startQwenVoiceSession()` 返回 false 或删除该调用即回到腾讯 ASR/TTS 旧链路；
- 后端：删除 `/qwen` 路由或撤销 `voice_controller.py` 备份（`_scratch/deploy_backend_fix.py` 自动备份）；
- 计费：会话只在唤醒后创建，`end/error/180s` 自动关闭；无需额外清理。

## 7. 验证记录

- 后端真实语音：`speech_sent_s 1.96 / first_audio_s 1.96 / reply 8 小时 11 分钟`；
- 52 句批量（首版，无尾部静音）：40 句有文字字幕，其余为仅音频；需在真人声测试中复核；
- Android 日志：`qwen connected → qwen mic started → qwen track start rate=24000`；
- 限流修复后：`input_audio_rate_limit_exceeded` 不再出现（服务端 20 ms 队列 + 客户端 25 ms 节流）。

## 8. 未完成（发布前必须闭环）

- [ ] 用户真人声“你好小安 → 我昨晚睡得如何 → 本轮结束”验收；
- [ ] 50 轮真实对话/打断/延迟 + 崩溃缓冲检查；
- [ ] `_scratch/release_gate_voice.py` 的 `VOICE_GATE PASS`；
- [ ] 用户明确“可以发布”后，才允许 `_scratch/publish_next.py --execute`（USB 调试期只 adb install）。

# Metalio 语音延迟/截断排查（2026-12-04）

## 现象

- 说“小安”约 6 秒才回；
- 回答经常说几个字就停；
- 音色与原厂不同，整体不如原厂顺滑。

## 根因

1. **串行级联延迟**（不是 token 问题）
   `VAD 静音判定 → listen stop → 腾讯流式 ASR final → LLM 首 token → 腾讯 TTS 首包 → 设备解码播放`。
   每一段都要几十毫秒到数秒，LLM 首 token 是最大头；原厂是实时语音模型/全双工，不经过这条串行链。
2. **说几个字就停 = 无 AEC 的 VAD 自打断**
   设备 `aec_mode_ = kAecOff`；TTS 播放时麦克风仍会收到自己的声音/环境声，VAD 触发
   `VAD barge-in while speaking` → `AbortSpeaking` → 服务端 `cancel_answer` 发 `tts stop`，回答被截断。
3. **音色不同**
   我们走腾讯 TTS，原厂走它自己的实时语音音色；token 只做鉴权，不决定音色。

## 本轮修复

| 项 | 改动 |
|---|---|
| 唤醒首音 | 后端 `answer()` 增加唤醒 fast path：ASR 为“小安/你好小安”等时直接 `speak_short("我在")`，**不进 LLM** |
| 每轮垫句 | 已删除；不再重复“嗯，我在听/我在” |
| 自打断 | 固件暂时移除 speaking 期间的 VAD barge-in（无 AEC 时必自断），保证回答完整 |
| 收尾延迟 | VAD 静音阈值 1s→0.7s；主循环 clock tick 1s→200ms |
| 文案 | 等待提示统一“我先思考下，请稍等”（Android 11 语言） |

## 验证

- 模拟设备 WS（`_scratch/run_ws_member_test.py`，16k WAV“小安”）：
  `STT 小安` → `TTS sentence_start 我在` → `TTS stop`，没有 LLM 环节；
- 后端日志 `wake ack device=...`；
- 固件已烧录，启动正常（`CareRing: screen created mode=C`、单一 WS 会话）。

## 与原厂的差距（下一步）

- 要接近原厂“几乎立刻开口、可自然打断”，需要把 Metalio 从 **串行级联** 换成 **实时语音模型**：
  Qwen 实时/全双工（用户优先级 2），设备只做 Opus 收发；配合 AEC 后再恢复 barge-in。
- 在切换前，本轮的“唤醒 fast path + 不垫句 + 不自打断 + 更快收尾”能先解决 6 秒唤醒和说一半停的问题。
- 音色要一致，需要换成与 Qwen/原厂相同的音色，而不是腾讯默认音色；这属于实时链路改造的一部分。

## 备注

- 真机声学复测仍受现场环境声影响；模拟设备 WS 只证明后端路径，不替代真人听感验收。
- 不要用“重启/清 token”解释延迟；token 链路已单独验证通过（`docs/xiaozhi-token-flow-2026-12-04.md`）。

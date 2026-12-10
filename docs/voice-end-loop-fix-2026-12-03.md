# “本轮结束”后反复说“好的，我先退下了”修复（2026-12-03）

## 现象

用户说“本轮结束/退下/停止”后，收尾语“好的，我先退下了。需要时再叫我。”反复播报，无法安静结束。

## 根因

1. **实时语音后端 worker 没有真正结束**
   `voice_controller.py` 的 `/voice/realtime` 命中结束语后只 `emit end/closed`，随后 `continue`。
   worker 继续消费 ASR 队列里剩余的“本轮结束/退下”切片，每片再次触发同一段告别 TTS，形成循环。

2. **客户端重复处理 end/closed**
   `RealtimeVoiceActivity` 对 `end`、`closed` 各安排一次延迟关闭；`VoiceActivity`、
   `CloudVoiceActivity` 没有结束幂等标记，TTS 尾音被识别时可能再次进入结束分支。

3. **录音页“停止”还会关闭常驻唤醒**
   `CloudVoiceActivity` 的 `VoiceStopPhrase` 分支调用 `ACTION_STOP`，违反“停止只结束本轮”的既有规则。

## 修复

### 后端

- 增加 `ended` 会话级标志；命中结束语时：
  - `ended=True`、`processing=False`；
  - 取消当前 answer task；
  - 只发一次 `end` + 收尾 TTS + `closed`；
  - `break` 退出 worker，不再消费后续队列；
  - WebSocket 主循环检测 `ended` 后停止。
- 结束语仍只结束本轮，不关闭常驻唤醒。

### Android

- `RealtimeVoiceActivity`：新增 `endHandled`，`end/closed` 只处理一次，避免重复关闭/重复延迟。
- `VoiceActivity`：新增 `endHandled`，重复识别结果不再重复播告别。
- `CloudVoiceActivity`：新增 `endHandled`；`VoiceStopPhrase` 分支改为只结束本轮，
  不再 `ACTION_STOP` 关闭唤醒。
- `WakeWordService` 结束语分支保持 `break`，只播一次“好的，下次再聊”。

## 发布

- Android **1.5.414 / 448**
- APK：`lingdong-kangyang-1.5.414.apk`
- 大小：89,465,613 字节
- SHA256：`3A0F86CECD6AF2D4A00D07018205CF9E71939BC6E65A3F19360A415DBD2A66A4`
- 线上清单已更新，APK HEAD 200；HarmonyOS 保持 1.2.46/1002046。
- 后端 `backend/worker/beat` 已重建 healthy。

## 验证

- Android `assembleDebug + lintDebug` BUILD SUCCESSFUL；
- 后端 `py_compile` 通过，容器内导入通过；
- 模拟器安装 1.5.414，WakeWordService 前台 microphone 服务运行；
- 语音技术门禁 `VOICE_GATE PASS`（emulator-5554，技术链路）；
- 真机重复播报需用户升级 1.5.414 后实测（当前无真机连接）。

## 边界

- 模拟器门禁只验证 TTS/ASR/静音/唤醒注入链路，不等于真机真人声学通过；
- 结束语修复依赖客户端升级到 1.5.414；仅升级后端时旧的 1.5.413 实时页仍可能重复关闭，建议同步升级 App。

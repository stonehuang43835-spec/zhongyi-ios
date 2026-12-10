# “小安帮我看看中午我睡了多久”无响应修复（2026-12-03）

## 现象

用户说“小安帮我看看中午我睡了多久”，小安没有回答；不是只漏了“午睡”数据，而是整句没有进入普通会话/查询链路。

## 根因（两个叠加）

1. **Qwen-Audio-Live 试点吞掉唤醒**
   `WakeWordService.handleWakeCommand()` 先调用 `startQwenVoiceSession()`，成功返回就直接 return。
   `QwenVoiceSession.start()` 在 WebSocket 还没连上时就返回 true；连接失败时只回调 `onEnded`，
   没有回退到原来的会话链路，所以用户完全听不到回答。

2. **唤醒词只认句首**
   `containsWake()` 原先只接受“你好小安/小安…”开头；用户自然语序“我让小安帮我看看…”会被过滤。
   本次用户说的“小安帮我看看…”虽然以“小安”开头，但为覆盖自然语序，一并放开到句首前 8 个字内。

## 修复

- 关闭 Qwen-Audio-Live 试点开关（`QWEN_VOICE_PILOT=false`），唤醒后统一回到已验证的后台会话链路；
  后续若重开试点，必须加“连接成功/首包超时”检测，失败自动回退。
- `containsWake()` 默认唤醒词允许出现在句首前 8 个字内，`extractWakeRemainder()` 去除唤醒词后
  保留“帮我看看中午我睡了多久”。
- 该句进入 `looksLikeDataQuery` → `/api/v1/voice/command` → `_query_health_data` 的午睡窗口；
  没有午睡记录时明确回答“今天中午没有监测到睡眠记录…”，不再无反应。

## 验证

- 模拟器安装 1.5.415 后注入原句：
  ```text
  debug wake text matched: 小安帮我看看中午我睡了多久
  session first text from wake chunk: 帮我看看中午我睡了多久
  session heard: 帮我看看中午我睡了多久
  ```
  证明唤醒词识别和剩余文本提取已正确。
- 后端 `/voice/command` 对“帮我看看中午睡了多久”返回：
  `今天中午没有监测到睡眠记录；戒指需要佩戴并完成同步才会有数据。`
- 模拟器测试时网络代理不可用，客户端报“网络连接失败”；这是测试环境网络问题，不是唤醒/查询逻辑问题。
- 发布 Android **1.5.415 / 449**；语音门禁在 emulator-5554 技术链路通过。

## 发布

- APK：`lingdong-kangyang-1.5.415.apk`
- 大小：90,469,664 字节
- SHA256：`D2CC2A61ABB78C343BEFCF93A552E129596F27FA7FE7E9E35505311F45C86AFA`
- 线上清单已更新，APK HEAD 200；HarmonyOS 保持 1.2.46/1002046。

## 边界

- 测试环境网络代理失效，没能端到端听到 TTS；真机需升级 1.5.415 后用同一句话验证。
- 如果真机仍无反应，下一步看 `WakeWord` 日志：
  - 没有 `debug wake text matched`/`wake word detected` → 唤醒拾音/ASR；
  - 有 `session heard` 但没有 `session query reply` → 网络或 `/voice/command`；
  - Qwen 试点已关闭，不会再静默吞唤醒。

# Qwen Live 优先、腾讯 TTS 回退（2026-12-04，1.5.424）

## 全局策略

1. **开放式康养对话**：唤醒首句是健康/康养问题时，优先建立 Qwen-Audio-Live；
   Qwen 先回应“我在”，再回答；回答最多播 3 句/约 220 字。
2. **Qwen 不可用**：WebSocket/上游握手失败、超时、发不出首句、能力不足时，自动回退腾讯 TTS，
   不再出现“Qwen 假成功吞掉唤醒、完全没反应”。
3. **确定性查询不交给 Qwen**：穿戴数据、天气、日期/时间、提醒/记录、结束语走
   后端确定性接口或腾讯短答，避免 Qwen 猜数据。
4. **腾讯 TTS 默认音色**：账号未设置 `voice_id` 时统一为 **101002**；客户端 TTS 缓存版本升到 v2，
   避免旧 101001/旧 Qwen 音频残留。
5. **Qwen 康养问答落库**：Qwen 侧完成一轮后写入同一 `conversations/messages`（`channel=voice_qwen`），
   不记录数据/天气/日期查询。

## 当前使用边界

- Qwen Live 是**实时语音会话引擎**，不是文本 TTS。文字对话框/一次性播报仍走腾讯 TTS；
- 仅有首句健康问题直接进入 Qwen；只说“小安”后停顿再问，当前会走腾讯“我在”+聆听，
  这是为了数据查询不被 Qwen 答偏；
- 真机麦克风/AEC/打断仍需在手机上复测；模拟器已通过技术门禁，但不能替代真人声学。

## 验证

- 生产 `/api/v1/voice/qwen` 握手返回 `ready=true`；
- 模拟器 1.5.424 唤醒“小安我最近睡眠不好怎么办”：
  - Qwen 回复“我在。可以先固定每天起床的时间…”；
  - 数据库新增 `voice_qwen` 会话，user/assistant 两条；
- 唤醒“小安帮我看看中午我睡了多久”：不启动 Qwen，走 `/voice/command` 确定性短答；
- Qwen 断开时自动回退腾讯，日志 `qwen handshake timeout/failure, fall back`。

## 发布

- Android **1.5.425 / 459**
- APK：`lingdong-kangyang-1.5.425.apk`
- SHA256：`295480F888B9E3522CEB36D358546FE927944DB4553E4E1CD4E9A5AFB82BC897`
- 下载：https://tend.ldityun.com/downloads/lingdong-kangyang-1.5.425.apk
- 线上清单已更新；HarmonyOS 保持 1.2.46/1002046。
- 后端 backend/worker/beat healthy。

## 仍需真机确认

- 黄磊账户升级 1.5.424 后，先清掉旧 TTS 缓存（客户端 v2 已自动换 key）；
- 真机听感：Qwen 是否明显比腾讯 101002 自然；
- Qwen 远场唤醒、AEC 打断、3 句截断是否自然；
- Qwen 不可用时腾讯回退是否无缝。

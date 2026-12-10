# 老人模式 + 语音交互专项设计（云 TTS 真人级，CPU 云服务器）

> 用户要求（2026-11-28）：老人用 App 不方便；全页面老人模式；支持“你好，小安”唤醒后直接语音记录“今日中午吃了黄瓜、辣椒炒肉”或问“今日我的身体状态怎么样”；所有记录按语音具体时间存档；自动把有用信息放入健康档案；TTS 必须真人级；可用云 TTS；后续把语音/TTS 成本重估进会员/TOKEN 套餐。

## 1. 结论与架构原则
- **必须实现**，但“真人级 TTS”不在自有 CPU 云服务器推理：由云厂商 GPU 推理，后端只做鉴权、代理、流式转发、缓存、成本计量。
- 自有云服务器保持 2–4C/8G CPU 即可；不采购 GPU；高并发时横向扩容 + Redis/OSS 缓存。
- 手机端负责 VAD/唤醒（离线 KWS）、录音、播放；ASR/TTS 可云端也可离线兜底。
- 复用现有：后端 `/api/v1/voice/tts|transcribe|turn|daily-brief`、Android `ServerTts`/`VoiceActivity`/`ElderMode`/`VoiceCommandRouter`、每日上报/健康事件/档案/干预引擎。

## 2. 端到端流程
1. 用户说“你好，小安”（或点大麦克风）；
2. 本地 VAD 判断说话，录音 16k mono，保留开始/结束时间；
3. ASR：云端主（阿里 Paraformer/Azure）或设备离线 sherpa-onnx 兜底；
4. 后端 `POST /voice/command`：LLM + 规则解析意图/槽位；
5. 业务执行：
   - 记录饮食/症状/用药/活动 → 今日上报 + 健康事件（source=voice, occurred_at, spoken_at, transcript）；
   - 查询今日状态 → 现有日状态/干预/档案数据回答；
   - App 控制（打开页面/提醒/紧急联系/家人）；
6. TTS：云厂商真人级音色，流式返回；固定高频话术用真人录音库优先；
7. 播报 + 屏幕大字显示转写/结果；可“撤销刚才那条”。

## 3. 云厂商选型（质量优先）
- **候选 A：阿里云百炼 CosyVoice / 智能语音交互**（国内低延迟、中文自然、情感/方言拓展）；
- **候选 B：Azure Neural TTS**（晓晓/云希等，SSML 成熟、稳定）；
- 现有 `tts-1-hd/nova` 保留为兜底；本地 MOSS-TTS-Nano 仅离线应急（不作为真人级主方案）。
- **质量门禁**：同一批 10–15 条康养话术（问候/餐食确认/今日状态/用药提醒/复查/紧急提示/慢速老人版）做盲听评分（自然度/清晰度/温暖度/多音字），≥5 名真实用户/同事评分，**主选必须明显优于现有 tts-1-hd** 才上线；否则换厂商/音色。
- 音色人设“小安”：优先厂商定制音色/声音复刻（需授权合规）；或真人录 100–200 条高频固定话术 + 动态 TTS 混合，兼顾真人与成本。

## 4. 技术栈
### 4.1 唤醒词
- Android：sherpa-onnx KWS（Apache-2.0）离线，手机 CPU；前台服务+通知；可配置关闭；备选 Porcupine（需授权）。
- Harmony：先大按钮/按住说；Core Speech Kit 自定义唤醒需真机 POC；不承诺与 Android 同样常驻。
- Web/iOS：按住说话/Siri/系统助手等价，不做常驻后台麦克风。

### 4.2 ASR
- 云端：阿里 Paraformer/讯飞/Azure；后端适配器 + 重试 + 超时；
- 离线：sherpa-onnx 中文流式（弱网/隐私）；模型按 ABI 打包，按需下载；
- 现有 `/voice/transcribe` 已支持 OpenAI 兼容 ASR，扩展厂商适配即可。

### 4.3 语音指令（后端新服务）
`voice_command_service`：
- 输入：ASR 文本、language、member_id、spoken_at/ended_at；
- LLM JSON + 规则兜底解析：
```json
{"intent":"record_daily","meal_period":"lunch","items":["黄瓜","辣椒炒肉"],
 "occurred_at":"2026-11-28T12:05:00+08:00","time_confidence":"high",
 "symptoms":[],"medications":[],"note":""}
```
- 时间解析：精确时间/“中午/晚上/早上/昨天”等 → occurred_at/period；无法确定时保留 spoken_at + period，不虚构分钟；
- 安全：不诊断、不剂量；症状/用药低置信转“待确认”；紧急词直接安全话术。
- 档案自动归档：规则+置信度；症状/用药/高风险优先；饮食作为趋势素材；去重；可撤销。

## 5. 数据模型（新增/扩展）
- `voice_utterances`：id/account_id/member_id/spoken_at/ended_at/transcript/intent/time_confidence/occurred_at/audio_ref/result_type/result_id/status(processed/pending/undone)/created_at。
- `voice_usage`：account_id/feature(tts/asr)/provider/chars/seconds/cost_cents/request_id/created_at。
- `daily_reports`：增加 `source`（已有 manual|voice）、`voice_utterance_id`、`occurred_at`、`transcript`。
- `health_events`：source=voice、voice_utterance_id、occurred_at、confidence。
- 音频：优先不长期保存原始音频；若保存走 OSS，按用户同意与保留期（默认 7 天，可配置）。

## 6. API
- `POST /api/v1/voice/command`（文本；返回 intent/发生时间/执行结果/回答文本/audio_base64 可选）；
- `POST /api/v1/voice/transcribe`（已有，音频→文本；补厂商适配与 usage 计量）；
- `POST /api/v1/voice/tts` / `GET /tts`（已有，增加 provider/voice_persona/streaming/SSML）；
- `GET /api/v1/voice/utterances/{id}`、`POST /voice/utterances/{id}/undo`；
- `GET /voice/health` 返回 TTS/ASR provider、音色、延迟、成本开关；
- 10 语言；错误统一专业话术，不泄漏 HTTP/JSON。

## 7. 客户端改造
### Android
- ElderMode 全页面：字号 1.3–1.5x、按钮 ≥48/56dp、首页仅今日行动/语音/紧急联系/家人；所有页面适配；
- VoiceActivity：录音上传云端 ASR（无系统服务也能用）；保留系统 ASR/离线 sherpa 兜底；
- 唤醒词：前台服务+KWS；无网络也能唤醒，录音后再上传；
- TTS：ServerTts 增加云真人音色；支持打断/重播/老人慢速；
- 记录：语音转写展示 + 时间 + “修改/撤销/存档”按钮。
### HarmonyOS
- ElderMode 全页面；大按钮/按住说话；云端 ASR/TTS；唤醒词 POC，失败用大按钮；
- 与 Android 同流程/字段/文案/i18n。
### Web / iOS
- 老人模式大字号；语音按住说话；同一后端 API；iOS 后续按规范接入。

## 8. 成本与套餐重构（后续必做）
- 计量：每次 ASR 秒数、TTS 字符数、厂商、成本分；落 `voice_usage`；
- 成本估算（以厂商报价为准）：TTS 约 0.1 元/千字量级、ASR 约 0.02–0.1 元/分钟量级；一次语音交互约 100–250 字 + 10–30 秒音频，成本约 0.02–0.1 元；
- 套餐：会员额度增加“语音次数/语音分钟/语音字符”或把语音消耗折算 TOKEN 点数；**保证整体毛利 ≥40%**；TOKEN 包增加语音包；后台可配置单价/安全系数；先采样实测再定最终数值。
- 缓存/固定话术真人录音库降低 TTS 成本；长文本先摘要再 TTS。

## 9. 隐私/安全
- 首次使用语音需明确授权麦克风/唤醒词常驻/云端录音；提供一键关闭；
- 云端 TTS 只传文本（不含手机号/完整档案），ASR 音频按最小化上传；
- 敏感数据脱敏；音频保留期可配置；可删除；
- 医疗安全：不诊断/不剂量/不承诺疗效；急症/心理危机优先 120/12356/家人；
- 唤醒误触发、方言/噪声需重试与文字兜底。

## 10. 分阶段交付（目标：全面完成）
- **P0（2 周）**：全页面老人模式；录音上传云 ASR；语音记录饮食/症状/活动 + 今日状态问答；时间戳/自动归档/撤销；云真人 TTS 试点；Android/Web/鸿蒙按住说话验收。
- **P1（2–3 周）**：Android 离线唤醒词“你好，小安”+前台服务；鸿蒙唤醒 POC/等价；语音指令全集；TTS 音色“小安”与固定话术录音库；多语言。
- **P2（2 周）**：全端一致性、弱网/厂商故障兜底、成本计量接入会员/TOKEN、隐私合规、真机全链路验收、发布。
- 验收：真实老人/家属试用；UI 大字号检查；10 条语音指令准确率；TTS 盲听评分；时间戳/归档正确性；断网/厂商故障；10 语言。

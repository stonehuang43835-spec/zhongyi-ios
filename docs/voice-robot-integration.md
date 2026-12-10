# 语音机器人硬件接入指南（老人陪护）

状态：后端语音网关已实现并实测（2026-11-21）。目标设备：放在老人家里、以语音陪伴/康养问答/健康提醒为主的机器人或桌面音箱。

> 2026-12-01 更新：实时语音链路（`/voice/realtime` WS、barge-in、离线 TTS）落地后，硬件选型与"真人级"改造见 [voice-robot-hardware-2026-12-01.md](voice-robot-hardware-2026-12-01.md)；本文 §3 旧型号表以新文档为准。

## 1. 结论先行

推荐架构：**设备端离线唤醒词 + VAD + 本地 ASR + 本地 TTS；后端只负责 Agent 文本对话**。这样：
- 老人说完到机器人开口约 **3 秒**（实测后端首句 2.4s + 本地 TTS 0.3s）；
- 断网时仍能完成唤醒/简单提醒，网络恢复再补对话；
- 不把家庭隐私音频持续上传云端，只上传识别后的文本；
- 不依赖云端 TTS 的按句延迟与费用。

后端已提供：
- `POST /api/v1/voice/turn/text-stream`：**推荐**，逐句返回文本，设备本地 TTS 播报（实测首句 **2.4s**、整轮 **4.0s**）；
- `POST /api/v1/voice/turn`：文本 → Agent 回复；可选服务端 TTS（mp3 base64，实测 14s 冷启动，作为无本地 TTS 设备的兜底）；
- `POST /api/v1/voice/tts`：文本 → mp3（tts-1，实测约 3s/句）；
- `POST /api/v1/voice/transcribe`：音频 → 文本（需配置云 ASR；当前工作区未配置，默认设备本地 ASR）；
- `GET /api/v1/voice/daily-brief`：问候 + 今日健康待办/提醒（实测返回 17 件待办摘要）；
- `GET /api/v1/voice/health`：TTS/ASR 能力探测。

## 2. 设备侧状态机（建议）

```
待机（麦克风本地缓冲，不上传）
  └─ 唤醒词「小灵/康养助手」→ 提示音「我在」
       └─ VAD 检测说话开始 → 录音（最长 15s，静音 700ms 结束）
            └─ 本地 ASR → 文本
                 ├─ 命中急症/危机关键词（胸痛、呼吸困难、想自杀…）→ 本地直接播报 120/12356，同时上传文本触发后端工单
                 └─ 正常 → POST /voice/turn/text-stream（Bearer 设备账号 token）
                      └─ 收到第一句 → 本地 TTS 播报（可打断：检测到唤醒词/按键立即停止播放）
                           └─ 后续句子排队播报；结束回到待机
```

老人交互要点：
- 说话语速慢、句子短；TTS 速度 0.9–1.0；
- 每句不超过 25 字，允许「没听清，请再说一遍」；
- 支持 **一键 SOS**（本地直接拨打亲情号码/120，不依赖网络）；
- 支持 **重复上一条**、**声音大一点**、**再说慢一点** 等本地指令，不送后端；
- 夜间模式降低音量/亮度；麦克风物理开关 + 指示灯，未唤醒不上传音频。

## 3. 硬件选型（按预算）

| 档位 | 主控 | 内存 | 适合 | 说明 |
|---|---|---|---|---|
| 入门 | ESP32-S3 + 云端 ASR/TTS | 8MB PSRAM | 桌面小音箱 | BOM 低，但离线 ASR/TTS 弱，依赖云；首音 1–2s（云） |
| 推荐 | 瑞芯微 RK3566/RK3568（Android 11/13） | 2–4GB | 老人陪护机器人 | 可跑 Android 原生中文 TTS、离线唤醒词、sherpa-onnx；生态成熟 |
| 推荐 | 树莓派 4B/CM4（Linux） | 2–4GB | 桌面/移动底盘 | 跑 sherpa-onnx + piper/VITS，成本低；需自做音频 HAT |
| 高配 | RK3588 / 高通 QCS6490 | 8GB | 带屏、视频通话、跌倒检测 | 可加摄像头做跌倒/表情，但注意隐私 |

音频：2–4 麦阵列（回声消除/降噪）、3W 全频扬声器、硬件静音键；Wi-Fi 2.4/5G + 可选 4G；RTC 电池保证提醒时间。

## 4. ASR / TTS 选型

### ASR（推荐离线）
- **sherpa-onnx**（Apache-2.0）：流式中文 Paraformer/Zipformer，ARM64 可跑，首字约 300–800ms；
- Vosk 中文小模型（低配备选）；
- 云端：阿里云智能语音、讯飞、腾讯云、百度——需要账号/密钥/计费，适合作为离线失败兜底；
- 后端 `/voice/transcribe` 已按 OpenAI 兼容接口实现，配置 `VOICE_ASR_BASE_URL / VOICE_ASR_API_KEY / VOICE_ASR_MODEL / VOICE_ASR_LANGUAGE` 即可代识别；**不要把云 ASR 密钥放设备端**，由后端代理。

### TTS（推荐本地）
- Android：系统 `TextToSpeech` 中文引擎（免费、离线、首音 <500ms）；
- Linux：piper / sherpa-onnx VITS 中文模型（离线、可调语速）；
- 备选：后端 `tts-1`（当前可用，`nova` 女声、speed 0.95），适合无本地 TTS 设备；按句调用延迟约 2–3s，建议整段一次合成。

## 5. API 契约（设备调用）

设备账号：用家庭里一位成员的账号登录，token 存设备安全区；建议后续加设备注册/设备级 token。
所有接口走 HTTPS（生产用反向代理证书）；请求头 `Authorization: Bearer <access_token>`，可选 `X-Device-Id`。

### 5.1 文本流式对话（推荐）
```http
POST /api/v1/voice/turn/text-stream
Content-Type: application/json

{"text":"我最近有点失眠，晚上睡不好，怎么办？","conversation_id":"可选","member_id":"可选"}
```
响应 `text/event-stream`：
```text
data: {"type":"sentence","text":"失眠先别着急，先把作息稳下来，通常比急着吃助眠药更安全。"}
data: {"type":"sentence","text":"今晚试试三件事：……"}
data: {"type":"done","conversation_id":"...","reply":"完整回答","query_type":"tcm-wellness","clinical_safety":{...}}
data: [DONE]
```
设备收到第一句立即本地 TTS；急症/危机时 `clinical_safety` 会给出级别，设备应同时触发 SOS。

### 5.2 非流式（无本地 TTS 兜底）
```http
POST /api/v1/voice/turn
{"text":"...","include_audio":true,"voice":"nova","speed":0.95}
```
返回：`reply`、`audio_base64`（mp3）、`query_type`、`clinical_safety`。
> 实测整轮约 14s（Agent + 云端 TTS），老人体验一般；优先 text-stream + 本地 TTS。

### 5.3 每日问候
```http
GET /api/v1/voice/daily-brief?include_audio=false
```
返回问候语、今日待办数/逾期数、最近提醒、成员名；可加 `include_audio=true` 生成 mp3。

### 5.4 能力探测
```http
GET /api/v1/voice/health
```

## 6. 安全与隐私（老人场景必须做）

- **不上传持续音频**：仅唤醒后上传/本地识别；麦克风物理开关+指示灯；录音缓存 24h 内删除。
- **急症/危机**：本地规则优先（胸痛/呼吸困难/意识不清/自杀念头 → 直接播报 120/12356 + 通知家属），后端 `clinical_safety` 二次确认并创建工单。
- **用药**：只播报提醒与安全提示，不给剂量/处方；冲突时提示咨询医生。
- **家属绑定**：设备绑定 `member_id`；家属在 `/records` 查看记录、待办与预警；设备端可一键呼叫家属。
- **数据**：健康数据加密存储；账号 token 加密保存；OTA 签名；日志脱敏。
- **合规**：定位为康养陪伴辅助，不做诊断/治疗；需要医疗器械/等保资质时另行评估。

## 7. 实测记录（本机）

| 项目 | 结果 |
|---|---|
| `/voice/health` | 200；TTS configured=true（tts-1，nova）；ASR configured=false |
| `/voice/tts`（24 字） | 200，60KB mp3，约 **2.9s** |
| `/voice/turn`（失眠，含服务端 TTS） | **14.3s**，回复 144 字，mp3 670KB（冷启动） |
| `/voice/turn/text-stream`（失眠） | 首句 **2.4s**，整轮 **4.0s**（本地 TTS 路径） |
| `/voice/daily-brief` | 200，问候+17 件待办/逾期摘要 |
| `/voice/transcribe` | 503：提示配置 ASR 或设备本地识别（未配置云 ASR） |

## 8. 落地路线

1. **P0（1–2 周）**：Android 盒子/RK3566 样机，本地唤醒词+系统 TTS+云端/离线 ASR；接 `/voice/turn/text-stream`；一键 SOS；家属绑定。
2. **P1（2–4 周）**：离线 ASR（sherpa-onnx）、离线 TTS、打断/重复/音量指令；每日问候与用药提醒；断网兜底。
3. **P2（4–8 周）**：设备注册与 OTA、多设备/多老人、家属端语音留言、跌倒检测（摄像头需单独隐私评估）、运营后台设备状态。
4. **生产化**：HTTPS、设备级 token/mTLS、限流、监控、备份、等保/隐私评估。

## 9. 模拟客户端

`scripts/voice_robot_sim.py` 演示登录、流式对话、每日问候与保存 mp3（Windows/Linux 均可，仅标准库）：

```powershell
$env:ZHONGYI_BASE='http://localhost:7640'
$env:ZHONGYI_EMAIL='records_demo@example.com'
$env:ZHONGYI_PASSWORD='Demo123456'
python scripts/voice_robot_sim.py --ask "我最近有点失眠怎么办" --text-stream
python scripts/voice_robot_sim.py --brief
```

## 10. Android + ESP32 具体落地（2026-11-21 补充）

### Android 主机（推荐，离线优先）
参考工程：`hardware/android`（Android Studio 直接打开）
- 本地唤醒/按键 → 系统 `SpeechRecognizer`（`EXTRA_PREFER_OFFLINE=true`，需设备安装中文离线语音包）；
- 后端 `POST /voice/turn/text-stream` 逐句文本 → 系统 `TextToSpeech` 播报；
- 夜间 `GET /voice/offline-pack?include_audio=true` 缓存今日待办/提醒/问候 + mp3，断网仍可播报；
- 一键 SOS：`ACTION_CALL tel:120`（无权限时打开拨号盘）；
- 设备绑定家庭成员账号 token；生产改设备 token + HTTPS + EncryptedSharedPreferences。
- 可替换为 sherpa-onnx AAR + 中文 streaming 模型，提升离线识别率。

### ESP32-S3 卫星（低成本，非完整离线开放对话）
参考工程：`hardware/esp32`（PlatformIO）
- 离线：DFPlayer 预录音频提示 + 缓存今日待办文本 + SOS 按键；
- 在线：固定短句（我不舒服/今天注意什么）→ `/voice/turn` → 串口打印/后续接 mp3 播放；
- 开放语音识别/合成不建议单 ESP32-S3 实现：需 ESP-SR WakeNet/MultiNet 或云 ASR/TTS；
- 推荐拓扑：Android 主机负责开放对话；ESP32 放卧室/卫生间做按键/SOS/提醒卫星。

### 离线包格式（`/voice/offline-pack`）
返回 `text`、`reminders[]`、`alerts[]`、`emergency_script`、`commands[]`、`valid_until`，可选 `audios[]`（key/text/mp3 base64）。设备每天夜间同步一次，断网播报缓存内容。


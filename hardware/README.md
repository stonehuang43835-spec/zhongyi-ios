# 语音机器人硬件端（Android + ESP32-S3）

后端语音网关已就绪（[docs/voice-robot-integration.md](../../docs/voice-robot-integration.md)），本目录是两种硬件的参考实现。

## 平台分工（重要）

| 能力 | Android 主机（推荐） | ESP32-S3 卫星（低配） |
|---|---|---|
| 离线唤醒词 | 可接 sherpa-onnx/Porcupine | ESP-SR WakeNet（需集成） |
| 离线 ASR | 系统 SpeechRecognizer 离线包 / sherpa-onnx | 仅固定指令（ESP-SR MultiNet）；开放对话需云 |
| 离线 TTS | 系统 TextToSpeech | 无；DFPlayer 预录音频 |
| 开放问答 | ✅ 后端 Agent | 仅固定短句/在线 |
| 离线提醒 | ✅ 缓存文本+mp3 播报 | ✅ DFPlayer 预录音频/屏幕 |
| 一键 SOS | ✅ 系统拨号 | ✅ GPIO 联动电话模块/Android |
| 成本 | 较高（2–4GB Android） | 低（ESP32-S3） |

**结论**：老人陪护主机用 Android；ESP32-S3 适合做卧室/卫生间等低成本卫星，复杂语音交给 Android 或云端。

## Android
见 [`android/README.md`](android/README.md)：本地 SpeechRecognizer（离线优先）+ 系统 TTS + `/voice/turn/text-stream` + `/voice/offline-pack` 缓存 + SOS。

## ESP32-S3
见 [`esp32/README.md`](esp32/README.md)：Wi-Fi + 按键/固定短句 + 后端 Agent + DFPlayer 离线提示音；完整离线开放语音不建议单 ESP32 实现。

## 联调地址
- 后端：`http://<PC局域网IP>:7640`（生产必须 HTTPS + 设备 token）
- 语音能力探测：`GET /api/v1/voice/health`
- 文本流：`POST /api/v1/voice/turn/text-stream`
- 离线包：`GET /api/v1/voice/offline-pack?include_audio=false`
- 设备账号：先用家庭成员账号登录获取 Bearer token；后续做设备注册/设备 token。

## 已构建 Android APK
`android/lingdong-voice-robot-debug.apk`（Android 11/13，minSdk 26/targetSdk 34，debug 签名）。安装与联调步骤见 `android/README.md`。


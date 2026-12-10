# ESP32-S3 低配语音卫星（参考实现）

## 定位（重要）
ESP32 没有足够算力做**离线开放语音识别/合成**。它适合做 Android 主机旁边的低成本卫星：
- 离线：按键唤醒、固定提示音（DFPlayer 预录音频）、缓存今天待办文本、一键 SOS 提示；
- 在线：固定短句（如「我不舒服」「今天要注意什么」）→ 后端 Agent → 服务端 TTS mp3 → 扬声器播放；
- 开放对话/老人自由说话：需 **ESP-SR WakeNet/MultiNet**（固定指令）或云 ASR；完全离线开放对话请用 Android 主机。

## 硬件
| 模块 | 型号 | 接口 |
|---|---|---|
| 主控 | ESP32-S3-DevKitC-1（8MB PSRAM） | — |
| 麦克风 | INMP441 / ICS-43434 | I2S |
| 功放 | MAX98357A + 3W 扬声器 | I2S |
| 离线提示音 | DFPlayer Mini + microSD | UART |
| SOS | 独立红色按键 | GPIO |

## 预录音频（microSD `/mp3/`）
- `0001.mp3`：爷爷/奶奶您好，我在。
- `0002.mp3`：今天有健康提醒，请记得完成。
- `0003.mp3`：网络没有连接，我先提醒您。
- `0004.mp3`：正在呼叫急救，请稍等。
- `0005.mp3`：已发送给家人。

## 关键约束
- 服务端 TTS 返回 mp3；ESP32 播放需要 ESP8266Audio 解码 + PSRAM 缓冲，短句可用；
- `/voice/turn` 的 `audio_base64` 较大（100KB+），生产建议用 `/voice/tts` GET 直链或让 Android 主机播放；
- 离线提醒没有动态 TTS，需要预录或 Android 主机播报；
- 唤醒词建议 ESP-SR WakeNet「小灵」；本参考用按键触发，便于先联调。

## 构建
1. PlatformIO 打开 `hardware/esp32`；
2. `include/config.example.h` 复制为 `config.h`，填 Wi-Fi/后端/token；
3. `pio run -t upload`；串口 115200 查看日志。

## 状态机
```
按键短按：固定短句（我不舒服）→ POST /voice/turn → 串口打印回复
按键长按：串口打印离线缓存待办 + DFPlayer 提示音
SOS：GPIO 触发外接电话模块/联动 Android（本参考打印并请求 Agent）
开机：连 Wi-Fi → GET /voice/offline-pack 缓存文本 → 断网打印缓存
```

## 生产化 TODO
- ESP-SR WakeNet 唤醒 + MultiNet 离线固定指令；
- 设备注册/设备 token、HTTPS/证书校验、OTA；
- 录音上传（云 ASR）或与 Android 主机 BLE/Wi-Fi 协作；
- 跌倒检测（毫米波/摄像头）需单独隐私评估。

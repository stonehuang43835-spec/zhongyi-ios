# 实时语音协议（Android / HarmonyOS / iOS / 设备端共用）

状态：从生产代码提取的现行契约（2026-12-01，Android 1.5.319/353，未发布）。三端与机器人设备端**必须照此实现**，不允许各自造一套。

## 1. 结论与定位

- **"三端支持"靠协议，不靠硬件**：机器人本体只跑一个系统（推荐 Android/RK3568），鸿蒙/安卓/iOS 是**客户端**，共用同一条后端链路。
- 端到端有三条可用链路，按优先级：
  1. `WS /api/v1/voice/realtime`：**通用底线**，三端 + 设备端都实现这一条；
  2. `POST /voice/turn/text-stream`（SSE 逐句文本）：无 WebSocket 能力的端/降级用；
  3. LiveKit WebRTC（`GET /voice/livekit-token`）：音质与打断最好，但只有 Android 已实现，Harmony/iOS 依赖各自 WebRTC 库，暂不作为三端基线。

## 2. 连接

```
wss://<host>/api/v1/voice/realtime?token=<access_token>&member_id=<member_id>&lang=zh-CN
可选：&conversation_id=<可持续多轮>
```

- `token` / `member_id` 缺失 → 服务端 `close(4401)`，客户端必须提示重新登录而不是重连死循环。
- 生产走 wss + 反向代理证书；设备端 token 建议改为**设备级 token**（当前是成员账号 token，可远程吊销前不要量产）。

## 3. 上行（客户端 → 服务端）

| 类型 | 内容 | 说明 |
|---|---|---|
| 二进制帧 | 16kHz / 16bit / 单声道 / 小端 PCM | 建议 20ms 一帧 = 640 字节；连续推流，不做本地 VAD 也可以 |
| 文本 JSON | `{"type":"interrupt"}` | 用户插话/按键打断：服务端取消当前回答与 TTS 队列，回到聆听 |
| 文本 JSON | `{"type":"stop"}` 或 `{"type":"close"}` | 主动结束会话 |

服务端自己做 VAD（不是客户端做）：

- RMS 门限 **420** 判定开口；
- 静音 **0.55s** 判定一句话结束；
- 单句缓冲最小 3200 字节（100ms），最长 **20s** 强制切句；
- 每句最多 2 次 partial 识别（每 1.5s 一次），仅用于界面提示，**不代表真流式 ASR**。

## 4. 下行（服务端 → 客户端）

| type | 字段 | 客户端处理 |
|---|---|---|
| `status` | `text` | 状态条/指示灯（"正在识别…"/"我在听"） |
| `partial` | `text` | 实时字幕（可覆盖上一行） |
| `asr` | `text`, `date` | 确认的整句识别结果 |
| `reply` | `text`, `append` | 文本逐句下发；`append=true` 表示追加到当前气泡 |
| `audio` | `data`（base64 mp3） | 入播放队列，**按到达顺序播，不并发** |
| `pause` | `ms` | 播完上一条后停顿（最多 1500） |
| `conversation` | `conversation_id` | 保存会话 id，下轮带上 |
| `end` | `text` | 用户说了结束语（本轮结束/拜拜/退下），随后会 `closed` |
| `closed` | — | 服务端主动收尾，客户端关闭或回到待机 |
| `error` | `text` | 提示"实时语音服务暂时不可用"，可回落到 §1 的 2 号链路 |

音频是**按句 mp3**，不是流式 PCM：客户端需要能解 mp3（Android MediaPlayer、iOS AVAudioPlayer、鸿蒙 AVPlayer、ESP32 用 esp-audio-libs）。

## 5. 客户端必须做的四件事

1. **播放队列**：严格串行；收到 `audio` 立即入队，收到 `interrupt` 立即清空并停播。
2. **打断阈值**：本地 RMS 检测（Android 现为 >3200）触发 `interrupt`；播报开始后设 1.2s 免疫窗，避免把自己第一句的尾音当插话。
3. **回声消除**：外放设备**必须**有 AEC 参考信号（硬件或系统 `VOICE_COMMUNICATION` 源），否则自己声音会被识别成用户输入（服务端另有"极短残句 12 字内"兜底过滤，但不能依赖）。
4. **唤醒**：唤醒词与实时对话分离。Android 现在用"2 秒切片上传识别"做唤醒（隐私差、耗流量），正式产品要换**本地 KWS**；iOS 不允许后台常驻麦克风，鸿蒙需后台录音权限说明。

## 6. 三端实现对照

| 端 | 采集 | 播放 | WS | 现状 | 待做 |
|---|---|---|---|---|---|
| Android | `AudioRecord` 16k mono（`VOICE_COMMUNICATION`←→`MIC` 回退） | `MediaPlayer` 队列 + `AudioTrack`（离线 VITS） | `OkHttp`/原生 WS | **已实现** `RealtimeVoiceActivity` | kiosk 化、本地 KWS、设备 token |
| HarmonyOS | `AudioCapturer` 16k/16bit/mono | `AVPlayer`（mp3 临时文件）或 `AudioRenderer` | `@ohos.net.webSocket` | **未实现**：只有 `Speech.ets`（系统 ASR）+ `/voice/turn`、`/voice/turn/text-stream` | 新增实时页：WS + 采集 + 播放队列 + RMS 打断 |
| iOS | `AVAudioEngine` 采集 16k PCM（`installTap` 重采样） | `AVAudioPlayer`/`AVAudioEngine` 播 mp3 | `URLSessionWebSocketTask` | **无工程** | 新建 SwiftUI 工程（按 `docs/ios-full-page-spec.md`） |
| 机器人设备 | 4 麦阵列 AEC 输出 16k PCM | 喇叭 3W+ | 同一 WS | 视主板方案 | 协议同 §2–§4，无需额外后端 |

平台差异（写进实现，不要踩）：

- **iOS**：`AVAudioSession` 用 `.playAndRecord` + `.voiceChat`；锁屏/后台会被挂起，只有前台能对话；麦克风、后台音频需在 Info.plist 写用途说明，App Store 审核会查。
- **HarmonyOS**：后台长时任务需声明 `backgroundTask` 与麦克风权限；Next 不支持 Android APK，不能拿 Android 包直接装。
- **Android**：前台服务 + 麦克风常驻需通知与权限；各家 ROM 会杀后台。

## 7. 工期与验收（按当前代码基线）

| 项 | 工期 | 依赖 | 验收 |
|---|---|---|---|
| HarmonyOS 实时语音页 | 1–2 周 | 鸿蒙真机（当前只有 HarmonyOS 4 的 CET-AL00，Next 镜像不可下载） | 连续 5 轮对话、2 次插话、断网提示、返回键可退出 |
| iOS 实时语音 MVP | 2–3 周 | Apple 开发者账号 + Mac | 同上；另测锁屏恢复、来电打断 |
| iOS 全量对齐（按规范） | 6–8 周 | 同上 | `docs/android-full-page-inventory.md` 矩阵清零 |
| 三端自动化回归 | 2 周 | 设备/模拟器 | 同一脚本对三端跑同一话术集 |

**风险**：鸿蒙端目前"编译过、运行时未验证"，且纯血鸿蒙不支持 Veepoo BLE SDK（见 `docs/ring-iz18-integration.md`）；iOS 只能前台对话，不能承诺"像音箱一样随时叫得应"。

## 8. 与设备端的对接

机器人设备不区分客户端平台，它对后端只说同一套协议：

- 唤醒：本地 KWS → 建立 WS → 直接进聆听；
- 对话：§3/§4 同客户端；
- 家属绑定：设备码 + 成员绑定（需要新增服务端"家庭设备"类型，现有 `/api/v1/devices` 是穿戴设备）；
- 断网：`GET /voice/offline-pack` 缓存每日问候/待办/提醒（Android 已实测飞行模式可播）。

# 三端语音能力补齐（2026-12-05）

## 1. 云端音色预设

后端已有接口：

- `GET /api/v1/voice/robot`：账号当前音色 + 8 个腾讯云预设
- `PATCH /api/v1/voice/robot`：保存账号音色（全账号唯一）
- `POST /api/v1/voice/robot/preview`：按音色合成试听 mp3
- `POST /api/v1/voice/tts`：按账号音色合成语音

### 鸿蒙（真机已验证）

- 新增 `services/CloudVoice.ets`：
  - 账号音色读取/切换
  - 云端 mp3 播放（AVPlayer）
  - `/voice/tts` 统一接管 `Tts.speak`（中文优先云端，失败回退系统 TTS）
  - `Tts.stop()` 同步停止云端播放
- 新增「我的 → 语音机器人」页面：
  - 8 个预设、当前音色、性别/年龄/音色描述
  - 点击切换立即 PATCH 账号
  - 试听当前音色 / 停止
  - 离线常用语包下载、离线优先开关、试听离线常用语
- 真机证据：
  - 页面加载 8 个预设
  - 切换「亲切女声」后当前音色立即更新
  - 离线包下载完成 `8/8`
  - 重装后包仍 `8/8`，可点「试听离线常用语」
  - 测试账号音色已恢复原「温柔女声」

### iOS（代码完成，未编译）

- 新增 `Core/CloudVoice.swift`：账号音色、云端 mp3 缓存/播放、离线包
- 新增 `Features/Voice/VoiceRobotView.swift`：
  - 预设列表、切换、试听
  - 离线包下载/进度/离线优先/试听
  - 后台唤醒词设置（见下）
- 「我的」增加「语音机器人」入口。

## 2. iOS 后台唤醒词

- 新增 `Core/WakeWordService.swift`：
  - `AVAudioEngine` 持续拾音 + `SFSpeechRecognizer`（优先本地识别）
  - 后台音频模式 `UIBackgroundModes=audio`
  - 命中“小安/自定义唤醒词”后通知 App
  - 前台直接弹实时语音；后台发本地通知，回前台自动拉起
  - 实时语音/弹层期间暂停麦克风，关闭后恢复
  - 自动重启/冷却，权限申请
- `project.yml` 增加 `NSSpeechRecognitionUsageDescription`，更新麦克风用途说明。
- `RootView` 登录后启动；`MainTabView` 收到通知打开 `VoiceSheet`。
- **Windows 无 Xcode，未编译、未真机**。

## 3. 离线语音包边界

- 当前实现是**常用语离线包**：问候、测压/测血氧、久坐、急症提示等 8 条，按账号音色合成后缓存为 mp3。
- 断网/离线优先时优先播放缓存；未命中回退系统离线 TTS。
- 不是 Android 的 121MB 离线神经 TTS 模型，不能对任意文本离线合成；如需任意文本离线，需要另接可商用离线 TTS 模型（鸿蒙/iOS 各一套），本轮未做。

## 4. 验证状态

- 鸿蒙：构建成功、真机页面/切换/离线包/缓存试听已验证。
- iOS：tree-sitter 语法解析 67/67 PASS，**不是编译**；无 Xcode/macOS，无法给出编译或真机证据。
- Android：本轮未改动。

## 5. 仍需

- iOS 在 Mac + Xcode 编译，真机验证后台唤醒、权限、本地通知、云端音色试听/离线包。
- iOS 的 App Store 审核对常驻后台监听有额外要求，需要真机/审核阶段确认。
- 若要求“任意文本离线合成”，需选型并集成可商用离线 TTS 模型。


## 6. 构建与解析（2026-12-05）

- 鸿蒙 HAP 构建 BUILD SUCCESSFUL（58s，最终包）：
  - size 12,865,643 bytes
  - SHA256 `DE23F78EB6CEDC12D8562253B95E44608A7D977D2C0CC3DD04B83CB5546CF0B2`
- iOS Swift tree-sitter 全量解析：67/67 PASS（非编译）。
- 鸿蒙真机：`/voice/robot` 8 个预设、切换账号音色、离线包 8/8、缓存试听均验证。
- iOS 仍未编译/未真机。


## 7. iOS 播报链路

- 新增 Core/SpeechPlayback.swift：系统 TTS 回退。
- 每日问候「试听今日问候」：
  - 优先 CloudVoice.speak（账号云端音色）
  - 失败/离线缓存未命中 → SpeechPlayback 系统语音
- iOS 仍未编译，语法解析 67/67。


## 8. 声音样本与持久化补充（2026-12-05）

- 鸿蒙语音机器人新增「上传声音样本（≥5 秒）」：
  - 文件选择、大小校验、base64 上传 `/voice/robot/sample`
  - 显示后端 clone_status/note；后端明确“不复刻、不伪造他人声音”
- iOS 同步增加文件选择、base64 上传和状态提示（未编译）。
- 离线包目录从 cacheDir 改为 filesDir（iOS 改 Application Support）：
  - 鸿蒙真机下载 8/8 后重装，仍显示 8/8，可缓存播放。
- 最终 HAP：
  - size 12,865,643
  - SHA256 `DE23F78EB6CEDC12D8562253B95E44608A7D977D2C0CC3DD04B83CB5546CF0B2`

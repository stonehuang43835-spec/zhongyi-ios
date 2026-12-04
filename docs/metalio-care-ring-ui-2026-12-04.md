# Metalio Claw4「康」主界面与 A/B/C 模式（2026-12-04）

## 目标

把原厂桌面/聊天 UI 换成灵动康养自己的语音优先界面：

- 开机显示灵动 Logo（不再是原厂 EAF 动画）；
- 主界面只有一个圆形「康」+ 聆听状态 + 设置入口；
- 保留原厂设置页，新增 A 主动搭话 / B 关键参与 / C 问答三模式；
- 支持语音切换模式，模式通过 `care_mode` 消息同步给后端；
- 未绑定仍弹设备绑定页；已绑定直接进「康」。

## 实现

| 文件 | 内容 |
|---|---|
| `main/display/screen/care_ring_screen/care_ring_screen.{h,cc}`（新） | 圆形「康」、状态/模式、A/B/C 按钮、设置入口；LOAD/UNLOAD 控制语音 UI |
| `main/care_mode.{h,cc}`（新） | A/B/C 枚举、NVS `care/mode`、语音指令解析（“切换到主动/关键/问答模式”等） |
| `main/display/screen/boot_screen/boot_screen.cc` | 灵动 Logo（`ic_boot_logo_320.spng`）+「灵动康养云 / AI 康养助手」 |
| `main/application.cc` | 开机进入 CareRingScreen；STT 文本转给界面做模式切换；`care mode sent`；VAD 收尾（静音 1s/最长 15s 发 `listen stop`）；答完继续同一 WS 聆听 |
| `main/protocols/websocket_protocol.cc` | 新增 `{"type":"care_mode","mode":"A/B/C"}` 上行 |
| `main/display/screen/settings_screen/settings_screen.cc`、`device_binding_screen.cc` | 返回键/开始使用都回「康」 |
| `main/xingzhi-assets/ic_boot_logo*.png、ic_kang*.png、ic_logo_56.png` | 品牌素材（由品牌 favicon 生成，预缩放避免运行时缩放吃 CPU） |
| `partitions/v1/32m_dual.csv` | **resources 移到 0xB00000**（见下方烧录规则） |

语音优先时序：聆听 → 静音 1s/最长 15s → `listen stop` → 后端回答 → `tts start/stop` → 继续聆听（复用同一 WebSocket，避免反复重连）。

## 烧录（重要）

设备 flash 32MB，但当前 esptool（4.8.1）走 **24 位地址**，写 `0xf00000` 之后的 4MB resources 会回卷到 `0x0`，覆盖 bootloader/分区表 → 无限 WDT 复位。已把 resources 分区改到 **0xB00000**（4MB，结束 0xF00000 < 16MB）。

```powershell
# 首次/换布局时（全部地址 < 0x1000000）
python -m esptool --chip esp32p4 -p COM4 -b 921600 --before default_reset --after hard_reset `
  write_flash --flash_size 32MB --flash_mode dio --flash_freq 40m `
  0x2000  build/bootloader/bootloader.bin `
  0x9000  build/partition_table/partition-table.bin `
  0x10E000 build/ota_data_initial.bin `
  0x111000 build/srmodels/srmodels.bin `
  0x200000 build/xiaozhi.bin `
  0xB00000 build/mmap_build/xingzhi-assets/resources/resources.bin
```

- **不要**再往 `0xf00000` 写 resources（旧布局），否则设备会循环复位。
- 日常改代码只写 app：`... write_flash --flash_size 32MB 0x200000 build/xiaozhi.bin`。
- 改资源后再写 `0xB00000`；地址 + 文件长度必须 < 0x1000000。

## 真机证据（2026-12-04）

- 串口：`CareRing: screen created mode=C`、`CareRing: load`、`care mode sent: C`；
- 模式键/语音切换代码就位（STT 文本 → `CareModeParseText` → NVS + `care_mode` 上行）；
- 语音链路：`STATE: listening` → 15s 收尾 → `STATE: idle` → `STATE: speaking` → `回复`；已不再反复重连；
- 开机 CPU1 由 96% 降到约 22%（预缩放图片），无 WDT/复位。

## 未完成

1. **「小安」唤醒**：当前固件唤醒模型仍是原厂「Hi 钛灵」；「小安」需在后端 ASR 文本层做唤醒语义（或换唤醒模型）。
2. **A/B/C 服务端行为**：`care_mode` 已上行，后端尚未消费；A 主动搭话、B 关键参与/纠错、C 问答要后端实现。
3. **Qwen 优先**：按用户 2026-12-04 优先级（1 小智 token+人声 → 2 Qwen → 3 腾讯 TTS）接后端问答；当前 Metalio 会话仍走通用 LLM，TTS 为腾讯。
4. 模式语音切换的真机一次性验收（播放“切换到主动模式/问答模式”看 `CareRing: voice switch`）。
5. 后台静音/空转保护与流量观察（设备会持续聆听，需服务端唤醒门控避免把环境对话都回答）。

## 状态

仅本地烧录验证，未发布 APK/HAP；后端只新增 `care_mode` 上行协议（后端未消费，未部署）。

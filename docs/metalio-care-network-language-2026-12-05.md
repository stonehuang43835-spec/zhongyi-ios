# Metalio「康」页网络标识与语言设置（2026-12-05）

## 问题

1. 「康」页右上角网络图标其实已创建，但坐标 `x=658`，被从 `x=604` 起、宽 92px 的「设置」按钮完全盖住；用户看到的是没有 WiFi/4G 标识。
2. 设置页已有语言 Tab，但排在「亮度/待机/音量」之后；720 屏左侧栏空间有限，容易被认为没有语言设置。切换语言后原逻辑固定回「首页」，不是回到「康」。

## 修改

### 网络标识

- 网络图标移到「设置」按钮左侧：`x=504, y=32`；
- 新增文字标识：WiFi 板显示 `WiFi`，ML307/NT26 4G 板显示 `4G`；
- 图标仍使用 `Board::GetInstance().GetNetworkStateIcon()`，保留信号强弱/断线斜杠；
- 状态定时器同时刷新图标和文字。

### 语言设置

- 设置页第一个 Tab 改为「语言」，避免被左侧栏截断；
- 从「康」页进入设置时标记来源；切换语言后重建并回到「康」页（不再跳首页）；
- 从「康」页设置返回时也回「康」页；
- 语言 Tab 仍使用 `I18n::SetLocale`，立即生效；
- 英文下中间「康」字改为文字 **Health**（中文仍保留康字图）；
- 已补英文词条：Lingdong Wellness / AI Wellness Assistant / Tap the ring or say “Hello Xiao An” / Listening / Answering / Connecting / Standby / Ready / A Proactive / B Key moments / C Q&A / Settings / Brightness / Standby / Volume / Bind / Charging / Upgrade / Bluetooth。

## 构建与烧录

```text
idf.py build 通过（仅 ota_1 分区容量警告，app 分区足够）
esptool --chip esp32p4 -p COM4 write-flash --flash-size 32MB 0x200000 build/xiaozhi.bin
Hash of data verified.
```

启动日志确认：

```text
MQTT: Connected to endpoint
Application: STATE: idle
AudioService: Enabling wake word detection (initialized=0)
AfeWakeWord: Model 0: wn9_nihaoxiaoan_tts2
AudioService: Enabling wake word detection (initialized=1)
wake word already running, skip Start
```

唤醒保持开启，无重启。

## 验证边界

- 已编译、已烧录 app 分区；网络文字/图标和语言 Tab 的**视觉验收**尚未截图，需现场点亮屏幕确认。
- 设备当前是 WiFi 板，应显示 `WiFi`；4G 板才显示 `4G`。
- 语言切换后回「康」页的逻辑通过代码路径检查，尚未逐语言点击验收。

# Metalio ESP32-P4 唤醒修复（2026-12-05）

## 结论

官方「康」固件在启动完成、进入 idle 后**主动关闭了 WakeNet**，导致开机后“你好小安”完全唤不醒；已修复并烧录 app 分区。

根因在 `main/application.cc` 启动流程：

```cpp
boot_ready_ = true;
SetDeviceState(kDeviceStateIdle);
audio_service_.EnableWakeWordDetection(false);   // ← 错误：刚启动就关闭唤醒
```

修复为：进入 idle 后，对 AFE WakeNet 重新保持开启：

```cpp
boot_ready_ = true;
SetDeviceState(kDeviceStateIdle);
if (audio_service_.IsAfeWakeWord()) {
    audio_service_.EnableWakeWordDetection(true);
}
```

## 烧录与启动证据

- 仅写 app：`esptool --chip esp32p4 -p COM4 write-flash --flash-size 32MB 0x200000 build/xiaozhi.bin`
- Hash verified；NVS/资源分区未动。
- 启动日志：

```text
I (26340) MQTT: Connected to endpoint
I (26340) Application: STATE: idle
I (26341) AudioService: Enabling wake word detection (initialized=0)
I (26341) AfeWakeWord: Model 0: wn9_nihaoxiaoan_tts2
I (26417) AfeWakeWord: Audio detection task started
I (26428) AudioService: Enabling wake word detection (initialized=1)
I (26428) AudioService: wake word already running, skip Start
```

修复前同一位置是：

```text
I (30717) AudioService: Enabling wake word detection (initialized=0)
I (30802) AudioService: Disabling wake word detection (initialized=1)
```

## 资源

- 唤醒开启后内存约 **104 KB 剩余，历史最小 85 KB**，已稳定运行 >85 秒，无重启。
- MQTT 已连接 `api.tenclass.net`，设备处于 idle。
- 曾出现 `i2c.master: I2C transaction timeout`（触摸/电量计共享总线），不影响本次唤醒修复；触屏异常时需冷启动/断电重启。

## 未完成

- 未用真人对着设备说“你好小安”完成声学验收；PC 扬声器播放未能可靠触发，不能写成“唤醒已真机验证”。
- ESP32 记录类 1.2 秒本地垫句仍未接。
- 下一步：冷启动设备后，真人说“你好小安”，看串口是否出现 `Wake word detected`，再验证 MCP 查询/记录。

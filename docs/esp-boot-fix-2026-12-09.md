# ESP 重启联网 / 唤醒出厂页修复（2026-12-09）

## 修复内容

1. **重启不自动联网**
   - `main/boards/metalio-claw-4/metalio-claw-4.cc`：`DualNetworkBoard(..., 1)` → `0`，默认走 WiFi；
   - 4G 仍可在设置-网络页切换，切换逻辑未改。

2. **重启后唤醒进出厂聊天页**
   - `main/display/lv_adapter_display.cc`：删除 `SetupUI()` 里 2 秒后加载出厂 `HomeScreen` 的定时器；
   - 开机只保留 `BootScreen`，随后由 `Application` 加载 `CareRingScreen`，避免和出厂首页竞态。

## 构建与烧录

- 构建：`idf.py -DCMAKE_NINJA_FORCE_RESPONSE_FILE=1 build`，`build/xiaozhi.bin` 大小 **8,346,624 bytes**；
- 只写 app 分区，遵守硬规则：
  ```powershell
  python -m esptool --chip esp32p4 -p COM4 -b 921600 write_flash --flash_size 32MB 0x200000 build\xiaozhi.bin
  ```
- 结果：`Wrote 8346624 bytes ... Hash of data verified.`，硬复位。
- 未改 bootloader/分区/resources；如需回滚，用改动前固件或重新构建原始源码后同命令写 0x200000。

## 冷启动验证（`_scratch/care_segments/esp_boot_fix.log`）

```text
WifiStation: Found AP: MGI-IT, RSSI: -29 ...
WifiStation: Got IP: 192.168.137.132
Application: STATE: activating
Ota: Current version: 2.0.51
WS: Connecting to websocket server: wss://tend.ldityun.com/api/v1/xiaozhi/v1/
CareRing: screen created mode=C
CareRing: load
DeviceBinding: boot binding check attempt=0 ok=1 bound=1
```

结论：
- 未触屏即自动连上 WiFi 并拿到 IP，ESP-004 冷启动修复成立；
- 启动加载的是 CareRing，没有出厂 HomeScreen 建屏日志，ESP-005 启动阶段修复成立；
- 串口仍有 `esp-tls-mbedtls: read error :-0x004C`（OTA HTTP 连接关闭时），需后续单独观察，不能据此说网络失败。

## 回归修复：主页状态图标 / 网络入口（ESP-006）

删除出厂 HomeScreen 后发现：WiFi/电量图标和“网络配置”入口原本只在 HomeScreen，CareRing 主页没有，导致用户看不到状态、也进不了网络。

已补：
- CareRing 头部右侧增加 Font Awesome WiFi/电量图标；
- WiFi 图标可点击，直接进入 `NetworkScreen`；
- SettingsScreen 增加“网络配置”Tab，点击打开 `NetworkScreen`；
- `NetworkScreen` 返回改为 CareRing，不再回出厂 HomeScreen。

烧录后 `_scratch/care_segments/esp_ui_restore.log` 显示 WiFi 自动连接、CareRing 加载；图标与入口需用户目视确认。

## 仍需人工确认

- 重启后对设备说“你好小安”，确认停留在康主界面、不再进出厂聊天页；
- 确认语音有声音且能正常问答（这是 ESP-003 的完整链路验收，未完成）。

## 注意

- 本次只改了 app 分区；固件版本号仍显示 2.0.51。
- 若用户实际想默认 4G，需在设置-网络切换一次并保存；本次默认改为 WiFi 是为了不再“重启必点网络”。

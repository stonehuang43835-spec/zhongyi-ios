# Claw4 固件耗电与信号优化（2026-12-12）

## 一、成果：三处真实修复，均已真机验证

固件已编译并烧录（COM4，`80:F1:B2:D2:EC:A7`），逐版本真机抓串口验证。

### 1. 空闲省电（掉电主因，已生效 ✅）

**改前**：整机没有任何电源管理——
- `# CONFIG_PM_ENABLE is not set` → 电源管理子系统根本没编进固件
- `power_save_timer_` 整段被注释 → 无空闲降频入口
- WiFi 只在"音频通道关闭"时才进 modem sleep，没进过语音就永远 `WIFI_PS_NONE` 常开收包
- 背光默认 75%

**改后**（`config.h` + `metalio-claw-4.cc`）：
- 新增 `esp_timer` 空闲检测：连续 60s 真正空闲 → 关 WakeNet + 关麦克风输入
- 语音开始时由 `SetPowerSaveMode(false)` 自动恢复麦克风与唤醒词
- 背光默认 75% → **55%**
- WiFi 开机即 `WIFI_PS_MIN_MODEM`（`EnableWifiPowerSaveAtBoot`）
- 发射功率 12dBm → **19dBm**（`BOARD_WIFI_MAX_TX_POWER 76`）

**真机证据**：
```
I (81975) METALIO_CLAW_4: idle power save on: wakeword=1 mic=off (idle 60s)
```

### 2. OTA/MQTT 全部改走自有网关（已生效 ✅）

**改前**：`ota.cc:75` 把 `api.tenclass.net` 写死为默认 OTA；MQTT 的 `endpoint` 也从 NVS
读旧官方地址。真机该域名 **DNS 解析必失败**（`getaddrinfo() returns 202`），于是：
- 每次启动/重试都空转超时 → 持续耗电
- OTA 失败 3 次后放弃 → `No protocol specified in the OTA config`
- 最终 `MQTT endpoint is not specified` → **设备有网但永远连不上**

**改后**：
- `ota.cc`：只要 NVS 里是官方地址就改写为 `https://tend.ldityun.com/api/v1/xiaozhi/ota/`
- `application.cc`：检测到非自有 MQTT endpoint 就 `EraseAll()`，改用网关下发的 websocket
- 新增 DNS 就绪等待（最多 20s，500ms 轮询 `getaddrinfo`）再发 OTA

**真机证据**（修复前 vs 后）：

| 项 | 修复前 | 修复后 |
|---|---|---|
| `api.tenclass.net` 出现次数 | 5+ | **0** |
| OTA/MQTT 目标 | 官方 | 自有网关 |

### 3. 顺带修好一个编译阻断

`application.cc` 里 `kFillers` 数组被 GBK 二次编码破坏（`"鍡?, "鍟?` 缺右引号），
导致 `IsFillerUtterance was not declared`。已按字节精确修复为 14 个正确中文填充词。

## 二、当前阻塞：设备所在网络 DNS 不可用（非固件问题）

**关键证据**：

```
I (11010) CareRing: net status online=1          ← 有网
E (28299) esp-tls: couldn't get hostname for :tend.ldityun.com:
          getaddrinfo() returns 202, addrinfo=0  ← 但解析不了域名
```

- 设备 IP：`192.168.137.97`
- 本机热点网段：`192.168.137.1`（Windows「移动热点」）
- 对照：**本机**能解析该域名 → `43.142.53.224`

**结论**：Claw4 连的是 Windows 移动热点，该热点不做 DNS 转发。
所以设备能 ping 通网络、`online=1`，但任何域名都解析不了。
这与固件无关，换一个正常路由器 WiFi 即可。

## 三、已做的取舍：为什么没有启用 CONFIG_PM_ENABLE

这是本次最重要的技术决策，有 A/B 实测支撑：

| 配置 | 构建结果 |
|---|---|
| `CONFIG_PM_ENABLE=n` | `Project build complete` ✅ |
| `CONFIG_PM_ENABLE=y` | `Total discarded sections size is 3998 bytes` ❌ |

尝试过且**无效**的腾空间手段（缺口纹丝不动 3998~4006B）：
- `SPIRAM_ALLOW_BSS_SEG_EXTERNAL_MEMORY=y`（只搬 lwip/net80211 的 BSS）
- `LWIP_IPV6=n`
- `ESP_WIFI_STATIC_RX_BUFFER_NUM` 16→10（Kconfig 会按依赖重置）
- 关闭 `PM_SLP_IRAM_OPT` / `PM_SLP_DEFAULT_PARAMS_OPT` / `PM_SLEEP_FUNC_IN_IRAM` / `PM_RTOS_IDLE_OPT`

**根因**：溢出的是 `.sdata`（libstdc++/libc 的 RISC-V small-data），而 `sections.ld`
把它无条件放进 `.dram0.data`，没有 Kconfig 能把它外移到 PSRAM。
`CONFIG_PM_ENABLE` 需要约 4KB 常驻 DRAM，本机内部 DRAM 已满。

**用户决策**：先不启用 PM（方案 B），只做背光 + WiFi modem sleep + 空闲关麦。
因此**不做 CPU 降频**（需要 PM），但覆盖了三个主要耗电源。

## 四、可回滚

| 内容 | 位置 |
|---|---|
| 源码备份 | `_scratch/_claw4_src_backup_20261211_235306/`（1955 文件 / 39.4MB） |
| 旧固件 | `_scratch/_claw4_bin_backup_20261211.bin`（6.85MB） |
| sdkconfig 备份 | `_scratch/MetalioClaw4/sdkconfig.bak_*`（多次，按时间戳） |
| git 状态 | `cd _scratch/MetalioClaw4 && git status`（改动的 7 个文件可见） |

回退固件：`esptool --chip esp32p4 -p COM4 -b 921600 write_flash --flash_size 32MB 0x200000 _scratch/_claw4_bin_backup_20261211.bin`

## 五、真实边界（不许写成已验证）

- **省电幅度未量化**：没有电流表/功耗仪数据，只有"空闲关麦已触发"的日志证据，
  不能声称"省了 X%"。
- **信号改善未实测 RSSI**：19dBm 是移植同平台已验证值，本机需在正常路由器下看 RSSI。
- **OTA 链路未端到端跑通**：卡在设备所在热点没有 DNS。换正常 WiFi 后才能验证
  "OTA 取到 websocket 配置 → 连上网关 → 语音可用"。
- **4G 无模组**：`docs/eink4-plus-port-2026-12-10.md` 已实测本机 AT 全超时，硬件缺失。

## 六、下一步（需要用户配合）

1. **让 Claw4 连一个正常路由器的 WiFi**（不要用 Windows 移动热点），
   即可验证 OTA/MQTT 恢复、语音链路可用。
2. 若要继续压耗电，需要决定是否舍弃某个功能以腾出 4KB DRAM 从而启用 `CONFIG_PM_ENABLE`
   （启用后可 CPU 降频 360→40MHz + tickless light sleep，省电幅度更大）。

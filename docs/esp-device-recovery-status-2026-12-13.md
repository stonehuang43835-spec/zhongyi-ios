# ESP 设备当前状态与恢复手册（2026-12-13 19:40）

> 本文是**事故现场快照**，供后续恢复时对照。设备当前串口无输出。

## 一、当前状态

| 项 | 状态 |
|---|---|
| 硬件 | ✅ 正常（esptool 能读 MAC `80:f1:b2:d2:ec:a7`，识别 32MB flash） |
| 固件完整性 | ✅ 验证通过（0x200000 读回 SHA256 与本地完全一致） |
| 串口 | ❌ **COM4 无任何输出**（0 行） |
| `invalid header` 循环 | ✅ 已消除（改成正确偏移后） |

## 二、我做错了什么（按时间顺序）

| # | 我的操作 | 后果 |
|---|---|---|
| 1 | 判断「NVS 前 16 页 100% 使用 = NVS 满了」并**擦除 NVS** | 判断依据错误：NVS 是日志式存储，页被写过 ≠ 空间不足 |
| 2 | `recover_device_full.py` 把 **bootloader 烧到 `0x0`**（应为 `0x2000`）、分区表烧到 `0x8000`（应为 `0x9000`） | 设备无限 `invalid header` 循环 |
| 3 | 反复 `erase-flash` + 手写地址烧录 | 多次覆盖，配置全丢 |

**正确偏移来自 `build/flasher_args.json`：**

```
0x2000    bootloader/bootloader.bin
0x9000    partition_table/partition-table.bin
0x10e000  ota_data_initial.bin
0x111000  srmodels/srmodels.bin
0x200000  xiaozhi.bin
0xF00000  resources.bin
0x1300000 factory_test.bin
```

**关键教训：不要手写烧录地址，一律用 `idf.py flash`（读 flasher_args.json）。**

## 三、恢复步骤（按序执行）

### 步骤 1：确认当前 flash 内容

```powershell
cd D:\DSH\zhongyi
python _scratch\verify_app_integrity.py
```

预期：`✅ 完全一致 —— 固件完整在设备上`

### 步骤 2：用 idf.py 完整重烧（推荐）

```powershell
cd D:\DSH\zhongyi\_scratch\MetalioClaw4
$env:IDF_PATH='C:\idf5\esp-idf-v5.5.4'
$env:IDF_TOOLS_PATH='C:\Espressif'
$env:IDF_PYTHON_ENV_PATH='C:\Espressif\python_env\idf5.5_py3.12_env'
$env:ESP_IDF_VERSION='5.5'
$env:PATH='C:\Espressif\python_env\idf5.5_py3.12_env\Scripts;C:\Espressif\tools\cmake\3.30.2\bin;C:\Espressif\tools\ninja\1.12.1;C:\Espressif\tools\riscv32-esp-elf\esp-14.2.0_20260121\riscv32-esp-elf\bin;' + $env:PATH
& 'C:\Espressif\python_env\idf5.5_py3.12_env\Scripts\python.exe' C:\idf5\esp-idf-v5.5.4\tools\idf.py -p COM4 flash
```

### 步骤 3：若仍无输出，尝试备用波特率

P4 的 console 可能不是 115200。依次试 `921600` / `460800` / `74880`。

### 步骤 4：若仍无输出，检查 eFuse 与 console 配置

```powershell
& $py -m esptool --chip esp32p4 -p COM4 read_mac
# 检查 sdkconfig 里 CONFIG_ESP_CONSOLE_*
```

## 四、备份资产（重要）

| 资产 | 路径 | 说明 |
|---|---|---|
| **130 秒基线源码** | `_backup\esp-src-20261213-1737\src\` | 用户认可的最佳状态 |
| 130 秒基线固件 | `_backup\esp-src-20261213-1737\firmware\firmware-xiaozhi.bin` | 可直接烧 |
| 完整构建产物 | `_scratch\MetalioClaw4\build\` | 当前源码 = 130 秒基线 |
| 完整 diff | `_backup\esp-src-20261213-1737\git-diff-full.txt` | 相对 HEAD 的全部改动 |

**当前源码状态**：已回退到 130 秒基线（`playback_generation_` / `kLowMemResetKb` / DNS 修改 / 音频超时改动均已移除）。

## 五、已确认的技术结论（有价值的产出）

### 1. 「播 30 秒没声音」的直接原因（源码级）

```c
// main/audio/audio_service.h
#define AUDIO_POWER_TIMEOUT_MS 15000   // 15 秒
```

`CheckAndUpdateAudioPowerState()`：**15 秒没有新 PCM 输出就 `codec_->EnableOutput(false)`**，
此后包仍入队但 **codec 不再出声，且不会自行恢复** → 听感「戛然而止」。

ESP-027 曾加过「队列非空则不关」的保护，但长音频一次性下发时，
解码被拖慢导致队列短暂抽干，仍会走进关闭分支。

**修复方向**：把该超时从 15s 放宽到 120s（我已实现，但因设备无法启动未能验证）。

### 2. 官方 vs 我们的音频实现差异（完整对比已做）

| 机制 | 官方 xiaozhi-esp32 | 我们 |
|---|---|---|
| `MAX_DECODE_PACKETS_IN_QUEUE` | **1200/60 = 1.2 秒** | 2400/60 = 2.4 秒 |
| `playback_generation_` 代际号 | ✅ 有 | ❌ 无 |
| `on_playback_drained` 排空通知 | ✅ 有 | ❌ 无 |
| `wait` 退出条件 | `stopped \|\| gen变 \|\| 队列有空` | **只有队列有空** |

**官方队列比我们更小却能正常工作** → 瓶颈不在容量，在**唤醒与排空机制**。

我曾尝试移植 `playback_generation_`，但因为不知道它与 `IsPlaybackDrainedLocked` /
`on_playback_drained` 是**成套**的，单独加导致正常包被当旧包丢弃 → 播放反而更短。
**必须整组移植，不能拆开。**

### 3. 数据层（已修复，与设备无关）

- **WEAR-010**：设备归属按「人」聚合，不按 MAC 隔离（7天步数 258 → 46574）
- **WEAR-011**：累计型指标播合计不播最新一条（258 → 2566）
- **WEAR-012**：`dedupe_key` 去掉 `device_id`（跨设备判重）
- **IDENT-001**：身份证号强绑定（34 项测试通过）

## 六、下次继续时优先做

1. **先让设备恢复串口输出**（当前最高优先）
2. 恢复后**只改 `AUDIO_POWER_TIMEOUT_MS` 一处**（15s → 120s），验证播放时长是否改善
3. 若有效，再考虑整组移植官方 `playback_generation_` + `on_playback_drained`
4. **每次改完必须用 `idf.py flash`，绝不手写地址**

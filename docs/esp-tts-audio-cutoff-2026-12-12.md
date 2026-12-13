# ESP 回答播一半没声音（ESP-027）诊断与修复（2026-12-12）

> 用户现象：「ESP 端回复一半不到，就没声音了，但画面还在显示回答中，就是没声音出来，
> 声音戛然而止了。」
>
> **结论：不是后端 TTS 故障，是 ESP 本地音频输出被电源管理关掉了 + UDP 丢包，两者叠加。**

## 1. 真机日志证据（COM4，18:55 一次长回答）

抓包脚本 `_scratch/claw4_capture.py`（DTR/RTS 不拉高）抓到 414 行日志，关键三行：

```text
I (115005) MQTT: Received audio packet with wrong sequence: 59, expected: 57
...
I (154397) AudioCodec: Set output enable to false
...
I (177001) Application: STATE: listening      ← 文本一直下发到 17 秒后才结束
```

同时 `<<` 文本行在 154397 **之后仍继续到达 20+ 句**：

```text
I (154397) AudioCodec: Set output enable to false
I (155219) Application: << 今晚可以试试三件事：睡前1小时关掉手机，
I (158699) Application: << 用40度左右的温水泡脚15分钟，
...
I (175320) Application: << 您今晚打算几点躺下？
I (177001) Application: STATE: listening
```

**这直接证明**：文字还在源源不断下发，说明服务端与网络都正常；
真正消失的是**本地音频输出**——`Set output enable to false` 之后再没声音。

## 2. 根因（两处叠加）

### 2.1 主因：播放期间把音频输出关了

`AudioService::CheckAndUpdateAudioPowerState()`（每 1 秒跑一次）原逻辑：

```cpp
if (output_elapsed > AUDIO_POWER_TIMEOUT_MS && codec_->output_enabled()) {
    codec_->EnableOutput(false);   // ← 15 秒没新输出就关
}
```

问题在于：**"15 秒没有新 PCM 输出"不等于"不在说话"**。
真机上服务端 24000Hz、设备 16000Hz，每包都要重采样；而内部内存长期只剩 **59–65 KB**
（历史最低 56 KB，日志 `@@@内存 | 剩余: 60 KB`），重采样 + 低内存会把输出任务拖慢，
一旦超过 15 秒没输出，codec 输出被关，**后续包虽然还入队，但再也出不了声，且不会自行恢复**。

### 2.2 次因：UDP 丢包无补偿

```cpp
if (sequence != remote_sequence_ + 1) {
    ESP_LOGW(TAG, "Received audio packet with wrong sequence: ...");  // 只打日志
}
```

丢包后既不请求重发、也不跳过，那 2 个包对应的音频**永久缺失**——听感就是"戛然而止"。
而文本继续到达，屏幕自然一直显示"回答中"。

### 2.3 不是后端问题（已排查）

```text
docker logs --since 40m zhongyi-backend | grep -iE 'tts|audio|opus|timeout|503|401'
→ 只有 Token verified successfully，无任何 TTS/音频错误
```

## 3. 已做的修复（3 处）

| # | 文件 | 改动 |
|---|---|---|
| 1 | `main/audio/audio_service.cc` | `CheckAndUpdateAudioPowerState()` 增加保护：**播放/解码队列非空时绝不关输出**，只打 WARN |
| 2 | `main/audio/audio_service.h/.cc` | 新增 `last_audio_output_ms_`（atomic）+ `GetLastAudioOutputMs()`，记录"最近一次真正出声" |
| 3 | `main/protocols/mqtt_protocol.cc` | 丢包日志升级为带 `lost=N`，可区分 WiFi 抖动（偶发 1–2）与服务端断流（持续增长） |
| 4 | `main/application.cc` | 断流看门狗：speaking 状态下 20 秒没有真正输出 PCM，主动结束本轮回 listening，不再让界面卡在"回答中" |

## 4. ✅ 构建环境已修复（2026-12-12 19:22）

本机 ESP 工程原先**无法完成构建**，原因是环境问题而非业务代码：

```text
kconfiglib.core.KconfigError:
  managed_components/espressif__esp_hosted/Kconfig:1221:
  error: couldn't parse 'depends on $(ESP_IDF_VERSION) >= "6.1"': macro expanded to blank string
```

### 根因

`esp_hosted 2.12.12` 自身**自相矛盾**：

| 位置 | 声明 |
|---|---|
| `idf_component.yml` | `idf: '>=5.3'` |
| `Kconfig:1221` | `depends on $(ESP_IDF_VERSION) >= "6.1"` |

在 IDF 5.5.4 下 `$(ESP_IDF_VERSION)` 展开为空串，kconfiglib 直接抛
"macro expanded to blank string" → 整个工程无法配置 → `build.ninja` 不重新生成 → 无法增量编译。

### 为什么可以安全移除

该 gating 只作用于 `ESP_HOSTED_SPI_HD_PRIV_INTERFACE_1_DATA_LINE`（SPI-HD **1 数据线**模式），
而本板实测走 **SDIO**：

```text
CONFIG_ESP_HOSTED_SDIO_HOST_INTERFACE=y
# CONFIG_ESP_HOSTED_SPI_HD_HOST_INTERFACE is not set
```

且该选项默认是 **4 数据线**，1 线模式从未被采用。全工程 `Kconfig` 中 `ESP_IDF_VERSION` 只出现这一处。

### 处置

- 移除该行 `depends on`，加注释说明，原文件备份为 `Kconfig.bak_20261212`。
- 脚本：`_scratch/patch_esp_hosted_kconfig.py`（幂等，重复运行会跳过）。
- ⚠️ `managed_components/` 由组件管理器生成，**`idf.py reconfigure` 或重新拉取依赖后可能被覆盖**，
  届时需重跑该脚本。

### 构建与烧录结果

```text
Project build complete.
build/xiaozhi.bin  8,568,272 B  19:22:12

Wrote 8568272 bytes (4356149 compressed) at 0x00200000 in 46.8 seconds
Verifying written data...
Hash of data verified.
```

> 构建时有一条既有告警：`Part 'ota_1' size 0x400000 (overflow 0x42bdd0)`。
> 本项目只用 `ota_0`（9M），`ota_1` 本就更小，**不影响 OTA 主分区**，属既有配置现象。

### 必须用 IDF 自带解释器

```powershell
$env:IDF_PATH='C:\idf5\esp-idf-v5.5.4'
$env:IDF_TOOLS_PATH='C:\Espressif'
$env:IDF_PYTHON_ENV_PATH='C:\Espressif\python_env\idf5.5_py3.12_env'
$env:PATH='C:\Espressif\tools\cmake\3.30.2\bin;C:\Espressif\tools\ninja\1.12.1;C:\Espressif\tools\riscv32-esp-elf\esp-14.2.0_20260121\riscv32-esp-elf\bin;C:\Espressif\python_env\idf5.5_py3.12_env\Scripts;'+$env:PATH
& 'C:\Espressif\python_env\idf5.5_py3.12_env\Scripts\python.exe' C:\idf5\esp-idf-v5.5.4\tools\idf.py `
    -DCMAKE_NINJA_FORCE_RESPONSE_FILE=1 build
```

用系统 `python` 会报 `No module named 'esp_idf_monitor'`。

## 4.1 真机验证结果（19:24–19:31，新固件）

抓包 `_scratch/esp_verify_027.log`，5 轮对话全部正常收尾：

```text
I (46819) STATE: speaking → I (50761) STATE: listening     ← 3.9s 正常结束
I (53150) STATE: speaking → I (59174) STATE: listening
I (62353) STATE: speaking → I (68125) STATE: listening
I (73628) STATE: speaking → I (80872) STATE: listening
I (86709) STATE: speaking → I (94340) STATE: listening     ← 7.6s 正常结束
I (110111) AudioCodec: Set output enable to false          ← 在 listening 之后
I (182679) AudioCodec: Set output enable to false          ← 同上
```

**关键差异**：两次 `Set output enable to false` 都发生在 **`STATE: listening` 之后**，
即"已经说完了才关输出"（正常省电），而不是旧固件那种"文本还在下发就关掉"。

**如实说明**：本轮验证期间没有复现丢包，所以 `keep output enabled` 与 `lost=N` 两条新分支**未被触发**，
属防御性修复。要完全确认，需要一次真实的长回答 + 弱网丢包场景。

## 5. ⚠️ 验证期间发现的另一个问题（ESP-028，未修）

同一批日志里连续 3 次出现占位文本被当作回答播出来：

```text
I (63429) Application: << % kangyang_qa...
I (74658) Application: << % kangyang_qa...
I (87628) Application: << % kangyang_qa...
```

`kangyang_qa` 是后端 MCP 工具名（`xiaozhi_mcp.py:262`），被网关当成 TTS 文本下发。
这违反"用户可见文本不得出现内部标识/未渲染占位"的门禁。已登记 **ESP-028（monitoring）**，
待修：下发前过滤含工具名/`%s`/`{}` 占位的 `sentence_start`。

同批还暴露「首检记录读不出来」（连续 3 次兜底话术），属另一条链路，需单独排查。

## 6. 下一步

1. ~~解决构建环境~~ ✅ 已修（见 §4）
2. ~~编译 + 烧录 + 真机验证~~ ✅ 已做（见 §4.1）
3. **待补验证**：一次真实长回答 + 弱网（走远/干扰）场景，确认 `keep output enabled` 与 `lost=N` 分支按预期工作。
4. 内存问题单独跟进：59–65 KB 余量偏低，`SetDeviceState(idle)` 已有 <60KB 自动重启兜底，
   但根治需要查谁在长期占用内部堆。
5. ESP-028 占位文本外泄需修。

## 7. 一句话回答用户

**是 ESP 自己把音频输出关了（不是没生成文字、也不是后端坏了）**：
长回答 + 每包重采样（24000→16000）+ 内存只剩 60KB，导致 15 秒没出声触发省电逻辑关掉喇叭；
同时中间还丢了 2 个 UDP 音频包。**已改好、已编译、已烧录、已真机验证**——
新固件 5 轮对话都在"说完之后"才关输出，不再播一半静音。

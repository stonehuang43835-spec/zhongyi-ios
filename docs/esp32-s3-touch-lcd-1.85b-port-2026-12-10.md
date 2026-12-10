# ESP32-S3-Touch-LCD-1.85B 灵动康养移植（2026-12-09 / 12-10）

## 结论

ESP32-S3-Touch-LCD-1.85B（ESP32-S3R8 / 8MB octal PSRAM / 16MB flash / MAC `84:c7:bb:77:9d:e8` / COM9）
已完成灵动康养固件移植，真机通过以下链路：

```
BootScreen
  -> WiFi 自动联网（无需进设置点连接）
  -> OTA 检查（tend.ldityun.com，certificate validated）
  -> CareRingScreen（圆环「康」主界面，mode=C）
  -> AfeWakeWord: wn9_nihaoxiaoan_tts2（你好小安，AEC+VAD+WakeNet 全链路）
  -> DeviceBinding（未绑定时进配对页，HTTP 200 / bound=0）
触摸：CST816S IC id 181，read errors = 0
```

**与 P4 Metalio Claw4 是同一套代码树**，靠 `CONFIG_IDF_TARGET_*` + board 分支共用康养层。

## 一、出厂备份（先于任何改动完成）

路径：`_scratch/s3_factory_backup/`

| 文件 | 大小 | 说明 |
|---|---|---|
| `full_flash_16MB.bin` | 16,777,216 | 全片镜像，回滚首选 |
| `factory_app_0x20000_6728K.bin` | 6,889,472 | 出厂 app（xiaozhi 2.2.4） |
| `bootloader_0x0_0x8000.bin` | 32,768 | |
| `partition_table_0x8000_0x1000.bin` | 4,096 | 出厂布局 |
| `nvs_0x9000_0x4000.bin` | 16,384 | 含 WiFi 凭据 |
| `otadata_0xd000_0x2000.bin` | 8,192 | |
| `phy_init_0xf000_0x1000.bin` | 4,096 | |
| `ota0_app_0x6c0000_4M.bin` | 4,194,304 | |
| `assets_0xac0000_4M.bin` | 4,194,304 | |
| `README.md` | — | 全部 SHA256 + 回滚命令 |

**回滚**：
```powershell
python -m esptool --chip esp32s3 -p COM9 -b 921600 write_flash --flash_size 16MB 0x0 full_flash_16MB.bin
```

## 二、构建环境

本机原先**没有 Xtensa 工具链**（只有 riscv，P4 用）。已安装：

```powershell
# GitHub 直连极慢(60KB/s)，用 Espressif 官方国内镜像(14.7MB/s)
# https://dl.espressif.cn/github_assets/espressif/crosstool-NG/releases/download/esp-14.2.0_20260121/xtensa-esp-elf-14.2.0_20260121-x86_64-w64-mingw32.zip
# 解压到 C:\Espressif\tools\xtensa-esp-elf\esp-14.2.0_20260121\
```

构建命令（**必须设这些环境变量**，本机 IDF python env 与 IDF 5.5.4 的 esptool 版本不匹配，
`export.ps1` 会失败，所以直接调 `idf.py`）：

```powershell
$env:IDF_PATH="C:\idf5\esp-idf-v5.5.4"
$env:IDF_TOOLS_PATH="C:\Espressif"
$env:IDF_PYTHON_ENV_PATH="C:\Espressif\python_env\idf5.5_py3.12_env"
$env:ESP_ROM_ELF_DIR="C:\Espressif\tools\esp-rom-elfs\20241011"
$env:ESP_IDF_VERSION="5.5"
$env:PATH="C:\Espressif\python_env\idf5.5_py3.12_env\Scripts;C:\Espressif\tools\xtensa-esp-elf\esp-14.2.0_20260121\xtensa-esp-elf\bin;C:\Espressif\tools\ninja\1.12.1;C:\Espressif\tools\cmake\3.30.2\bin;" + $env:PATH

python C:\idf5\esp-idf-v5.5.4\tools\idf.py -DCMAKE_NINJA_FORCE_RESPONSE_FILE=1 build
```

## 三、分区表（`partitions/v1/16m_care_s3.csv`）

```
nvs           0x9000    20K
otadata       0xE000    8K
phy_init      0x10000   4K
model         0x11000   316K     <- 唤醒模型，缺失会导致唤醒无限重试
factory       0x60000   8320K    <- app 偏移必须 0x10000 对齐
ota_0         0x880000  1408K
resources     0x9E0000  3M
factory_test  0xCE0000  640K
coredump      0xD80000  64K
storage       0xD90000  2496K
```

约束：
- **app 分区偏移必须是 0x10000 整数倍**（`Partition factory invalid: Offset 0x51000 is not aligned to 0x10000`）
- esptool 4.8.1 只能写 24 位地址，所有分区必须 < 0x1000000（本表末尾正好 0x1000000）
- 16MB 装不下「8MB app + 双 OTA + 4MB 素材 + 1MB 模型」，只能单 OTA 槽

烧录（完整布局）：

```powershell
python -m esptool --chip esp32s3 -p COM9 -b 921600 --before default_reset --after hard_reset `
  write_flash --flash_size 16MB --flash_mode dio --flash_freq 80m `
  0x0      build\bootloader\bootloader.bin `
  0x8000   build\partition_table\partition-table.bin `
  0xe000   build\ota_data_initial.bin `
  0x11000  wakeword\srmodels.bin `
  0x60000  build\xiaozhi.bin `
  0x9e0000 build\mmap_build\xingzhi-assets\resources\resources.bin
```

只改代码时：`write_flash --flash_size 16MB 0x60000 build\xiaozhi.bin`

## 四、S3 与 P4 的六处平台差异（全部已修，勿回退）

| # | 现象 | 根因 | 修法 |
|---|---|---|---|
| 1 | `StoreProhibited` @ `board.cc:111`（`GetSystemInfoJson`） | S3 主任务栈只有 3584B，P4 是 10240B，JSON 的 `std::string` 拼接溢出 | `CONFIG_ESP_MAIN_TASK_STACK_SIZE=10240`（含 `CONFIG_MAIN_TASK_STACK_SIZE` 别名） |
| 2 | `Wake word init failed, will retry` 无限重试 | **缺 `model` 分区**，`esp_srmodel_init("model")` 拿坏句柄 | 分区表加 `model` 分区 + 烧 `srmodels.bin` |
| 3 | 大量 P4 屏幕编译失败 | 摄像头/震动马达/GPS/磁力计/水平仪/引脚测试/副屏/天气依赖 P4 外设 | 非 P4 目标从 `SOURCES` 排除 + `s3_unsupported_stubs.cc` 提供桩 |
| 4 | `'dynamic_cast' not permitted with -fno-rtti` | S3 默认关 RTTI/异常 | `CONFIG_COMPILER_CXX_RTTI=y` + `CONFIG_COMPILER_CXX_EXCEPTIONS=y` |
| 5 | `SDMMC_LDO_CHAN_ID was not declared` | 该宏仅 P4 有 | `SdCardManager.hpp` 用 `#ifdef SDMMC_LDO_CHAN_ID` 分支（S3 无片上 LDO） |
| 6 | `CST816S read_data: I2C read failed` 刷屏 | `touch_feed` 另开任务轮询并覆盖 adapter 的 `read_cb`，两者共用非线程安全的 CST816S 句柄 | S3 上关闭 `touch_feed`，用 adapter 原生触摸（`IRQ mode: enabled`） |

### 其他必要配置（`sdkconfig.defaults.s3`）

- `CONFIG_LV_USE_IMGFONT=y`（`78/xiaozhi-fonts` 依赖）
- `CONFIG_LV_FONT_FMT_TXT_LARGE=y`（中文字库超 64K 字形）
- `CONFIG_LV_USE_FS_POSIX=y` + `CONFIG_LV_FS_POSIX_LETTER=83`（'S'，缺省 0 会 `#error "Invalid drive letter"`）
- `CONFIG_ESP_LVGL_ADAPTER_ENABLE_FS/DECODER=y`（康养素材走 mmap）
- `CONFIG_MBEDTLS_DYNAMIC_BUFFER=y`（TLS 峰值内存）
- WiFi 缓冲降到 S3 能承受的量（`STATIC_RX=6 / RX_BA_WIN=6`，后者必须 ≤ 2×STATIC_RX）

### 显示适配（`lv_adapter_display.cc`）

SPI 面板与 MIPI-DSI 的 adapter 配置完全不同：

```cpp
#if CONFIG_IDF_TARGET_ESP32P4
    .interface = ESP_LV_ADAPTER_PANEL_IF_MIPI_DSI,
    .buffer_height = 200,
    .enable_ppa_accel = true,          // P4 有 PPA
    .tear_avoid_mode = TRIPLE_FULL,
#else
    .interface = ESP_LV_ADAPTER_PANEL_IF_OTHER,   // SPI
    .buffer_height = 30,
    .enable_ppa_accel = false,         // S3 无 PPA
    .tear_avoid_mode = TEAR_AVOID_MODE_NONE,      // SPI 只支持 NONE / TE_SYNC
#endif
```

`PANEL_IF_OTHER` 若声明 TEAR_AVOID_MODE_DOUBLE_*/TRIPLE_* 会报
`tear mode N unsupported on panel interface 2`。

## 五、唤醒词打包（重要）

`wakeword/srmodels.bin` 原本是 P4 用的「Hi 钛灵」模型（`wn9l_hai1tai4ling2`），
S3 必须重打包成「你好小安」：

```powershell
# 只放需要打包的模型目录（脚本会 walk 整个 model 目录，含缺失文件的 multinet 会崩）
mkdir build\_srmodels_src
cp -r managed_components\espressif__esp-sr\model\wakenet_model\wn9_nihaoxiaoan_tts2 build\_srmodels_src\

python managed_components\espressif__esp-sr\model\pack_model.py `
  -m build\_srmodels_src -o wakeword\srmodels.bin
```

产物 291,068 bytes。烧到 `0x11000`。已验证设备日志：

```
MODEL_LOADER: Successfully load srmodels
AfeWakeWord: Model 0: wn9_nihaoxiaoan_tts2
AFE: AFE Pipeline: [input] -> |AEC(SR_HIGH_PERF)| -> |VAD(WebRTC)| -> |WakeNet(wn9_nihaoxiaoan_tts2)| -> [output]
AfeWakeWord: Wake word AFE created / Audio detection task started
```

## 六、内存现实（S3 vs P4）

| | P4 (Metalio Claw4) | S3 (1.85B) |
|---|---|---|
| 内部 RAM 可用 heap | ~287 KB | ~185 KB |
| esp-sr AFE 静态工作区 `work_mem_int` | 同 | **65,536 B（占 51%）** |
| 字体 glyph_bitmap | 在 PSRAM (`0x3c...`) | 同在 PSRAM |

`work_mem_int` 来自 `libesp_audio_front_end.a` 预编译库，**必须在内部 RAM，无法搬 PSRAM**。
因此 S3 上把 `TryEnableWakeWordForVoiceUi()` 的门槛从 48KB 降到 20KB
（`#if defined(CONFIG_IDF_TARGET_ESP32S3)`），实测唤醒可正常创建。

省内部 RAM 的可靠手段（已用）：排除天气三级联动城市表（27KB `.data`）、
关闭 touch_feed 任务、WiFi 缓冲下调、`SPIRAM_MALLOC_ALWAYSINTERNAL=0`。

## 七、待办（未完成）

1. **真人声学验收**：串口已确认 WakeNet 就绪，但**尚未对着设备说「你好小安」**验证唤醒→「我在」→对话。
2. **绑定流程端到端**：设备当前 `bound=0` 停在配对页，需用手机 App 生成 6 位配对码在设备键盘输入。
3. **P4 分支回归**：本次改动动了 `main/CMakeLists.txt`、`board.h`、`SdCardManager.hpp`、
   `bq27220_test.cc`、`sc7a20h_test/qmc6309_test/nu1680_test`，需切回 P4 target 重编确认未破坏。
4. `ic_boot_animation.eaf`（1.25MB）已移出素材（`s3_factory_backup/assets_removed/`），
   若将来要开机动画需换更小素材或放 SD 卡。

## 八、复现路径

```powershell
# 1. 切分支
cd D:\DSH\zhongyi\_scratch\MetalioClaw4
git checkout s3-185b

# 2. 构建（见第二节环境变量）
python C:\idf5\esp-idf-v5.5.4\tools\idf.py -DCMAKE_NINJA_FORCE_RESPONSE_FILE=1 build

# 3. 抓串口（避免 idf.py monitor 在 GBK 控制台 UnicodeEncodeError）
python -c "import serial,time; s=serial.Serial('COM9',115200,timeout=1); s.dtr=False; s.rts=False; time.sleep(0.2); print(s.read(16384).decode('utf-8','replace'))"
```

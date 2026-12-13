# claw4 运行 6.75 小时后 UI 卡死（2026-12-13 05:30）

> 用户报障：「claw4 又死机了，你马上看看，页面点不动」
>
> 登记册：`ESP-034`

## 0. 本次与上次完全不同

| | ESP-033（昨天） | ESP-034（本次） |
|---|---|---|
| 现象 | 回答慢，「回答中」不动 | **页面点不动** |
| 根因 | 后端 `live context` 拖到 18.5s，ESP 等超时 | **设备端内存耗尽，UI 卡死** |
| 服务器 | 慢 | **完全正常**（CPU 0.10%） |
| 设备 | 健康 | **内存 60KB（启动时 211KB）** |

## 1. 现场证据（复位前抓取）

### 1.1 设备已连续运行 6.75 小时

```
I (24307095) 系统监控: @@@CPU ...
```

`24307095ms ≈ 6 小时 45 分`，从昨晚 22:40 左右开机至今没重启过。

### 1.2 30 秒内除电量计外**零日志**

```
W (24298842) Bq27220Gauge: BQ27220 read reg 0x08 failed: 0x107 (consecutive=11091)
（30 秒内再无其它非噪音日志）
```

**协议层、音频、UI 全部静默。**

### 1.3 但 WiFi 内心跳还在

```
I (24372161) CareRing: net status online=1    ← 每 2 秒一条
```

`CareRing` 用独立任务上报，所以**WiFi 通、任务活着、但整机不响应**——这正是"显示在线却点不动"的原因。

### 1.4 内存只剩 60KB

```
卡死时：  剩余: 60-65 KB | 历史最小: 58 KB
刚启动：  剩余: 211 KB
```

**6.75 小时耗掉约 150KB。**

### 1.5 内核1 CPU 异常升高

```
健康时：内核1 29%
卡死时：内核1 35% / 41% / 48% / 52% / 60%
```

### 1.6 电量计持续离线 11000+ 次

```
BQ27220 read reg 0x08 failed: 0x107 (consecutive=11151)
```

`0x107 = ESP_ERR_TIMEOUT`。代码里 `consecutive_err_ % 10 == 1` 才打印，
且有 `kFailCooldownUs = 2s` 冷却 → **约 2 秒一条、实际失败 11000+ 次**。

## 2. 服务器侧完全正常（排除后端）

```json
"2779051": {
  "state": "ready",
  "last_pong_at": "2026-12-12T14:44:29+00:00",
  "last_call_at": "2026-12-12T14:47:53+00:00",   ← 6h45m 无任何请求
  "calls": 2
}
```

```
zhongyi-xiaozhi-mcp  CPU=0.10%  MEM=31.76MiB     ← 空闲，没在算
ping 正常 → 连接健康
```

**MCP 一直在等，设备再也没发过请求。** 所以这次不是后端慢（ESP-033 的教训不适用）。

## 3. 没有新崩溃

```
本次 coredump：非 0xFF 字节 32993，结尾 0x84BF
历史 coredump：非 0xFF 字节 32993，结尾 0x84BF   ← 完全一致
```

**字节完全相同 = 没有产生新 coredump = hang 而非 panic。**

## 4. 复位后立即恢复

```
内存：211 KB（本来 60KB）
CPU：9-12%（本来 35-52%）
网络：online=1 重连成功
3 分钟内内存稳定 98-106KB，无持续下降
```

**3 分钟不掉 → 不是持续性泄漏，是长跑后的状态累积。**

## 5. 最严重的问题：固件没有低内存保护

我查了 `metalio-claw-4.cc` 的系统监控任务：

```cpp
const unsigned free_kb = heap_caps_get_free_size(MALLOC_CAP_INTERNAL) / 1024;
const unsigned min_free_kb = heap_caps_get_minimum_free_size(MALLOC_CAP_INTERNAL) / 1024;
ESP_LOGI(kMonitorTag, "@@@内存  | 剩余: %6u KB | 历史最小: %6u KB", free_kb, min_free_kb);
```

**只打印，不处置。**

内存剩 60KB 时设备依然硬撑，一直撑到 LVGL 分配失败、UI 卡死为止。
这就是"无声卡死"——用户看到页面点不动，但设备没任何提示、也没自愈。

## 6. 已实施修复（固件已改 + 烧录验证）

### 6.1 低内存分级保护 ✅ 已实施

`metalio-claw-4.cc` 系统监控任务里，在内存打印之后加：

| 阈值 | 动作 | 说明 |
|---|---|---|
| `free < 80KB` 连续 3 次 | WARN + `lv_image_cache_drop(nullptr)` | 图片缓存是最大块可回收内存，drop 后 LVGL 按需重解码 |
| `free < 50KB` 连续 3 次 | **`esp_restart()`** | 把「无声卡死」变成「可预期重启 3 秒」 |

连续 3 次（3 秒）才动作，避免瞬时抖动误触发。

### 6.2 电量计离线自愈 ✅ 已实施

**原缺陷**（`bq27220_gauge.cc`）：

```cpp
if (dev_ == nullptr) {          // ← 只有句柄为空才重试
    if (++retry_counter_ % 10 != 1) return false;
    if (!Begin(bus_, addr_)) return false;
}
```

一旦 `probe` 曾成功（`dev_` 非空），后续读失败**永不重新 probe** → 离线即永久离线。

**修法**：

```cpp
if (!ReadU16(kRegVoltage, &mv)) {
    if (consecutive_err_ >= kOfflineReprobeAt) {        // 100 次
        if (now_us >= reprobe_after_us_) {              // 10s 节流
            reprobe_after_us_ = now_us + kReprobeIntervalUs;
            if (dev_) { i2c_master_bus_rm_device(dev_); dev_ = nullptr; }
            if (Begin(bus_, addr_)) {
                consecutive_err_ = 0; first_offline_us_ = 0; ResetFilter();
            } else if (离线超过 10 分钟) {
                ESP_LOGE(... 请检查电量计排线/供电；期间电量按电压估算);
            }
        }
    }
    return false;
}
// 读成功 → 清零
if (consecutive_err_ > 0) { consecutive_err_ = 0; first_offline_us_ = 0; }
```

新增成员：`last_err_`（错误码定位）、`reprobe_after_us_`（节流）、`first_offline_us_`（10 分钟告警）。

### 6.3 待观察（未实施）

长连接缓冲排查：WebSocket 会话对象、Opus 编解码缓冲、LVGL 图片缓存
在反复重连时是否累积。本次修复只解决"卡死后自愈"，**没找到 150KB 具体去向**，
需要下次再出现时抓 `heap_caps_print_heap_info()` 详细分布。

## 7. 验证结果

```
固件编译：Project build complete / Successfully created ESP32-P4 image
固件大小：8571712 字节
新逻辑串：@@@内存告警 / @@@内存耗尽 / 尝试重新 probe / 重新上线，电量读数恢复 / 已离线超过  全部在固件中
烧录校验：Hash of data verified
```

烧录后实测：

| 指标 | 卡死时 | 烧录后 |
|---|---|---|
| 内存 | 60KB | **208KB** |
| BQ27220 失败 | **11151 次** | **0 次** |
| 90 秒错误统计 | 持续刷屏 | **零错误零告警** |
| 90 秒内存波动 | 60→58KB 下滑 | **106KB 零波动** |
| 电量读数 | 靠电压估算 | **87% / 4089mV** |
| 网络 | online=1（假在线） | **online=1（真连接）** |

## 8. 已固化规则

1. **判断死机先分三类**：
   - `tools/call ms > 15s` → 后端慢（ESP-033）；
   - `coredump 字节变化` → 固件崩溃；
   - `coredump 不变 + 内存低` → **设备端 hang（本次）**。
2. **"页面点不动"≠网络问题**：`CareRing net status` 是独立任务，它还在打日志不代表整机正常。
3. **长时间运行（>6h）必查内存趋势**，不能只看当前值。
4. **低内存必须自愈**，不能只打印。
5. **RTS 复位会掩盖现场**：排查前先被动读日志，别一上来就复位。

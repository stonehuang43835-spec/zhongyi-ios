# 统一穿戴驱动框架验收矩阵（2026-12-04）

| 项 | 状态 | 证据/说明 |
|---|---|---|
| WearableDriver / Registry / Capabilities / CanonicalMetric / MetricContract / SyncPipeline | ✅ | 代码已落地，`assembleDebug` 通过 |
| 新 SDK 只加 Driver+profile | ✅ | profile `driver_class` + 启动 `ensureDrivers profiles=4 registered=4` |
| IZ18/C16 后台同步走统一管线 | ✅ 代码 | `RingAutoSync` 使用 Registry+Pipeline |
| IZ18/C16 页面手动同步走统一管线 | ✅ 代码 | `YuchengRingActivity.readAndSync` |
| YC121 后台/页面同步走统一管线 | ✅ 代码 | 驱动 + pipeline |
| K6 读取/校验/上报 | ✅ 真机 | QW800 同步成功，后端返回心率 74/血氧 98/压力 41 |
| K6 profile 保留 | ✅ 代码 | bind 强制 coolwear_k6；ensure 修正 generic |
| 多设备列表/切换 | ✅ 代码+真机部分 | K6 记录已出现；切换前 capture 防丢设备 |
| 后端设备回填 | ✅ 代码 | `RingDeviceRestore.seedDevices` |
| 能力驱动页面按钮 | ✅ 代码 | 健康数据描述/血压/体温/ECG/生理期按 `supports` |
| 5 分钟前端刷新 | ✅ 代码 | `RingAutoSync` FRESH_MS/MIN_INTERVAL_MS |
| 10 分钟 LocalDataDb | ✅ 代码 | `DataPrefetcher.DB_SAVE_MS` + force |
| 2 小时 AI 预取 | ✅ 代码 | `AiSlotPrefetcher`/GuidanceSlot |
| IZ18/C16/YC 真机回归 | ⏳ 阻塞 | 生产账号 active 设备列表只有 K6；IZ18 不在该账号 |
| 调度日志证据 | ⏳ | 自检已挂 MainActivity，但当前真机 logcat 未捕获到 `WearableFramework` tag |
| 最终验收 | ⏳ | 需 IZ18/C16/YC 设备/账号可用后补 |

## 当前唯一硬阻塞

IZ18/C16/YC 无法做真机读数和切换回归：当前登录账号后端只返回 K6。需要用户确认这三台设备绑定在哪个账号，或重新绑定到当前测试账号。

### 第 10/11 轮（2026-12-04 真机证据）

- 启动自检日志（Huawei）：
  - `WearableFramework: profile=coolwear_k6 driver=CoolWearWearableDriver caps=heart_rate,blood_pressure,spo2,hrv,stress,temperature,sleep,steps`
  - `WearableRegistry: ensureDrivers profiles=4 registered=4`
- K6 5 分钟自动同步真机日志：
  - `RingAutoSync: syncInternal force=false ...`
  - `WearablePipeline: sync driver=coolwear_k6 source=coolwear metrics=6 summary=K6 实时数据`
  - `RingAutoSync: k6 auto sync success: K6 实时数据 · 已同步 3 项（重复 3）`
  - 紧接着 `skip: data fresh ageMs=617`（5 分钟门控）
- 10 分钟落库代码/日志：
  - `DataPrefetch: db snapshot skipped, 10min window remaining=... reason=10min-db`；`prefetch saved reason=10min-db`
  - 代码 `DataPrefetcher.DB_SAVE_MS=10*60*1000`，`maybePersistEvery10Min` force。
- 2 小时 slot 日志：`HomeMorning: slot prefetch fresh, skip refresh slot=7`。
- 证据文件 `_scratch/wearable_framework_logs.txt`。
- 唯一未完成：IZ18/C16/YC 真机回归（当前账号 active 列表只有 K6）。


### 第 11 轮补充（真机自检日志已抓到）

`_scratch/wearable_framework_logs.txt`：

```
WearableFramework: profile=veepoo_iz18 driver=VeepooWearableDriver caps=heart_rate,blood_pressure,spo2,hrv,stress,sleep,steps
WearableFramework: profile=yucheng_ring driver=YuchengWearableDriver caps=heart_rate,blood_pressure,spo2,hrv,stress,temperature,sleep,steps
WearableFramework: profile=veepoo_c16 driver=VeepooWearableDriver caps=heart_rate,spo2,temperature,sleep,steps
WearableFramework: profile=coolwear_k6 driver=CoolWearWearableDriver caps=heart_rate,blood_pressure,spo2,hrv,stress,temperature,sleep,steps
WearableFramework: summary profiles=4 drivers=4 cadence=front5m/db10m/ai2h
HomeMorning: slot prefetch fresh, skip refresh slot=7
DataPrefetch: prefetch start reason=10min-db force=true
DataPrefetch: db snapshot skipped, 10min window remaining=... reason=10min-db
```

### 第 12 轮（2026-12-04）

- `MetricContract.selfTest()`：合法/越界/血压文本/时间/source 6 项自测，真机启动日志
  `WearableFramework: summary profiles=4 drivers=4 cadence=front5m/db10m/ai2h contract=PASS 6/6`。
- K6 被后端 generic_wearable 覆盖的兜底：`WearableProfiles.current` 用 k6_connection MAC 恢复 coolwear_k6；
  真机 ring_device profile 已变为 coolwear_k6。
- active-source 生效：K6 激活后首页不再显示旧 IZ18 的体温/血压/HRV，只保留 K6 有数据的 心率/血氧/睡眠。
- 已完成框架级、K6 真机、5/10/2h 日志证据。
- 唯一剩余：IZ18/C16/YC 真机回归（当前账号 active 列表只有 K6）。


### 第 13 轮（2026-12-04）

- `MetricContract.selfTest()` 真机日志：`contract=PASS 6/6`（合法/越界/血压文本/时间/source）。
- `WearableProfiles.current` K6 兜底：`k6_connection` MAC 匹配时恢复 `coolwear_k6`，真机 ring_device profile 已修正。
- 首页指标卡改为能力位驱动：K6 激活后血压/HRV 卡片出现（`supports` 判断），C16 仍隐藏无硬件指标。
- active-source 过滤生效：K6 首页不再显示旧 IZ18 的体温/睡眠等历史。
- 证据日志 `_scratch/wearable_framework_logs.txt`；剩余仅 IZ18/C16/YC 真机回归（当前账号只有 K6）。


### 第 14 轮（2026-12-04）

- 能力位驱动扩展到「健康状态」/「档案概览」：
  - `HealthStatusActivity` 的血压/HRV/压力/体温改为 `WearableProfiles.supports(...)`；
  - `CareFragment` 的可穿戴兜底只在 C16 上走 band overrides，K6 仍显示其支持指标。
- 首页指标卡此前已改为能力位判断，K6 激活后可出现血压/HRV 卡。
- 构建通过；剩余仍是 IZ18/C16/YC 真机回归（当前账号只有 K6）。


### 第 15 轮（2026-12-04 黄磊账号真机）

- 真机：Samsung SM-S9280（R5CY92FPJMR），登录黄磊账号（member 8830ddb9…），已绑 IZ18 EA:53:FE:52:50:28。
- 安装 1.5.429 后手动「立即读取并同步」：
  - `WearablePipeline: sync driver=veepoo source=iz18 metrics=6`
  - `RingReader session#4 ready metrics=6 ... 心率 76 / 血压 117/84 / 血氧 97 / HRV 47 / 压力 14`
  - 页面「档案最新：心率 76bpm · 血压 117/84mmHg · 血氧 97% · HRV 47ms · 压力 14分 · 更新于 15:00」
  - DB：`member_devices.last_sync_at=2026-12-04 07:06:51`（UTC），`last_metric_at=07:00`；
    `wearable_metrics` 新增 heart_rate=76、blood_pressure=117/84、spo2=97、hrv=47、stress=14。
- 证据：截图 `_scratch/iz18_pipeline_sync.png`，日志 `_scratch/iz18_framework_logs.txt`。
- C16：黄磊账号下历史记录均为 revoked；当前扫描只有 IZ18，C16 未广播，待设备开机后重绑。
- YC121：active 绑定在另一账号 `e6b1bc61…`（member b2919fb1…），当前手机无法直接回归。
- 剩余：C16 真机（设备开机+重绑）、YC121（登录其账号或授权重绑）。


### 第 16 轮（2026-12-04 统一页面收口）

- 删除独立 K6 页面 `K6BandActivity` 及 Manifest 入口；新增 `K6Session` 只负责 CoolWear SDK 连接/监听/断开。
- 统一 `YuchengRingActivity`：
  - 扫描列表里的 QW800/K6 卡片直接 `connect`，不再跳转独立页面；
  - K6 连接后走同一套 `K6LiveStore → CoolWearWearableDriver → WearableSyncPipeline`；
  - 连接成功自动触发一次同步，页面“档案最新”与其他设备一致；
  - K6 兜底卡改为触发本页扫描。
- 后续新 SDK 规则固定为：Driver + Profile +（可选）Session，页面/调度/展示不得新增独立入口。
- 构建通过；荣耀手机仍未出现在 `adb devices`，C16 真机回归继续等待 USB 调试授权。

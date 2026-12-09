# iOS 穿戴 SDK 全量接入（2026-12-09，build 20）

## 本次代码级完成

`Core/VeepooWearableService.swift` 重写，对齐 Android `RingReader` 的口径：

| 能力 | 实现 |
|---|---|
| 扫描 / 连接 / 默认密码 0000 | 沿用 SDK，连接成功以密码校验状态 4 为准 |
| **设备校时** | 连接成功后 `veepooSDKSettingTime`（避免设备日期落后一天） |
| 电量 | `veepooSDKReadDeviceBatteryInfo` |
| 步数 | 当天原始数据 `stepValue` 求和；缺失时回退 `veepooSDKGetStepData` |
| 睡眠 | `veepooSDKGetAccurateSleepData`（昨天→前天→今天），`sleepDuration` 分钟换算小时 |
| 心率 | 原始数据最新 `heartValue`；缺失时单次点测（12s 超时） |
| 血压 | 原始数据最新 `systolic/diastolic`；缺失时 `veepooSDKTestBloodStart`（70s 超时） |
| 血氧 | 当天血氧历史最新值；缺失时 `veepooSDKTestOxygenStart`（45s 超时） |
| HRV | 当天 HRV 历史最新 `hrvValue` |
| 压力 | 原始数据最新 `stress`；缺失时 `veepooSDK_stressTestStart` |
| 体温 | 当天体温历史最新值；缺失时 `veepooSDK_temperatureTestStart`（40s 超时） |
| 消耗 / 距离 | 原始数据 `calValue/disValue` 求和 |
| 手环（C16/Smart band） | 按 Android 口径跳过血压 / HRV / 压力 |
| 上报后端 | `Core/WearableSyncService.swift`：找/建设备 → `POST /api/v1/devices/{id}/sync`（Bearer） |
| 自动同步 | `WearableAutoSync` 每 5 分钟重连后读取并上报（仅 App 活跃期间） |
| 手动同步 | 穿戴页新增「读取并同步到健康档案」 |

每条指标带 `type/value/value_text/unit/start_at`，与后端 ingest 契约一致；`blood_pressure` 用 `value_text="118/76"`。

## 仍然没做/做不到

- **CoolWear K6**：iOS 只有 `CoolWearSdk` 空壳（`canImport` 检查），扫描/连接/读取未接入；设备能力页已改为“待接入”。
- **后台 BLE**：iOS 没有 Android 那样常驻前台服务，只在 App 活跃时同步；后台需要 CoreBluetooth state restoration（未做）。
- **ECG**：SDK 有 `veepooSDKTestECGStart`，本次未接（Android 是独立 ECG 页，需要真机电极配合）。
- **手动测量的长耗时**：血压 50–70s、血氧 20–45s、压力/体温 30–60s；若历史数据为空，首次同步会明显变慢。
- **真机未验证**：本机无 iPhone，以上全部只过了编译；需要 build 20 在真机连接 IZ18/C16 验证。

## 真机验证步骤（用户）

1. TestFlight 安装 **1.0 (20)**；
2. 我的 → 智能穿戴设备 → 扫描 → 连接 IZ18/C16（密码默认 0000）；
3. 等状态变为「已连接并同步 N 项到健康档案」；
4. 首页 / 档案页看心率、血压、血氧、睡眠、步数是否出现；
5. 若失败，把本页状态文案、iOS 设置→隐私→分析与改进→分析数据里 `LingdongKangyang` 日志发我。

## 需要观察的日志点

- 连接：`已连接（密码校验通过）`
- 读取：页面「本次读取」里的 9 项数值
- 上传：状态栏「已同步 N 项到健康档案」；后端 `GET /members/{id}/wearables/summary` 可见对应 metric

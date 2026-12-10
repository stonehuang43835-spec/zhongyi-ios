# 新穿戴 SDK 接入清单（统一驱动框架）

目标：**新 SDK 只新增 Driver + profile，不改公共页面/调度/校验/上报**。
完成后自动获得：5 分钟前端刷新、10 分钟 LocalDataDb 落库、2 小时 AI 预取、绑定/恢复/解绑、能力位 UI、统一上报。

## 1. 实现 Driver

新增 `XxxWearableDriver implements WearableDriver`：

- `profileId()`：与 profile 的 `id` 一致；
- `source(Context)`：上报 source（如 `newco`）；
- `isConnected(Context)`：SDK 连接态；
- `read(Context, ReadMode, Callback)`：
  - 扫描/连接/认证留在 Driver 内；
  - 回调 `onBattery`、`onStatus`、`onMetrics(JSONArray)`、`onError`；
  - metrics 字段必须为 `metric_type/value/unit/start_at/source`（血压用 `systolic/diastolic/value_text`）。

> SDK 差异（扫描、配网、密码、MTU、通知、单位）全部在 Driver 内消化，不要写进页面。

## 2. 加 profile

在 `WearableProfiles` 内置 JSON（或后端 profile）加一条：

```json
{
  "id": "newco_ring",
  "driver_class": "com.lingdong.kangyang.voice.NewcoWearableDriver",
  "display_name": "NewCo 智能戒指",
  "type": "ring",
  "protocol": "newco",
  "match": {
    "name_patterns": ["NewCo", "NC-Ring"],
    "mac_known": []
  },
  "capabilities": {
    "battery": true,
    "heart_rate": true,
    "blood_pressure": false,
    "spo2": true,
    "hrv": true,
    "stress": false,
    "temperature": true,
    "sleep": true,
    "steps": true,
    "distance": true,
    "active_energy": true,
    "ecg": false,
    "women_health": false
  }
}
```

- `driver_class` 由 `WearableRegistry` 反射实例化，**不需要改注册表**；
- `capabilities` 决定页面自动显示哪些指标/按钮（血压/体温/ECG/生理期等）。

## 3. 自动注册与能力 UI

- `WearableRegistry.current(context)` 读取当前 active profile，查已注册驱动，未注册则按 `driver_class` 实例化；
- `WearableCapabilities.supports(metric)` 驱动：
  - 设备页指标描述；
  - 血压/体温/ECG/生理期按钮；
  - 后续首页/档案/健康分析同样只读统一快照。
- 多设备：`WearableDeviceList` 按 MAC 保存整机快照，`activate` 切换 active。

## 4. 验收（必须全过）

1. 扫描识别：广播名/MAC 命中 profile；
2. 连接/认证：Driver 连接成功，`isConnected=true`；
3. 首读：capabilities 内的指标都出现在 `onMetrics`；
4. 契约：`MetricContract` 不丢弃合法指标、能拒绝越界值；
5. 上报：`WearableSyncPipeline` 成功，后端返回档案最新值；
6. 绑定：`RingSyncManager.bind` 写入 device_id/ingest_token，profile 不被后端 generic 覆盖；
7. 多设备：`WearableDeviceList` 有记录、可切换 active；
8. 调度：5 分钟前端刷新、10 分钟 LocalDataDb、2 小时 AI 预取仍由公共层执行；
9. 能力 UI：capabilities 关闭的指标/按钮不出现；
10. 解绑/换机：`RingSessionGuard` 清列表，重登录可恢复。

## 不需要改的东西

- `RingAutoSync` / `HealthMonitorService` 调度；
- `RingSyncManager` 上报与绑定流程；
- `LocalDataDb` / `WearableLatest` / `AiSlotPrefetcher`；
- 首页 / 档案 / 健康分析页面。

## 当前迁移状态

- IZ18/C16/YC121：Driver + 页面/后台读取均走统一层；
- K6：K6LiveStore + Driver + 单页同步真机跑通；
- 多设备列表/active 切换、能力驱动按钮已接；
- 剩余：完整真机回归与 5/10/2h 调度证据（见 `wearable-driver-framework-2026-12-04.md`）。


## 页面统一硬规则（2026-12-04）

- 禁止为新 SDK 新增独立设备页/独立指标页；
- 扫描、连接、指标展示、同步按钮统一在 `YuchengRingActivity`；
- SDK 差异只允许封在 `XxxWearableDriver`（数据）和 `XxxSession`（连接/实时回调）里；
- 连接成功后统一走 `CanonicalMetric → MetricContract → WearableSyncPipeline`；
- 前端 5 分钟、LocalDataDb 10 分钟、AI 2 小时由公共层执行，驱动不得自行另写一套。

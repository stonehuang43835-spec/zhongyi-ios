# 智能穿戴设备注册表与跨平台自动匹配规范（Android / HarmonyOS / iOS）

> 用户要求（2026-11-28）：“调试过的任何智能穿戴设备，都需要满足安卓、鸿蒙和将来 IOS 自动匹配。”
> 目标：**同一份设备档案（registry）驱动三端识别、连接、能力判断、数据读取与上报**；新增设备只需补 profile + 各端回归，不再为每个型号写一套 if/else。

## 1. 已知设备档案

### 1.1 IZ18（智能戒指，Veepoo/HBand SDK）——已在 Android 调试、Harmony 做过基础适配
```json
{
  "id": "veepoo_iz18",
  "display_name": "IZ18 智能戒指",
  "type": "ring",
  "protocol": "veepoo",
  "vendor": "Veepoo",
  "match": {
    "manufacturer_ids": ["0xF8F8"],
    "name_patterns": ["IZ18", "LZ18", "Veepoo"],
    "sdk_model_names": ["IZ18"],
    "mac_known": ["EA:53:FE:52:50:28"]
  },
  "capabilities": {
    "battery": true, "heart_rate": true, "blood_pressure": "optical_estimate",
    "spo2": true, "hrv": true, "stress": true, "temperature": false,
    "sleep": true, "steps": true, "distance": true, "calories": true, "ecg": false
  },
  "connection": {"password": "0000", "bind_required": true},
  "platforms": {
    "android": {"sdk": "vpbluetooth/vpprotocol (AAR)", "reader": "RingReader.java", "sync": "RingSyncManager/RingAutoSync"},
    "harmony": {"sdk": "@veepoo/vpble-sdk", "reader": "services/RingSdk.ets", "sync": "services/RingSync.ets"},
    "ios": {"sdk": "Veepoo iOS SDK（后续接入）", "reader": "DeviceProfileReader（待建）", "sync": "RingSync（待建）"}
  }
}
```

### 1.2 C16（智能手环，Veepoo/HBand SDK；来源：用户提供的 `C16项目配置表-V1.1`）
```json
{
  "id": "veepoo_c16",
  "display_name": "C16 智能手环",
  "type": "band",
  "protocol": "veepoo",
  "vendor": "Veepoo",
  "hardware": {"chip": "REALTEK8762", "sensor": "VC30F", "battery_mah": 30, "waterproof": "IP68"},
  "match": {
    "manufacturer_ids": ["0xF8F8"],
    "name_patterns": ["C16", "Smart band", "SmartBand"],
    "sdk_model_names": ["C16", "SMART BAND"],
    "mac_known": ["41:42:1D:C0:9C:BA"]
  },
  "capabilities": {
    "battery": true, "heart_rate": true, "spo2": true, "temperature": true,
    "sleep": true, "steps": true, "distance": true, "calories": true,
    "women_health": true, "blood_pressure": false, "hrv": false, "stress": false, "ecg": false
  },
  "connection": {"password": "0000", "bind_required": true},
  "platforms": {
    "android": {"sdk": "vpbluetooth/vpprotocol (AAR)", "reader": "RingReader.java", "sync": "RingSyncManager/RingAutoSync"},
    "harmony": {"sdk": "@veepoo/vpble-sdk", "reader": "services/RingSdk.ets", "sync": "services/RingSync.ets"},
    "ios": {"sdk": "Veepoo iOS SDK（后续接入）", "reader": "DeviceProfileReader（待建）", "sync": "RingSync（待建）"}
  }
}
```

## 2. 统一数据契约（后端 metric_type 白名单）
`battery(本地展示)`、`heart_rate`、`blood_pressure`、`spo2`、`temperature`、`sleep`、`steps`、`distance`、`active_energy`、`hrv`、`stress`、`met`、`respiration_rate`、`glucose`（按设备能力）；`source` 统一设备/平台标识；累计型指标只报当日增量，睡眠用小时/结构文本。

## 3. 自动匹配算法（三端一致）
1. **扫描**：按 `manufacturer_id=0xF8F8` 扫描（Veepoo）；拿到 `deviceName`、`address(MAC)`、RSSI、manufacturer data。
2. **预匹配**：用 `name_patterns` + `sdk_model_names` + 已绑定 MAC（本地 lastMac）与 registry 匹配；同时用后端已绑定设备 `external_id/platform/model` 交叉校验。
3. **连接后判定**（权威）：连接成功 → 读 `DeviceService.getDeviceInfo()`（modelName/manufacturer/firmware）与 `FeatureList/featureMask` → 在 registry 中按 `sdk_model_names`/capability 位匹配；无法匹配则按能力位生成 **generic profile**（不阻断使用）。
4. **归属校验**：连接/绑定/上报前调用 `/api/v1/devices/binding-status?external_id=<MAC>`；`bound_to_other` 阻断；已绑定当前成员则复用设备（不重复创建/不重复配对）。
5. **设备身份持久化**：本地保存 `profile_id/model/deviceName/address/battery/capabilities/lastConnectedAt`；未主动解绑默认保持绑定，前台静默重连（节流/退避），不重复弹连接引导。
6. **数据读取**：按 profile.capabilities 逐项读取；不支持项跳过并在日志/支持矩阵中标注 `unsupported`；单指标失败不影响其它指标。
7. **展示**：UI 显示“<设备名/型号> 已连接 · 电量 X%”（如 C16 已连接）；未知型号显示“智能穿戴设备已连接”，不称“戒指”。

## 4. Registry 分发方式
- 新增后端只读接口 `GET /api/v1/devices/profiles?lang=` 返回上述 profiles（含本地化 display_name/字段），客户端启动/连接时拉取并缓存；离线时用内置默认 registry。
- 设备绑定/上报时在 `device_meta` 写入 `profile_id/model/firmware/capabilities`，便于服务端与后续 iOS 复用。
- 新增设备流程：1) 在 `docs/wearable-device-registry.md` 增加 profile；2) 后端 profiles 接口更新；3) Android/Harmony 回归识别/读取/上报；4) 更新支持矩阵与测试证据。

## 5. iOS 将来接入
- iOS 端实现同一套 `WearableProfile` 解析（JSON 与 backend profiles 接口一致）；
- 使用 Veepoo iOS SDK 的扫描/连接/密码/能力查询，按 profile.capabilities 读取；mac 作为 external_id；绑定/上报复用现有 `/api/v1/devices` `/devices/bind` `/devices/ingest` 契约；
- 不在 iOS 客户端写死设备型号/字段，全部来自 registry；新增设备不需要改 iOS 代码，只需 registry 更新（必要时补 capability reader）。
- 验收标准：Android/Harmony 已有的每个已调试设备，在 iOS 接入后同一 MAC 能识别同一 profile、读取同一能力集、上报同一 metric 契约。

## 6. 当前验证状态（2026-11-28）
| 设备 | Android | Harmony | iOS |
|---|---|---|---|
| IZ18 | 已真机调试（历史） | 基础适配（本次 C16 修复后复用同链路） | 待接入（规范已就绪） |
| C16 | 代码复用同 SDK，待真机复测 | 已连接、睡眠 0.6h 已上报；全指标读取开发中 | 待接入（规范已就绪） |

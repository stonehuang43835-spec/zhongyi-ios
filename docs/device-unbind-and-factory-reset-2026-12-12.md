# 设备解绑与「解绑并清除历史数据」（2026-12-12 新功能 2）

> 用户需求原文：
> 把「我的-语音与设备」里的「设备与数据同步」和「智能穿戴设备」合并，保留「智能穿戴设备」，
> 同时要支持**解绑**和**解绑并清除历史数据**（智能设备端的数据，恢复出厂设置，**不是 APP**）。

## 1. 两个动作的语义（不得混用）

| 动作 | 账号↔设备绑定 | APP 里的历史记录 | 设备里的数据 |
|---|---|---|---|
| **解绑** | 释放（`status=revoked`） | **保留** | 不动 |
| **解绑并清除历史数据** | 释放 | **保留** | **清空 / 恢复出厂** |

- 「清除」清的是**设备端数据**，不是 App 记录；App 的 `wearable_metrics` 只是脱离设备，不删。
- 这是不可恢复操作：客户端必须**二次确认**（弹窗写明“设备会自动关机并断连，属正常”）。
- 设备固件若本就支持在设备菜单里恢复出厂，App 侧下发失败时应引导用户去设备菜单，**不得谎称已清除**。

## 2. 各端 SDK 能力（2026-12-12 实测，证据见 `_scratch` 解包产物）

| 平台 | 能否清设备端 | 确切 API | 回执 |
|---|---|---|---|
| HarmonyOS（Veepoo HAR `veepoo-vpble-sdk-1.2.8`） | ✅ 最完整 | `deviceControlService.factoryReset()` / `clearData(ClearDataType.ALL=255)` | `{success, errorMessage}` |
| Android · Veepoo（IZ18/C16，`vpprotocol-2.3.97.15`） | ✅ | `VPOperateManager.clearDeviceData(IBleWriteResponse)` | 仅写回调 `code==0`，**不等于已清完** |
| Android · 玉成 YC（`ycbtsdk-release`） | ✅ | `YCBTClient.settingRestoreFactory(BleDataResponse)`；分类型另有 `deleteHealthHistoryData(Health_DeleteAll=1348)` | `onDataResponse(code, ratio, result)`；**code 具体值未真机验证，不得写死成功** |
| Android · CoolWear K6 | ✅ | `sendClearData()`（`DATA_TYPE_CLEAN_DATA=207`） | 无回调（弱确认） |
| iOS · Veepoo（`VeepooBleSDK.framework`） | ✅ | `veepooSDKClearDeviceData` | **SDK 明确无回调**，只能“已下发 + 观察断连” |
| iOS · CoolWear（`BluetoothLibrary.framework`） | ✅ | `CE_ClearDataCmd` via `CEProductK6.sendCmdToDevice` | `complete(NSError?)` |
| iOS · 玉成 YC | ❌ **没有** | 项目未集成 YC iOS SDK（`Vendor/` 无 `YCProduct`） | 必须返回 `unsupported` |

**明确不能当“清除”用的**：`VPOperateManager.resetDeviceData`、`YCBTClient.resetBond`、K6 `CE_SyncResetCmd`/`sendDeviceRestart`、
Harmony `deviceControlService.reset()` —— 都是**软复位，数据不丢**。

## 3. 服务端两段式接口

```text
POST /api/v1/devices/unbind/prepare
  { device_id, clear_device_data: bool, ios: bool }
  → { ok, device:{id,name,external_id,platform}, action: unbind|unbind_and_clear,
      clear_supported, clear_method, clear_token?, message }
    · 校验设备属于当前账号的成员（越权直接拒）
    · clear_supported=false 时（如 iOS+玉成、手机健康数据类设备）如实告知，只允许解绑
    · clear_device_data=true 且支持 → 签发一次性 clear_token（TTL 300s）

POST /api/v1/devices/unbind/confirm
  { device_id, clear_token, clear_result: cleared|unsupported|write_failed|no_response|not_attempted, clear_detail }
  → { ok, unbound, action, clear_result, token_verified, message }
    · 校验令牌（存在/未用过/未过期），消费令牌
    · 设备置 revoked、清 ingest 归属；**不删 APP 健康数据**
    · 写 device_unbind_audits 审计

GET /api/v1/devices/unbind/audits?limit=20     → 审计列表
```

设计要点：
- **令牌而不是“信任客户端”**：避免直接调一个 DELETE 就把设备清了；令牌一次性、5 分钟过期、绑定设备与账号。
- **回执分档**：`cleared`（确认清空）/`write_failed`（指令写失败）/`no_response`（SDK 无回调，未知）/
  `unsupported`（该端没能力）/`not_attempted`（用户只解绑）。UI 文案必须区分，不能统一显示“已清除”。
- 平台识别 `_device_platform()` 读 `platform/device_model/name/external_id/device_meta.profile_id`；
  手机健康数据类设备（`apple_health/health_connect`）识别为 `unknown` → **不支持清设备端**。

## 4. 客户端要做的事（同一轮四端）

1. **菜单合并**：「我的 → 语音与设备」里把「设备与数据同步」(`menuDevice` → `DevicesActivity`) 与
   「智能穿戴设备」(`menuYuchengRing` → `YuchengRingActivity`) 合并成**一个「智能穿戴设备」入口**，
   进入后分段展示：当前设备 / 连接与同步 / 附近设备 / 解绑与清除。
2. 解绑按钮 → `prepare(clear_device_data=false)` → `confirm(not_attempted)` → 本地 `RingDeviceStore.clearBinding()`。
3. 「解绑并清除历史数据」→ 二次确认弹窗 → `prepare(clear_device_data=true)`：
   - `clear_supported=false` → 只做解绑并在弹窗里说明原因（iOS+玉成 / 手机健康数据）；
   - `clear_supported=true` → 在**设备已连接**状态下调对应 SDK → 按真实回执 `confirm`：
     Veepoo/YC 仅写回调 → `write_failed` 或 `no_response`；Harmony `success===true` 才 `cleared`；
     iOS Veepoo 无回调 → `no_response`（文案：“已下发，设备会自动关机；无法从系统确认结果”）。
   - 清除后断开连接、清本地绑定、首页显示“设备已解绑”。
4. i18n：新增文案（菜单名、两个按钮、二次确认、五种回执文案、设备型号不支持提示）
   Android 11 / Harmony base+9 / Web 10 / iOS 10，同一轮补齐。

## 5. 边界（不得写成已验证）

- 后端接口代码完成，**未部署**。
- 三端 SDK API 已用 `javap`/头文件/`.d.ets` 证实**存在**，但**均未真机执行**：
  玉成 `onDataResponse.code` 成功值未确认；Veepoo/iOS 无回调无法确认“是否真的清完”。
- 四端 UI 合并与按钮**未实现**（Android 现有 `DevicesActivity.revoke()` 只做 `PATCH status=revoked`，不发清除指令）。
- 归档旧路径：`DevicesActivity.revoke()` 仍保留，但应改为走新的 prepare/confirm 两段式，避免绕过令牌与审计。

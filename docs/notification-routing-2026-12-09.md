# 通知点击全局路由（2026-12-09）

目标：任何端口（Android / HarmonyOS / iOS）的通知或预警卡片，点击后打开**对应内容界面**，不允许只回首页、空页或列表。

## 统一约定

- 通知携带 `target`（可选参数：`metric`、`alert_id`、`reminder_id`）。
- 能直接定位页面的，直接启动对应 Activity/Page；
- 只能落到主界面的，带 `target + tab`，由主界面兜底；
- 无法识别的 `target` 落到「家庭关怀/提醒」页，禁止空白首页。

## Android

新增 `NotificationRouter`（`hardware/android/.../voice/NotificationRouter.java`），所有通知统一走它：

| 通知 | 目标 |
|---|---|
| 今日首检 `first_check` | `FirstCheckActivity` |
| 位置/围栏 `location/geofence` | `ElderLocationHomeActivity` |
| SOS `sos` | `SosActivity` |
| 检查报告 `report` | `RecordsCenterActivity` |
| 久未出门/设备未戴/签到/好消息 | `FamilyCareActivity` |
| 指标异常（`source_id` 是 heart_rate 等） | `MetricDetailActivity` |
| 其它 wearable/health/anomaly | `HealthStatusActivity` |
| 家庭加入申请/审核 | `FamilyJoinRequestsActivity` / MainActivity tab 2 |
| 提醒/睡眠复提醒/语音提醒 | MainActivity tab 2（`TARGET_REMINDERS`） |
| 久坐 | `DailyReportActivity` |
| 健康监测服务 | `HealthStatusActivity` |
| 唤醒服务恢复 | `BackgroundSettingsActivity` |
| 更新 | `InstallPromptActivity` |
| 唤醒/实时语音 | `CloudVoiceActivity` / `RealtimeVoiceActivity` |

`MainActivity` 新增 `handleNotificationTarget()`：`onCreate`/`onNewIntent` 都消费 `notify_target`；未知 target 回家庭关怀 tab。

## HarmonyOS

`Notify.publishFamilyAlert(..., page)` 新增页面参数；`Index` 按 `alert_type` 映射：

| alert_type | 页面 |
|---|---|
| `first_check` | `dailyCare` |
| `location/geofence` | `elderLocation` |
| `report` | `archive` |
| `wearable/health/anomaly` | `healthStatus` |
| 其它 | `familyAlerts`（预警列表） |

`EntryAbility` 已把 `dshPage`/`reminderAction` 放入 `PendingNav`；`Index.consumePendingNav()` 新增 `elderLocation`，其余页面已有映射。未知 page 仍走兜底。

## iOS

iOS 当前**没有系统通知生产链路**，只有「预警」列表；本轮把 `AlertsView` 的卡片从不可点改为 `NavigationLink`：

| alert_type | 目标 |
|---|---|
| `first_check` | `FirstCheckView` |
| `location/geofence` | `ElderLocationRecordsView` |
| `sos` | `SosView` |
| `report` | `RecordsCenterView` |
| 指标 `source_id` | `MetricDetailView` |
| 其它 wearable/health/anomaly | `HealthStatusLoaderView` |
| 其它 | `FamilyView` |

> iOS 若后续接 APNs/本地通知，`userInfo` 应带 `target`，复用同一目标表；当前无通知生产者，不能宣称 iOS 系统通知已验证。

## Web/PC

前端当前没有通知中心/Service Worker 通知；若后续接入，按同一 `target` 表跳转对应路由，未知 target 回首页/健康档案。

## 验证

- Android `assembleDebug` **BUILD SUCCESSFUL**；APK `app-debug.apk`。
- HarmonyOS `assembleHap` **BUILD SUCCESSFUL**；HAP 见下。
- iOS **未编译**（Windows 无 Xcode）。
- 无真机：`adb devices` / `hdc list targets` 为空，点击链路未做真机点按；代码级路由已统一。

## 构建产物

- Android APK：`hardware/android/app/build/outputs/apk/debug/app-debug.apk`
  - 91,361,244 B，SHA256 `0E7C28DE…86A4`（仅本地，未发布）
- HarmonyOS HAP：`hardware/harmonyos/LingdongKangyang/entry/build/default/outputs/default/entry-default-signed.hap`
  - 13,194,790 B，SHA256 `0AD5D30E…CF57B`（仅本地，未发布）

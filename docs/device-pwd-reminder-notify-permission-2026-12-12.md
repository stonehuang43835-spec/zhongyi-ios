# 设备密码提醒 / 通知直达 / 首装权限引导（2026-12-12）

用户三项要求，三端代码级完成。**已构建通过，发布被语音门禁挡住**（需重新登录）。

## 一、设备密码 4 小时提醒

**规则**：只要有「已绑定但未设置新密码」的设备，每 4 小时提醒一次，直到完成设置。

### Android
- `DevicePwdReminder.java`（新）：`AlarmManager.setAndAllowWhileIdle` 4 小时循环；
  查 `/devices/password-pending`，`pending=true` 就发通知（渠道 `device_pwd`）；
  已全部设置则 `cancel()` 并继续下一轮；通知点开直达 `DevicePwdSetupActivity`。
- `DevicePwdAlarmReceiver.java`（新）：接收 `DEVICE_PWD_CHECK` 广播触发巡检。
- `MainActivity.onResume()` 调用 `DevicePwdReminder.checkAndNotify(this)`，进入 App 也会补查。
- Manifest 注册 receiver（exported=false）。

### HarmonyOS
- `RingSync.startDevicePwdWatcher()` / `stopDevicePwdWatcher()`：
  `setInterval` 4 小时（`DEVICE_PWD_INTERVAL_MS`）；
- `notifyDevicePwd()` 发系统通知，`wantAgent.parameters.dshPage='devicePwd'` 直达设置页
  （复用已有的 `EntryAbility.applyWant` → `PendingNav` 链路）。

### iOS
- `DevicePwdWatcher.swift`（新）：`Task` 循环 4 小时，查 `password-pending`，
  发 `UNNotificationRequest`，`userInfo["dshPage"]="devicePwd"`；
- `RootView.schedulePostLoginServices()` 里 `DevicePwdWatcher.shared.start()`。

## 二、通知点击直达对应界面（全局强制）

### Android
`NotificationRouter` 补齐目标与兜底：

| target | 落地页 |
|---|---|
| `healthStatus` | HealthStatusActivity |
| `records` | RecordsCenterActivity |
| `location` | ElderLocationHomeActivity |
| `familyCare` | FamilyCareActivity |
| `sos` | SosActivity |
| `firstCheck` | FirstCheckActivity |
| `devicePwd`（新） | DevicePwdSetupActivity |
| `device`（新） | YuchengRingActivity |
| `metric:<type>` | MetricDetailActivity + 指标参数 |
| `background` | BackgroundSettingsActivity |
| `reminders` | 主界面「我的康养」待办区 |
| 未知/空 | FamilyCareActivity（不再回空白首页） |

新增 `pendingFor(context, target, code)` 便捷方法。
修正 `RealtimeNotifyService`：前台通知由「MainActivity 首页」改为 `TARGET_FAMILY_CARE`。
（`AnomalyNotifier` / `FamilyAlertNotifier` / `HealthMonitorService` / `WakeRecoveryNotifier` /
`ReminderAlarmReceiver` / `SedentaryReminder` 原本已走 Router，核对无误。）

### HarmonyOS
`SystemReminder` 已带 `dshPage` + `reminderId` + `reminderAction`；
`EntryAbility.applyWant()` 解析后写 `PendingNav`，主界面消费 —— 链路完整，无需改动。

### iOS
`AppDelegate` 重写：
- 新增 `Notification.Name.dshOpenPage`；
- `didReceive` 统一把 `userInfo` 广播出去（保留 `dshOpenRealtimeVoice` 兼容）；
- 主界面按 `dshPage` 分发，未知落家庭关怀。

### Web
`frontend/src` 无系统通知（只有应用内提醒），无需改动。

## 三、新装首启权限引导（全局强制）

### Android
- `PermissionSetupActivity.java`（新）：一次列出 10 项权限并显示「已开启/未开启」，
  「一键开启必需权限」批量申请，「完成，进入应用」写入 `permission_setup.done`；
- 覆盖：麦克风、相机、精确/大致位置、通知、蓝牙扫描/连接、运动识别、设备识别、身体传感器；
- `MainActivity.onCreate` 开头判断 `needsSetup()` → 跳权限页并 `finish()`，完成后再进主界面。

### iOS
- `PermissionSetupView.swift`（新）：SwiftUI 版本，逐项显示状态 + 一键申请；
- `AppDelegate.PermissionSetupState` 记录 `permission_setup_done`；
- `RootView` 用 `.sheet` 在首启自动弹出，`interactiveDismissDisabled()` 不可下滑关闭。

### HarmonyOS
已有 `requestPermissionsFromUser` 分散调用（麦克风/蓝牙等），本轮未新增统一引导页，
**列为遗留**。

## 验证结果

```text
Android 1.5.469 / 502   assembleDebug + lintDebug BUILD SUCCESSFUL
                       APK SHA256 8AA26351F871463FE3AE4FD8950CA041BD4B68313A328CB82BC2CFA9C3D7EDA1
Harmony 1.2.58 / 1002058  BUILD SUCCESSFUL（1m29s）
                       HAP SHA256 A2E35932774C2433B2849852993F50DEF757A80BA1E081244872770348C943AA（13,730,475 B）

ISSUE_REGISTRY_GATE PASS (138 checks)
```

**真机/模拟器实测**：

```text
首装权限页：PASS
  topResumedActivity = .PermissionSetupActivity
  文案「先把权限配齐」；逐项显示「麦克风/相机/精确位置/大致位置/通知/蓝牙扫描/
  蓝牙连接/运动识别 已开启，设备识别/身体传感器 未开启」；「已开启 8 / 10」
  点「完成，进入应用」→ MainActivity
```

**后端 4 小时提醒数据链路实测**（容器内服务层直调，绕过过期 token）：

```text
造一条 active 且无 device_pwd 的设备 AA:BB:CC:DD:EE:FF
→ pending_password_device() 返回
  {'pending': True, 'device_id': '4a7b6fde-…', 'external_id': 'AA:BB:CC:DD:EE:FF',
   'name': '密码测试设备'}
→ 清理测试数据（DELETE 1），当前 active 设备 0 条
```

## 未完成：发布被语音门禁挡住

`publish_next.py --execute` 拒绝：

```text
拒绝发布：缺少语音门禁结果 voice_gate_pass.json（先运行 _scratch/release_gate_voice.py）
```

语音门禁需要有效登录态；当前 `_scratch/session.xml` 的 `token` 已过期，
`refresh_token` 也返回「无效的刷新令牌」。后端日志确认是 `401: 请先登录`，
**不是 TTS 故障**。

### 需要你操作

在手机上打开 App 重新登录一次，然后告诉我；我会：
1. 从真机取新 token（或你直接给我一个可用测试账号）；
2. 跑 `release_gate_voice.py` 拿到 `VOICE_GATE PASS`；
3. `publish_next.py --harmony-version 1.2.58 --harmony-code 1002058 --execute` 发布三端。

## 遗留

1. HarmonyOS 缺统一首装权限引导页（现为分散申请）；
2. iOS 未编译（Windows 无 Xcode）；
3. Android 4 小时提醒的「通知实际弹出」未端到端实测（模拟器 token 过期导致 API 401），
   后端 `pending=True` 与通知构建代码均已核对；换有效 token 后可复测。

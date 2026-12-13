# 权限页直达系统设置（2026-12-12）

用户反馈：权限页只在本程序内校验还不够，**必须能一键打开手机设置对应页面**才生效。

## 问题

原 `PermissionSetupActivity` 只调用 `ActivityCompat.requestPermissions()`。
一旦用户在系统弹窗点过「不再询问」，Android **不会再弹**，页面永远显示
「未开启」，用户也不知道该去哪开——权限实际配不齐。

## 修复（Android，已真机验证）

`PermissionSetupActivity.java` 重写：

| 能力 | 实现 |
|---|---|
| 每项未开启可点击 | 行 `row.setOnClickListener` → `Settings.ACTION_APPLICATION_DETAILS_SETTINGS` |
| 直达应用权限详情 | 「打开本应用系统权限设置」按钮 |
| 直达通知设置 | 「打开系统通知设置」→ `ACTION_APP_NOTIFICATION_SETTINGS`（API 26+） |
| 「不再询问」识别 | `shouldShowRequestPermissionRationale` + 本地 `asked:` 标记；全部被永久拒绝时直接引导去设置 |
| 返回自动刷新 | `onResume()` 重新 `renderState()` |

新增提示文案：
> 如果某项显示「未开启」且点「一键开启」没有弹窗，说明已被系统记住
> 「不再询问」，点该项可直接跳到系统设置里手动开启。

### 真机验证（R5CY92FPJMR / Android 16）

```text
启动 → topResumedActivity = .PermissionSetupActivity
页面显示：已开启 8 / 10，设备识别 / 身体传感器 = 未开启
新增按钮：打开本应用系统权限设置 / 打开系统通知设置

点「设备识别」行
  → topResumedActivity = com.android.settings/.applications.InstalledAppDetails  ✅

点「打开系统通知设置」
  → topResumedActivity = com.android.settings/.Settings$AppNotificationSettingsActivity  ✅
```

## HarmonyOS（已构建）

`Index.ets` 新增统一权限页 `permissionSetupView()`：

- 5 项状态（麦克风/相机/位置/通知/蓝牙），用
  `abilityAccessCtrl.checkAccessToken` + `notificationManager.isNotificationEnabled` 读取；
- 每项未开启可点击 → `startAbility` 打开
  `com.huawei.hmos.settings` 的 `application_info_entry`（带 `pushParams=包名`）；
- 「打开系统通知设置」→ `system_settings_notification`；
- 兜底文案「请打开 系统设置 → 应用 → 灵动康养云」。

## iOS（代码完成，未编译）

`PermissionSetupView.swift`：

- 每项未开启 `.onTapGesture` → `UIApplication.openSettingsURLString`；
- 新增「打开本应用系统设置」按钮；
- 提示文案同步更新。

## 三端一致性

| 能力 | Android | HarmonyOS | iOS |
|---|---|---|---|
| 应用内申请 | ✅ | ✅ | ✅ |
| 逐项直达系统设置 | ✅ | ✅ | ✅ |
| 通知设置直达 | ✅ | ✅ | ✅（同一设置页） |
| 返回自动刷新 | ✅ | ✅ | ✅ |

## 构建

```text
Android 1.5.471 / 504   assembleDebug + lintDebug SUCCESS
         APK SHA256 C3465D9BF4FCD6714FEEB99EECA7C1074CB8855596DE92ADF448FF2F4B14BA05
         已 adb install 到 R5CY92FPJMR
Harmony 1.2.59 / 1002059  BUILD SUCCESSFUL
```

## 遗留

- 鸿蒙权限页尚未接入登录后自动弹出（入口已就绪，`page='permissionSetup'`）；
- iOS 未编译（Windows 无 Xcode）。

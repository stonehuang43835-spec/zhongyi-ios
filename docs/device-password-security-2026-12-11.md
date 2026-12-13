# 设备连接密码强改（2026-12-11，P0 安全）

## 背景与结论

用户发现：**非本程序的 App 可以用出厂密码 `0000` 通过蓝牙连接已绑定本程序的穿戴设备。**
方案（已验证 SDK 支持）：首次绑定后强制用户设置 4 位新密码并写入设备固件，
之后只有持有新密码的客户端能连，其它 App 用 `0000` 会被设备拒绝。

**方案可行**，三端 SDK 都提供改密码接口：

| 端 | SDK 接口 |
|---|---|
| Android | `VPOperateManager.modifyDevicePwd(write, pwdListener, newPwd)`；状态 `EPwdStatus.SETTING_SUCCESS / SETTING_FAIL` |
| HarmonyOS | `VPBleSDK.getInstance().authService.setPassword({password, connectionConfirmation})`；`AuthAck.SET_SUCCESS` |
| iOS | `veepooSDKSynchronousPassword(with: SettingPasswordType, password:)`；`SynchronizationResultBlock` |

## 后端（已部署，health 200）

`service/device_service.py`：

- `get_device_password()` —— 返回密码、是否已设置、是否仍是出厂值；
- `set_device_password()` —— 校验 4 位数字、拒绝 `0000`，存 `device_meta.device_pwd` + `device_pwd_set_at`；
- `pending_password_device()` —— 查该成员是否还有「已绑定但未设密码」的设备（供登录后强制补设）。

`controller/device_controller.py` 新增：

```text
GET  /api/v1/devices/{device_id}/password         读取密码与设置状态
PUT  /api/v1/devices/{device_id}/password         保存新密码（固件已写入后调用）
GET  /api/v1/devices/password-pending?member_id=  是否有待设密码的设备
```

## Android（已构建，1.5.468 / 501）

| 文件 | 作用 |
|---|---|
| `DevicePwdStore.java`（新） | 按 MAC 缓存 4 位密码；`FACTORY_PWD="0000"`；`validate()` 拒绝非 4 位与 `0000` |
| `DevicePwdSetupActivity.java`（新） | 设置页；`modifyDevicePwd` 写固件 → 存本地 → `PUT /password` 同步后端；`force=true` 时拦截返回键 |
| `DevicePwdGuard.java`（新） | 进入 App 时查 `password-pending`，有未设密码设备就强制拉起设置页（60 秒节流） |
| `RingAutoSync.java` | 连接密码由 `"0000"` 改为 `DevicePwdStore.get(app, mac)` |
| `YuchengRingActivity.java` | 手动连接同样改用存储密码；日志不再打印密码；文案改「正在校验设备密码…」 |
| `MainActivity.onResume()` | 加 `DevicePwdGuard.check(this)` |
| `AndroidManifest.xml` | 注册 `DevicePwdSetupActivity`（exported=false） |

## HarmonyOS（已构建，1.2.57 / 1002057）

| 文件 | 作用 |
|---|---|
| `RingSdk.ets` | 新增 `setDevicePassword()`、`verifyDevicePassword()`，走 `authService` |
| `RingSync.ets` | `FACTORY_PWD`、`devicePassword()`、`devicePasswordConfigured()`、`saveDevicePassword()`、`validateDevicePassword()`、`pendingPasswordDevice()` |
| `Api.ets` | 新增 `devicePasswordPending()`、`saveDevicePassword()`、`devicePassword()` 及对应接口类型 |
| `Index.ets` | 新增 `devicePwdView()` 页面 + `promptDevicePassword()` + `submitDevicePwd()`；`ringConnect()` 成功后强制弹出；9 个 `@State` 字段；页面路由 `devicePwd` |

## iOS（代码已完成，未编译——Windows 无 Xcode）

| 文件 | 作用 |
|---|---|
| `DevicePasswordStore.swift`（新） | 按设备地址缓存密码，`validate()` 拒绝 `0000` |
| `DevicePwdSetupView.swift`（新） | SwiftUI 设置页，`setPassword` 写固件 + 同步后端，`force` 时禁止下滑关闭 |
| `VeepooWearableService.swift` | 连接后 `verifyPassword()`；新增 `verifyPassword()` / `setPassword()` |
| `WearableNativeView.swift` | 连接成功后 `!isConfigured` 则弹 sheet；3 个 `@State` |

## 设计要点

- **密码按设备 MAC/地址分别保存**，换设备不会串用；
- **本地 + 后端双存**：换机/重装可从 `device_meta.device_pwd` 恢复；
- **不可跳过**：设置页拦截返回；即便被强杀，`DevicePwdGuard`（安卓）下次进入会补设；
- **拒绝出厂值**：三端 `validate()` 都拒绝 `0000`，强制真正改密码；
- **兜底**：后端保存失败不回滚（设备已写入成功，只提示），避免用户卡死。

## 构建与门禁

```text
Android  1.5.468 / 501   assembleDebug + lintDebug BUILD SUCCESSFUL
         APK SHA256 F3712AEB776471389B4716BA3A4AD808B47A3C80ABDA15B8E413C66B33CA63C8
Harmony  1.2.57 / 1002057  BUILD SUCCESSFUL
         HAP SHA256 CEBEC8579E8258B0D88C3FC57DBCE16A6224301230B6D9580276D82F0B241655 (9,518,579 B)

ISSUE_REGISTRY_GATE PASS (138 checks)
GATE PASS（更新提示：A 不重弹 / B 弹一次 / C 关闭后不再弹）
VOICE_GATE  未通过 —— 测试会话 token 过期（后端日志 `[voice] TTS 失败: 401: 请先登录`），
            不是 TTS 服务故障；需要真机重新登录后再跑
```

## 未完成 / 待你操作

1. **语音门禁与发布**：模拟器注入的测试会话 token 已过期且无 refresh_token，
   `VOICE_GATE` 过不了；`publish_next.py` 会拦截发布。
   请在手机上重新登录一次，或提供可用的测试账号凭证，我再跑门禁并发布三端。
2. **iOS 未编译**（Windows 无 Xcode），需 Mac 构建验证。
3. **真机未验证改密码链路**：需要一台已绑定设备实测
   「设置新密码 → 设备重启 → 用新密码仍能连 → 用 0000 的其它 App 连不上」。

## 风险提示

- 改密码后**忘记密码需在设备上恢复出厂设置**（设置页已提示）；
- 部分老固件可能不支持 `modifyDevicePwd`，失败时会提示「设备拒绝了新密码」，
  此时设备仍是 `0000`，需要固件升级或换设备；
- 本功能依赖设备侧密码校验，若某型号固件忽略密码（永远接受），则无法防住，
  需实测确认。

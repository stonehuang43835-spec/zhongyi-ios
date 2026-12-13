# 发布记录 1.5.467 / Harmony 1.2.56（2026-12-11）

## 本次发布内容

| 端 | 版本 | 大小 | SHA256 |
|---|---|---|---|
| Android | 1.5.467 / 500 | 92,956,587 B | `D24E8C21D064025CB5662F7E3B680DADEF234E79D37A0E1FE8CCB2658300D697` |
| HarmonyOS | 1.2.56 / 1002056 | 9,514,182 B | `6B362558452292B0047BBBCFB64FB6F54F931EEF5217D5F66433AB77F7E77A52` |

线上清单：`https://tend.ldityun.com/downloads/app-version.json`
（APK/HAP HTTP 200，APK 文件头 `PK\x03\x04` 校验通过）

## 发布前代码审查发现并修掉 3 个漏洞

### 1) 后台静默同步绕过归属校验（Android，P0）

`RingAutoSync.syncInternal()` 只调 `RingSessionGuard.canSilentConnect()`
（校验本地绑定成员与 MAC 一致），**没有调用 `RingOwnershipGuard`**。

后果：另一台手机从云端恢复同一个绑定后，本地校验通过 → 静默连上别人正在用的设备。

修复：同步前强制 `RingOwnershipGuard.check()`，带 10 分钟通过的缓存
（`ring_ownership` prefs），异步校验加 `ownershipChecking` 防重入；
被拒时执行 `RingSessionGuard.onLogout()` 断开并清理。

### 2) 鸿蒙手动点测上报不做归属校验（P0）

`RingSync.uploadManual()` 没有 binding-status 检查，另一台手机可以把实测数据
写进别人账号。已补校验，`bound_to_other` / `bound_to_other_phone` 一律拒绝。

### 3) iOS 完全没有归属校验（P0）

`WearableSyncService.upload()` 只走 `ensureBackendDevice`，
iOS 能直接绕过「一设备一手机」规则。

修复：新增 `assertOwnership()`，上报前请求
`binding-status?external_id=&member_id=&install_id=`；新增
`WearableError.boundToOther(String)`；本机标识 `ios-<uuid>` 持久化。

### 4) 服务端兜底

`/devices/{id}/sync` 新增 `assert_device_bound_to_phone()`：
携带 `X-Install-Id` 且与设备归属不一致时返回 400。
不携带时放行（兼容旧版客户端，强制点在 binding-status/pair）。

## 顺带修掉的 lint 崩溃风险

`FirstCheckActivity` 注册 `FIRST_CHECK_RESULT` 广播时，低版本分支
`registerReceiver(bgReceiver, filter)` 缺少 flag，Android 14+ 会抛
`SecurityException`。已统一改为 `ContextCompat.registerReceiver(...,
RECEIVER_NOT_EXPORTED)`。`lintDebug` 由 FAILED 转为通过。

## 门禁结果

```text
ISSUE_REGISTRY_GATE PASS (138 checks)
GATE PASS（更新提示：A 场景不重弹、B 场景弹一次、C 场景关闭后不再弹）
VOICE_GATE PASS {"passed": true, "appVersion": "1.5.467",
                 "ttsStatus": 200, "asrStatus": 200,
                 "asrText": "你好，小安。", "silentStatus": 200, "wakeDetected": true}
VOICE_ROUTING PASS 11/11
lintDebug BUILD SUCCESSFUL
```

真机/模拟器验证环境：`emulator-5554`（真机 R5CY92FPJMR 本轮 USB 未连接）
语音路由 11 项全部通过：步数、昨晚睡眠、早餐查询、午睡、唤醒、记录、
活动时段、隐式活动、腹部症状、健康定义。

## 构建命令留档

```powershell
# Android
$env:JAVA_HOME='D:\tools\jdk17'; $env:ANDROID_HOME='D:\tools\android-sdk'
gradle assembleDebug lintDebug

# HarmonyOS（需 java 在 PATH，否则 PackageHap 报 spawn java ENOENT）
$env:JAVA_HOME='C:\Program Files\Huawei\DevEco Studio\jbr'
$env:PATH="C:\Program Files\Huawei\DevEco Studio\jbr\bin;" +
          "C:\Program Files\Huawei\DevEco Studio\tools\node;" + $env:PATH
$env:DEVECO_SDK_HOME='C:\Program Files\Huawei\DevEco Studio\sdk'
hvigorw --mode module -p product=default -p buildMode=release assembleHap --no-daemon
```

产物：`entry\build\default\outputs\default\entry-default-signed.hap`
→ 复制为 `hardware/harmonyos/release-keys/entry-default-release.hap`。

## 遗留

- 真机（R5CY92FPJMR）本轮未连接，Android 未做真机冒烟；模拟器已覆盖
  门禁与语音路由，但蓝牙相关（一设备一手机）在模拟器上无法验证，
  需真机复测三条路径：
  1. 安卓连 IZ18 → 写 `and-*`；
  2. 鸿蒙同账号连同一设备 → 应提示「该设备已经绑定其他用户」；
  3. 安卓解绑 → 鸿蒙可连。
- iOS 改动未编译（Windows 无 Xcode），仅代码级完成。

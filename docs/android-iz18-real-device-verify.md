# IZ18 真机联调报告：连接 + 密码校验（2026-11-26，最终 1.5.43）

> 真机：Samsung SM-S9280（Galaxy S24 Ultra），Android 16（SDK 36，build BP4A.251205.006.S9280ZCS6DZJ3）
> ADB serial：`R5CY92FPJMR`
> 设备：IZ18 智能戒指，广播名 `IZ18 · Veepoo`，实际地址 `EA:53:FE:52:50:28`
> 结论：**1.5.43 真机连接成功、密码校验成功、状态稳定不闪退**；1.5.40 的 `IncompatibleClassChangeError` 已彻底修复。

## 1. 问题与根因

1.5.40 点击 IZ18（或按 MAC 连接）后 App 立即闪退。真机 logcat 崩溃栈：

```text
java.lang.IncompatibleClassChangeError: Class com.veepoo.protocol.nordic.McuMgrOtaManager$vp_a
  implements non-interface class io.runtime.mcumgr.dfu.FirmwareUpgradeCallback
  at com.veepoo.protocol.VPOperateManager$vp_bd.onConnectStatusChanged(Unknown Source:26)
  ...
```

调用链：`VPOperateManager$vp_bd.onConnectStatusChanged` → `McuMgrOtaManager.init(Context, BluetoothDevice)` → `new McuMgrOtaManager$vp_a`。
Veepoo AAR 的 `vp_a` 是 `implements io.runtime.mcumgr.dfu.FirmwareUpgradeCallback`，而我们的兼容桩把它写成了 **class**，ART 链接时抛 `IncompatibleClassChangeError`。

## 2. 修复（1.5.41–1.5.43）

### 2.1 mcumgr 兼容桩（1.5.41，静态验收 PASS）

`hardware/android/app/src/main/java/io/runtime/mcumgr/` 下 13 个类型，按 vpprotocol AAR 字节码逐成员对齐：

| 类型 | 种类 | 关键成员 |
|---|---|---|
| `dfu.FirmwareUpgradeCallback` | **interface**（原写成 class，致命） | onUpgradeStarted(Controller)、onStateChanged(Object,Object)、onUpgradeFailed(Object,McuMgrException)、onUpgradeCanceled(Object)、onUpgradeCompleted()、onUploadProgressChanged(int,int,long) |
| `McuMgrTransport` | interface | 仅作为构造参数类型 |
| `ble.McuMgrBleTransport` | class | `<init>(Context,BluetoothDevice)`、release()、setInitialMtu(int)、requestConnPriority(int) |
| `dfu.mcuboot.FirmwareUpgradeManager` | class | `<init>(McuMgrTransport,FirmwareUpgradeCallback)`、setMode(Mode)、start(ImageSet,Settings) |
| `FirmwareUpgradeManager$Mode` | class | 静态字段 `CONFIRM_ONLY`（另有 TEST_ONLY/TEST_AND_CONFIRM，备用） |
| `FirmwareUpgradeManager$State` | class | 仅引用类型（checkcast/回调参数） |
| `FirmwareUpgradeManager$Settings` / `$Settings$Builder` | class | 4 个 setter + build() |
| `dfu.mcuboot.model.ImageSet` | class | `<init>()`、add(byte[])、add(TargetImage)、set(List) |
| `dfu.mcuboot.model.TargetImage` | class | `<init>(int,int,byte[])` |
| `dfu.suit.model.CacheImageSet` | class | `<init>()`、add(int,byte[])、getImages() |
| `exception.McuMgrException` | class extends Exception | toString() |

静态验收器：`python _scratch\sdk_analysis\verify_stub_apk.py <app-debug.apk>` → 13/13 类型、23/23 成员、link PASS。
备查报告：`_scratch/sdk_stub_report.md`。

### 2.2 扫描回调泄漏 / 状态覆盖 / 点错行（1.5.42→1.5.43）

- 每点一次「扫描」都会新起一个 ScanCallback，旧的不停：连接成功后残留回调继续 `addDevice`，把状态栏从「已连接」覆盖回「发现设备」。
  - 1.5.42：`startScan()`、`connectVeepoo()` 先 `stopStandardScan()` + `scanHandler.removeCallbacksAndMessages(null)` + `YCBTClient.stopScanBle()`。
- 1.5.42 试过「扫描中 IZ18 实时置顶」，真机实测出现点击错行：列表在点击瞬间又被新设备插入，点 IZ18 结果连到了别的 MAC（`46:98:1E:82:03:49`，notifyState=-1）。
  - 1.5.43：改为**扫描停止后一次性排序** `prioritizeRingButtons()`，扫描期间只追加、不重排。
- 状态栏首行原本显示资源号 `2131624519`（`R.string.yc_scan_hint` 直接和字符串拼接），已改 `getString(...)`。

## 3. 真机验证记录（1.5.43，versionCode 77）

APK：`hardware/android/app/build/outputs/apk/debug/app-debug.apk`，16,175,798 B，SHA-256 `2D58A5232D399918EDC54717DB3248630E66F3F720B1FCF0702DABF0CE5A4AE6`。

操作：App 启动 → 弹框「连接康养戒指」点「搜索并连接」→ 扫描停止后 IZ18 自动置顶 → 点击 `IZ18 · Veepoo -84dBm / EA:53:FE:52:50:28`。

logcat（tag `YuchengRing`）：

```text
16:41:10.116  prioritizeRingButtons moved 1 ring candidate(s) to top
16:41:14.947  Veepoo connect EA:53:FE:52:50:28
16:41:16.063  Veepoo connectState code=0 oad=false
16:41:16.632  Veepoo notifyState=0
16:41:16.633  Veepoo confirmDevicePwd start (pwd=0000)
16:41:16.671  Veepoo confirmDevicePwd write response=0
16:41:16.743  Veepoo onFunctionSupportDataChange received        （×6）
16:41:16.897  Veepoo pwd verified (onPwdDataChange):
              PwdData{mStatus=CHECK_AND_TIME_SUCCESS, 设备编号=8602,
              设备版本='00.12.00', 设备测试版本='00.12.00.11', ...}
```

- crash buffer 为空，进程 PID 21599 全程未变；
- UI 状态保持「玉成戒指已连接（Veepoo）」，无「发现设备」覆盖；
- 截屏：`docs/android-iz18-scan-1.5.43.png`（IZ18 置顶）、`docs/android-iz18-connected-1.5.43.png`（已连接）。

### 1.5.41 首轮验证（固定桩后、扫描 UI 修正前）

```text
16:37:29.954  Veepoo connect EA:53:FE:52:50:28
16:37:35.216  Veepoo connectState code=0 oad=false
16:37:35.798  Veepoo notifyState=0
16:37:35.799  Veepoo confirmDevicePwd start (pwd=0000)
16:37:36.111  Veepoo pwd verified: CHECK_AND_TIME_SUCCESS / 设备编号 8602 / 00.12.00
```

## 4. 复现命令

```powershell
$adb='D:\tools\android-sdk\platform-tools\adb.exe'
# 构建（JDK17 + Android SDK 34）
$env:JAVA_HOME='D:\tools\jdk17'; $env:ANDROID_HOME='D:\tools\android-sdk'
cd hardware\android; D:\tools\gradle-8.2.1\bin\gradle.bat assembleDebug --console=plain
# 安装 + 抓日志
& $adb -s R5CY92FPJMR install -r app\build\outputs\apk\debug\app-debug.apk
& $adb -s R5CY92FPJMR logcat -c; & $adb -s R5CY92FPJMR logcat -v threadtime > _scratch\iz18.log
# 只关心：YuchengRing / vepo-bluetooth / AndroidRuntime（crash 用 logcat -b crash）
```

## 5. 仍未做 / 下一步

1. **密码校验后的真实数据读取**：当前只更新状态，未读电量、心率/血氧/睡眠/步数等，也未上报 `/api/v1/devices/{id}/ingest`（厂商要求"等密码和初始化完成再读数据、避免并发指令"；本次已验证到可安全开始读数的时机 = `onPwdDataChange/CHECK_AND_TIME_SUCCESS` 之后）。
2. 断开/重连、后台保活、自动重连策略。
3. 连接成功后把设备绑定状态写回后端（DevicesActivity 的「已绑定」与蓝牙在线态区分）。
4. ECG/血压/血糖等高级指标需厂商确认字段与精度后再接入。

## 6. 2026-11-26 16:48 补充：连接状态可见性与 1.5.44

用户反馈「连接了吗，我没发现连接」。核查结论：16:41:16 确已真机连接并完成密码校验（见 §3），但
16:43:43 手机上手动点到了扫描列表里的未命名设备 `36:4D:26:D2:8E:97`，Veepoo 连接被切走并在
16:44:26 以 `connectState code=-1`（GATT 超时）失败，随后 App 退到桌面；同时旧版 App 只在戒指页
状态栏显示连接状态，其他页面/重开 App 后完全看不到，导致"看起来没连上"。

1.5.44 修复（真机验证通过）：

- 新增 `RingConnectionState`：会话内连接状态 + 跨进程记住上次设备 MAC/名称（SharedPreferences）。
- 「我的」页「玉成戒指」行新增 `tvRingStatus` 状态：已连接（绿）/ 未连接（灰）；删除「设备与数据同步」行原来
  写死的误导性「已连接」标签。
- 进入戒指页时若已配对则**自动重连上次设备**（不再必须重新扫描）；`onPwdDataChange` 成功即持久化状态。
- 点击无名标准 BLE 设备不再盲目走 Veepoo 连接（提示"该设备不是 IZ18 戒指，已跳过"），避免连错导致超时。
- 已配对后 `RingConnectPrompt` 不再反复弹「搜索并连接」。
- 断开按钮改为 `veepoo.disconnectWatch()` + `YCBTClient.disconnectBle()` 双清理，并清除状态。

真机验证（R5CY92FPJMR，1.5.44 / versionCode 78）：

```text
16:49:29.216 Veepoo connect EA:53:FE:52:50:28
16:49:30.982 connectState code=0 → 16:49:31.597 notifyState=0
16:49:31.598 confirmDevicePwd start → 16:49:31.905 pwd verified
            PwdData{mStatus=CHECK_AND_TIME_SUCCESS, 设备编号=8602, 版本=00.12.00}
「我的」页：玉成戒指 已连接
杀进程重开：不再弹连接引导框；进入「我的」显示 未连接；
进入「玉成戒指」页 → 自动重连上次 MAC → 8 秒内回到 已连接（密码校验再次通过）
```

截屏：`docs/android-iz18-profile-connected-1.5.44.png`、`docs/android-iz18-auto-reconnect-1.5.44.png`、
`docs/android-iz18-ring-connected-1.5.44.png`。

## 7. 2026-11-26 17:00 补充：密码校验后真实读数 + 后端绑定/上报（1.5.46）

在 1.5.44 连接+密码校验基础上，完成厂商要求的「等密码校验完成再读数、串行指令」闭环。

### 7.1 读取实现（Veepoo 官方 v2 Demo 的读取方式）

`RingReader` 严格串行执行，SDK 回调统一切主线程：

```text
readBattery(IBatteryDataListener)                       → 电量
readSportStep(ISportDataListener)                       → 步数/卡路里/距离
readSleepData(ISleepDataListener, day=0)                → 睡眠（分钟）
readOriginDataSingleDay(write, IOriginData3Listener,
                        whichDay=0, position=1, watchDay=3)
  ├─ onOriginFiveMinuteListDataChange(List<OriginData3>)  → 心率/血压/体温
  ├─ onOriginHalfHourDataChange(OriginHalfHourData)      → 半小时聚合心率/血压
  ├─ onOriginSpo2OriginListDataChange(List<Spo2hOriginData>) → 血氧
  ├─ onOriginHRVOriginListDataChange(List<HRVOriginData>)    → HRV
  └─ onReadOriginComplete()                              → 汇总上报
```

真机日志（1.5.46，17:00）：

```text
RingRead: battery=94
RingRead: sport steps=665 kcal=20.1 dis=0.473
RingRead: sleep complete minutes=-1 date=null
RingRead: origin progress day=0 date=2026-11-26 204/204
RingRead: origin five-minute list size=204
RingRead: origin half-hour hr=74 bp=117/84
RingRead: origin complete hr=74 bp=117/84 temp=-1.0 spo2=97 hrv=55
RingRead: ready metrics=4
RingSync: ingest ok status=ok inserted=4 duplicates=0 invalid=0
```

二次同步（幂等 + 累计型增量）：

```text
RingRead: origin complete hr=74 bp=117/84 ...
RingSync: ingest ok status=ok inserted=0 duplicates=4 invalid=0
```

### 7.2 后端绑定 + 上报

- 绑定：登录态 `POST /api/v1/devices`（member_id/name/platform=veepoo/device_model=IZ18/external_id=MAC）
  → `POST /api/v1/devices/pair`（pairing_code）换 `ingest_token`（仅一次）→ 持久化到 `ring_device` SharedPreferences。
- 上报：`POST /api/v1/devices/ingest`，header `X-Device-Token`，body `{metrics:[...],source:"app",data_type:"iz18"}`。
- 兜底：token 失效时用登录态 `POST /api/v1/devices/{id}/sync`（Bearer），无需重建设备。
- 累计型（steps/active_energy/distance）：后端按 sum 聚合，App 只上传当日增量（本地记录已上传基线），避免重复叠加；
  升级当天首次同步会把基线对齐到当前值（不重复上报历史累计）。
- 电量不在 metric_type 白名单（24 类）内，仅本地展示（后续可 PATCH /devices/{id} 的 device_meta）。

后端核验（生产 https://tend.ldityun.com，用户 8830ddb9…）：

```text
devices: 1 台 active，external_id=EA:53:FE:52:50:28，has_ingest_token=true
summary: metric_types = active_energy, blood_pressure, distance, heart_rate, hrv, spo2, steps
         steps_total=665（二次同步后未翻倍）
         heart_rate latest=74 bpm / blood_pressure 117/84 mmHg / spo2 97% / hrv 55ms
```

### 7.3 已知限制

- 睡眠：`onReadSleepComplete` 有回调但 `allSleepTime=-1`（戒指未形成睡眠记录/未过夜佩戴），待真实睡眠数据后验证。
- 体温：`OriginData3.getTemperature()` 返回 0，未取到；血压/血氧/HRV 正常。
- 压力/EDA/MET/体成分尚未读取（需确认设备能力位与对应 API）。
- 生产后端残留一点联调测试数据（`source='iz18_probe'` 的旧日期指标、demo 目标值），清理 SQL 见 `_scratch/backend_devices_api.md` §13。

截屏：`docs/android-iz18-sync-1.5.46.png`；核验记录：`_scratch/iz18_1546_verify.txt`。

## 8. 2026-11-26 17:10 补充：移动端 UI 统一（1.5.50–1.5.51）

- 玉成戒指页改版：卡片式布局（NativeUi）+ 状态卡/连接卡/健康数据卡/附近设备卡，与全站设计语言一致；
  扫描、手动连接、断开、自动重连、读数、同步逻辑全部保持不变（真机复测通过）。
- 首页信息架构：
  - 删除旧「今日状态」卡与「家庭」卡（与「我的」页重复），删除首页戒指入口（统一在 我的 → 玉成戒指）。
  - 「健康数据」卡作为 10 项常规指标的**唯一展示位**：心率/血压/血氧/HRV/体温/压力/睡眠/步数/卡路里/距离。
  - 健康分迁到独立「健康状态」页（综合健康分 + 维度 + AI 解读），不与首页指标重复。
- 截屏：`docs/android-iz18-ring-ui-1.5.50.png`、`docs/android-home-health-1.5.51.png`、
  `docs/android-home-metrics-1.5.51.png`、`docs/android-health-status-1.5.51.png`

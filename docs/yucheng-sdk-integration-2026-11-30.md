# 玉成 YC SDK 接入准备（2026-11-30，1.5.279/313 debug）

> 来源：`D:\DSH\zhongyi\玉成SDK`（`YC SDK文档.pdf`、`ycsdkresource-master.zip`）。
> 指环预计 2026-12-01 到；当前已完成程序侧接入，**硬件未到，YC 连接/读数尚未真机验证**。
> APK：`hardware/android/app/build/outputs/apk/debug/app-debug.apk`，SHA256 `3065DF4F…C9A3310`，仅 adb 安装，未发布。

## 1. 已加入的 SDK 文件

`hardware/android/app/libs/`：

| 文件 | 说明 |
|---|---|
| `ycbtsdk-release.aar` | 新版 YC SDK **4.0.5**（替换旧版） |
| `jl_bt_ota_V1.10.0_10932-release.aar` | 杰理 OTA，升级到 10932 |
| `jl_rcsp_V0.7.2_527-release.aar` | 杰理 RCSP（原有） |
| `JL_Watch_V1.13.1_11214-release.aar` | 杰理表盘（原有） |
| `BmpConvert_V1.6.0_10604-release.aar` | 图片转换（原有） |
| `rtk-core-1.2.1.jar` | 新增 |
| `rtk-dfu-3.3.8.jar` | 新增 |
| `rtk-bbpro-core-1.6.1.jar` | 新增 |

`hardware/android/app/src/main/jniLibs/<abi>/`：新增 `libEcgAnaly.so`、`libRtkAesJni.so`（arm64-v8a / armeabi-v7a / x86_64 / x86）。

## 2. 代码改动

- **API 适配**：新版 YC SDK 移除了 `YCBTClient.connectBle(String, ...)`；改为 `connectBleDevice(BluetoothDevice, ...)`。`YuchengRingActivity` 扫描时保存 `BluetoothDevice`，连接时使用新 API。
- **新增 `YuchengRingReader`**：
  - 顺序读 `Health_HistorySport / Sleep / Heart / Blood / All / Body_Data`；
  - 转成后端统一 metrics（steps/kcal/distance/sleep/heart_rate/blood_pressure/spo2/hrv/stress/temperature）；
  - 每个指标带 `source=yucheng`；有超时/去重/错误日志。
- **`YuchengRingActivity`**：
  - 新版 YC 设备连接成功 → 保存 MAC/显示名/`profileId=yucheng_ring` → 设置连接状态 → 调用 `YuchengRingReader` → `RingSyncManager.sync`；
  - 原有 Veepoo 设备（IZ18/C16）路径不变。
- **`WearableProfiles`**：新增内置 `yucheng_ring`（protocol=yucheng，戒指型，能力声明覆盖心率/血压/血氧/HRV/压力/体温/睡眠/步数/距离/ECG）。
- **`RingSyncManager`**：绑定/上报按 profile 协议写 `platform=yucheng`、`device_model=yucheng_ring`、`data_type=yucheng`；不再硬编码 veepoo。

## 3. 指环到手后的测试步骤

1. 安装 `app-debug.apk`（只 adb install -r）。
2. 手机蓝牙打开，关闭厂商 App 对戒指的占用；戒指离开充电盒。
3. App → 我的 → 智能穿戴设备 → 扫描智能穿戴设备。
4. 找到目标戒指（名称可能是 `YC...`/`Yucheng...`/或未命名），点击连接；等待“已连接：...（玉成 SDK）”。
5. 观察日志：
   ```powershell
   adb logcat -s YuchengRing YuchengRingRead RingSync
   ```
6. 点击“立即读取并同步”；如果提示“设备暂无历史数据”，先佩戴并让设备产生一次心率/步数记录，或等明天固件初始化后再试。
7. 检查首页/档案页是否出现新数据；如果失败，保留完整 logcat 与戒指广播名/MAC。

## 4. 已知未完成/待真机确认

- **硬件未到**：YC 连接、历史数据字段/单位、时间戳秒/毫秒、运动距离单位、睡眠总时长单位，全部未真机验证；当前按文档推断。
- **实时点测未接**：`appStartMeasurement` + `Real_UploadHeart/Blood/BloodOxygen` 已具备 API 基础，但未接 UI；当前先读历史数据。
- **自动同步未接**：`RingAutoSync` 仍是 Veepoo 路径；YC 戒指当前需手动连接/读取，后续可扩展。
- **后端 profile**：服务端尚未注册 `yucheng_ring`；客户端已传 `profile_id`，服务端会按 generic 兜底。是否需要在 `device_profiles.py` 加 profile，等真机确认型号后再定。
- **ECG/血脂/尿酸/血糖**：YC SDK 文档包含，但 App 现有页面/后端白名单未全接；先做核心指标，避免展示未验证值。
- 新版 SDK 替换后，原 Veepoo IZ18/C16 链接路径未改；但**未做真机回归**（当前没有可用 IZ18/C16 连接），明天需一并复测。


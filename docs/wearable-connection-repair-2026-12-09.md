# 穿戴设备 5 分钟连接巡检与主动重连（2026-12-09）

## 现象

用户反馈：App 经常提示“智能穿戴设备不在身边”，但手动进入戒指/设备页就会连接。
也就是：**数据还新鲜时，连接已经断了，自动同步被“5 分钟新鲜度”直接跳过**。

## 根因

### Android

`RingAutoSync.syncInternal()` 原顺序：

1. 检查 `lastSyncAt`，5 分钟内新鲜 → `return`；
2. 才检查 `RingConnectionState.isConnected()`。

结果：BLE 已断，但 `lastSync` 仍在 5 分钟内，自动同步直接跳过；用户进设备页触发页面连接才恢复。

K6 / 玉成 YC 分支同样先判断数据新鲜度，再判断连接状态。

### HarmonyOS

1. `RingAutoSync` 只在 App 回前台触发一次，没有 5 分钟周期巡检；
2. `hasBinding` 用 `RingSdk.currentMac()`，未连接时为空，自动同步直接判“无绑定”；
3. 断连时 `syncRingData()` 只提示“未连接”，不会主动重连。

## 修复

### Android

- **新鲜度只在“已连接”时生效**：
  - `connected && fresh` 才跳过；
  - `!connected` 时每 5 分钟（`MIN_INTERVAL_MS`）主动重连并读数，不再被新鲜度挡住。
- K6：断开时用已保存 MAC 调 `K6Session.connect()`，不再只读快照。
- 玉成 YC：先判断 `YCBTClient.connectState()`；已连且数据新鲜才跳过，未连则按 MAC `reconnectDevice`。
- 成功后仍发 `ACTION_RING_SYNCED`，首页/档案/健康状态/戒指页已有广播接收器刷新，UI 不再停留在“不在身边”。

### HarmonyOS

- 新增 `isConnected`/`reconnect` 钩子。
- `maybeAutoSync` 只有“已连接且数据新鲜”才跳过；断连先 `RingSdk.reconnect(mac)`（扫描 8 秒、按 MAC 匹配后连接），再读数上报。
- `RingSdk.reconnect(mac)` 新增。
- `RingAutoSync.startPeriodic()/stopPeriodic()`：前台每 5 分钟巡检；`Index.onPageShow` 启动，`aboutToDisappear` 停止。
- 记住最近 MAC（`AppStorage`），断连/重启后 `hasBinding` 不再依赖当前连接。

## 构建

- Android `assembleDebug` **BUILD SUCCESSFUL**（2026-12-09 07:49），APK 92,534,808 B，SHA256 `BE92AF62…43E6`。
- HarmonyOS `assembleHap` **BUILD SUCCESSFUL**（2026-12-09 07:52），HAP 13,197,885 B，SHA256 `1C824072…26AE`。

## R5CY92FPJMR 真机自动同步（2026-12-09 10:05）

- 真机已绑定 IZ18 `EA:53:FE:52:50:28`，电量 75%；
- `RingAutoSync` 自动同步成功：心率 83、血压 115/83、血氧 98%、HRV 65、压力 29、MET 1.0，睡眠 8.2h；
- 10:06、10:07 每 60s tick 显示 `skip: data fresh & connected`，说明自动同步链路正常；
- 未做“断连后 5 分钟内重连”测试（需要断蓝牙/移开戒指，未做）。

## 真机蓝牙关闭/恢复（R5CY92FPJMR）

- 10:08 关闭手机蓝牙，IZ18 断开；
- 10:09 恢复蓝牙；
- 10:11 `RingAutoSync` 在数据 5 分钟陈旧后读取：`battery write failed code=-1`，判定断连并退避 120s；
- 旧逻辑在 10:13 退避到期后仍因 `lastAttempt < 5min` 跳过；
- 已修正为“退避已到期就不再被 5 分钟最小间隔二次挡住”；
- 10:14 安装新 APK 后 `RingAutoSync` 读取成功：6 项指标（HR 83、BP 115/83、SpO2 98、HRV 65、压力 29、MET 6.3）。

## 验证边界

- 无实体 BLE 设备/真机；只完成代码 + 构建，未验证真实断连重连。
- Android emulator 无 BLE，不能验证。
- Harmony 未连接真机；`reconnect` 扫描/连接路径未运行验证。
- **iOS（2026-12-09 补）**：新增 `WearableAutoSync` 前台 5 分钟巡检；保存最近设备，断连时扫描并按 id/name 重连、读取快照；`WearableNativeView` 与自动同步共享同一 `WearableService`。**仍只在前台运行，iOS 后台 BLE/数据上传未实现；未编译。**
- **iOS 未覆盖**：当前 `WearableAutoSync` 只在前台每 5 分钟重连并读快照，未做后台 BLE，也没有把快照上报后端；需 macOS 编译与真机验证。
- 建议真机复测观察日志：
  - Android `RingAutoSync: connection lost ... proactive reconnect`
  - Harmony `[RingAutoSync] reconnect result=true`
  - 断连 5 分钟内首页设备状态应自动恢复，不需要进设备页。

## 相关文件

- `hardware/android/.../RingAutoSync.java`
- `hardware/harmonyos/.../services/RingAutoSync.ets`
- `hardware/harmonyos/.../services/RingSdk.ets`
- `hardware/harmonyos/.../pages/Index.ets`
- 问题登记：`WEAR-001`

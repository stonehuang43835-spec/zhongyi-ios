# 穿戴同步与 AI 栏目强制规则（Android 1.5.383）

日期：2026-12-02 · 版本：Android 1.5.383 / versionCode 417 · 仅模拟器 adb install，**未发布**

用户明确列为头等强制规则（“说了 10 次了”）：

1. 所有任何设备（穿戴）都必须 **5 分钟同步一次数据到前端**；
2. 所有设备数据必须 **10 分钟保存一次到数据表**；
3. 所有 AI 分析的栏目都必须 **每 2 小时、在边界前 1 分钟后台自动分析**，到点自动展示最新。

另纠正设备对象：黄磊一直戴 **IZ18**，不是 IZ18 没动；没动的是 **C16**。因此设备选择/同步必须以当前活跃设备为准，
不能拿旧 C16 的数据判断用户活动。

## 一、5 分钟同步到前端

| 入口 | 代码 | 行为 |
|---|---|---|
| 设备自动同步 | `RingAutoSync` `FRESH_MS=5min`、`MIN_INTERVAL_MS=5min` | IZ18/C16（Veepoo）与玉成 YC 共用一个 5 分钟门控；`HealthMonitorService` 每 60s tick 调 `maybeSync` |
| 前端内存缓存 | `WearableLatest.TTL_MS=5min` | 首页/指标兜底查询不再缓存 10 分钟 |
| 首页刷新 | `HomeFragment.FRONTEND_SYNC_MS=5min` | `loadHomeMetrics` 的 10 分钟门控改为 5 分钟；`pollTask` 每 5 分钟拉 `wearables/summary + metrics` |
| 页面进入 | `MainActivity.onResume` → `RingAutoSync.maybeSync`；档案/健康状态页 onResume 拉 summary | 打开页面即取最近设备数据 |
| 设备检查 | `HealthMonitorService.tick` 每 5 分钟（`tickCount==1||%5==0`）调 `RingDeviceRestore.maybeRestore` | 发现更活跃设备后切换并立即 `syncNow` |

## 二、10 分钟保存到数据表

- 前端 5 分钟刷新与数据表 10 分钟落库**解耦**：
  - `HomeFragment.saveHomeSnapshot`：每次成功刷新都更新 `LastKnownStore`（前端快照）；
    只有 `LocalDataDb.getLastFetchAt(memberId)` 距现在 ≥10 分钟才 `saveHealthSnapshot` 写表；
    日志 `HomeMetrics: db snapshot saved (10min window)` / `skipped`。
  - `DataPrefetcher.maybePersistEvery10Min`：每 10 分钟调用 `prefetch(..., force=true)`，
    **绕过** `MIN_RUN_MS=60s` 的 slot 预取节流，保证 10 分钟落库不被 slot 预取吞掉；
    `DataPrefetcher.save` 同样用 `getLastFetchAt` 做 10 分钟窗口判断，失败保留旧表。
- 日志验证：`DataPrefetch: prefetch start reason=10min-db force=true`。

## 三、AI 栏目 2 小时预取 + 到点展示

### 统一机制

- `AiSlotPrefetcher`：由 `HealthMonitorService` 每 60 秒检查；
  - 边界前 1 分钟（`LEAD_MS=60s`）预取**下一时段**：准则、AI 今日行动、首页问候、健康概览、健康概览 AI；
  - 刚跨过边界 90 秒内（`CATCH_UP_MS`）补预取**当前时段**，避免服务被系统延迟启动后整段没有快照；
  - 跨日 00–02 时段按 targetDate 自动用明天日期。
- `AiSlotCache`：记录每个栏目“快照属于哪个 slot/date”；页面用 `isCurrentSlot` 判断，
  当前时段已有预取就直接展示，不再用 10 分钟新鲜度重复触发 AI 分析。
- 页面读取：
  - `HomeFragment.loadDailyGuidance`：当前 slot 已有 `LocalDataDb` 快照直接渲染，不重复生成；
  - `HomeFragment.loadInterventionToday`：`AiSlotCache.KIND_INTERVENTION` 当前时段有效则跳过请求；
  - `HomeFragment.loadGreetingSubtitle`：问候 key 由“日期+hour”改为“日期+slot”，按时段读取；
  - `HealthStatusActivity.loadOverview/loadAi`：当前时段有效则直接展示预取，不再每次打开都 `?refresh=true`；
  - `CareFragment.loadHealthOverview/loadHealthOverviewAi`：同样按时段读取。
- 到点自动刷新：
  - 首页 `guidanceTicker` 每 15 秒检查 `GuidanceSlot.indexNow()`；跨边界时
    `loadInterventionToday` + `loadGreetingSubtitle` + `refreshGuidanceIfSlotChanged` 重新读预取快照；
  - 边界前 1 分钟页面不再现场请求（`nearSlotBoundary()`），避免覆盖后台预取。

### 模拟器验证日志

```
17:59:43 DataPrefetch: prefetch start reason=10min-db force=true
17:59:43 AiSlotPrefetch: prefetch start slot=9 date=2026-12-02 reason=auto-boundary
16:01:05 AiSlotPrefetch: prefetch start slot=8 date=2026-12-02 reason=catch-up
16:00:09 HomeSlot: AI slot changed -> 8, render prefetched cards
15:59:35 HomeMorning: near slot boundary, wait background prefetch
15:59:39 AIAction: near slot boundary, wait background prefetch
```

（模拟器登录态已失效，AI 接口返回 401；本次验证的是调度/时段切换链路，数据内容需真机登录后复测。）

## 四、设备选择（IZ18 / C16）

- `RingDeviceRestore.pickDevice` 不再取设备列表第一台，而是按
  `last_metric_at → last_sync_at → updated_at → created_at` 取最近活跃的物理设备。
- 本地已绑定时每 10 分钟核对一次（`DEVICE_CHECK_MS`）：
  - 最佳设备 `last_metric_at` 在 10 分钟内（`REMOTE_ACTIVE_MS`）；
  - 本地设备缺失或超过 30 分钟无新指标（`LOCAL_STALE_MS`）；
  - 且最佳比本地新至少 5 分钟（`ACTIVE_GAP_MS`）；
  - → `switchDevice`：断开旧连接、`saveBinding` 新设备、更新 profile/displayName/MAC、发广播并立即 `syncNow`。
- 限制：后端 `last_metric_at` 只反映“App 连接并上报过的设备”；如果第二台设备从未被 App 连接，
  后端无法知道它正在佩戴。这种情况需要用户在设备页手动切换/重新绑定一次，之后 5 分钟同步链路会跟随新设备。

## 五、限制与待真机复测

1. 模拟器登录态 401：只验证了 5 分钟调度、10 分钟 force 落库、2 小时边界/补预取、首页到点切换；
   **未验证真实数据落库内容、AI 生成内容、设备切换后的真实 BLE 读数**。
2. 未连接真机（adb devices 为空）；IZ18/C16/YC 的 5 分钟同步与久坐判定需真机 `RingAutoSync` /
   `pre-flight` 日志复测。
3. 健康状态/档案页目前是“打开/回前台时读当前时段预取”；如果页面一直停留到边界，需重新进入
   （首页已自动切换）。后续可加页面级 60s slot ticker。
4. 本轮仅模拟器 `adb install`，未执行发布脚本、未改线上清单。

## 六、复测命令

```powershell
$env:ADB_LIBUSB='1'; $adb='D:\tools\android-sdk\platform-tools\adb.exe'
# 10 分钟落库 / 5 分钟同步
& $adb logcat -d -s DataPrefetch:* HomeMetrics:* RingAutoSync:* HealthMonitor:*
# AI 2 小时边界
& $adb logcat -d -s AiSlotPrefetch:* HomeSlot:* AIAction:* HomeMorning:*
# 设备选择
& $adb logcat -d -s RingRestore:*
```

# 穿戴数据「5 分钟刷新」失效事故复盘与全端修复（2026-12-12）

## 一、结论先说：你的判断是对的，设备确实停了，界面在骗人

截图时间 **23:53**，显示「同步 更新于 19:06」「电量 81%」。
**后端实测证据**（生产库，真实成员 `b2919fb1…`）：

```
latest_at   = 2026-12-11T16:37:47
age_minutes = 402          ← 6 小时 42 分钟
fresh = false, stale = true
```

最后一笔数据写入是 **16:43:28**，之后**再也没有新数据**。
所以：
- 「19:06」不是这次刷新时间，而是最后一次**成功同步**的时间（之后再没成功过）；
- 「电量 81%」是 16:43 前读到的旧值，设备当时很可能已经没电/断开。

## 二、为什么强制规则没拦住（三个真实缺陷）

### 缺陷 1：`lastSyncAt` 只在成功时更新，失败完全无声

`RingDeviceStore.saveSyncResult()` 只在同步**成功**时写 `last_sync_at`。
同步失败只写 `Log.w`，不上报、不落库、界面无任何变化。
→ 于是「19:06」这个数字在失败 5 小时后仍然原样显示。

**首页其实每 5 分钟都在努力同步**（`pollTask` → `RingAutoSync.syncNow()`），
但每次都失败、每次都静默，用户看到的永远是最后一次成功的时间。

### 缺陷 2：电量只存数值，不存读取时间

`saveBattery(int)` 只写 `battery`，没有时间戳。
UI 无法分辨「刚读到的 81%」和「6 小时前的 81%」，一律当成当前电量。
这正是你怀疑的「显示 80% 但是假的」。

### 缺陷 3：三端口径不一致，且都不过期

| 端口 | 原实现 | 问题 |
|---|---|---|
| Android | `getString(home_chip_sync, updatedLabel(at))` | 旧时间照常显示，无过期态 |
| HarmonyOS | `homeUpdatedLabel` 同样只显示时间 | 无过期判定 |
| iOS | `timestamp()` 直接用 **`Date()`（当前时刻）** | **最严重**：永远显示"刚刚更新"，把失联彻底掩盖 |

## 三、本次修复（四端全部落地）

### Android

| 改动 | 说明 |
|---|---|
| `WearableFreshness` | 新增 `FRESH_MS=5min`、`STALE_ALERT_MS=30min`、`isFresh/isStale/ageMinutes` |
| `RingDeviceStore.saveBattery` | **新增 `battery_at` 时间戳**，可判断电量是否旧值 |
| `RingDeviceStore.saveSyncFailure` | 新增失败时间/原因记录 + `clearSyncFailure` |
| `RingAutoSync.fail()` | 失败时落库 + 广播 `ACTION_RING_SYNC_FAILED` |
| `HomeFragment.updateRingBattery` | 电量旧值标「数据较旧」橙色；**≤10% 直接显示"请尽快充电"** |
| `HomeFragment.renderWearableStaleBanner` | **新增过期横幅**：`⚠ 设备数据已 6 小时没有更新` + 「立即同步」按钮 |
| `HomeFragment` chips | 同步 chip 超过 30 分钟改为橙色「数据过期 6h42m」 |
| `WearableAlertNotifier`（新文件） | ≤10% 通知充电；>2h 无数据通知「检查是否没电/断开」；同步恢复自动清除 |
| `HealthMonitorService` | 每 60s 巡检调用 `WearableAlertNotifier.check()` |

### HarmonyOS

- 新增 `isWearableStale()` / `wearableAgeMinutes()`；
- 首页在更新时间下方追加橙色「数据过期 6h」；
- 新增 `hp_wearable_stale` 词条（10 语言）。

### iOS

- **修掉最严重的问题**：`timestamp()` 不再用 `Date()`，改用真实 `latest_at`；
- 超过 5 分钟显示「更新于 19:06 · 数据过期 6h」；
- 新增 `home.stale` 词条（10 语言）。

### 后端

- `metrics_summary` 新增 `data_freshness`：
  ```json
  {"latest_at": "...", "age_minutes": 402, "fresh": false, "stale": true}
  ```
- 三端可统一读该字段，避免各端口径漂移。

### 多语言

| 内容 | 语言数 |
|---|---|
| Android（过期 chip、低电量、电量较旧、过期横幅 4 条） | 11 |
| HarmonyOS `hp_wearable_stale` | 10 |
| iOS `home.stale` | 10 |

## 四、验证证据

1. **Android 编译通过**：`BUILD SUCCESSFUL`
2. **后端部署并通过只读测试**，实测返回：
   ```
   days=1 types=10 freshness={"latest_at": "2026-12-11T16:37:47",
                               "age_minutes": 402, "fresh": false, "stale": true}
   ```
3. **界面效果（逻辑推导，代码已就位）**：
   - 首页 chip：`数据过期 6h42m`（橙色）
   - 横幅：`⚠ 设备数据已 6 小时没有更新，请检查是否没电或未佩戴` + 「立即同步」
   - 电量：`电量 81% · 电量数据较旧，可能不是当前值`（橙色）
   - 若电量 ≤10%：`设备电量仅剩 8%，请尽快充电`（红色）

## 五、为什么「5 分钟强制刷新」之前看着没生效

代码层面规则是**在的**：
- `HomeFragment.pollTask` 每 **5 分钟** 触发 `RingAutoSync.syncNow()`；
- `RingAutoSync.FRESH_MS` / `MIN_INTERVAL_MS` = **5 分钟**；
- `DataPrefetcher.maybePersistEvery10Min` = **10 分钟落库**；
- `HealthMonitorService` **60 秒** tick 常驻。

**缺的不是频率，而是"失败可见性"**。5 分钟一次地在后台重试，但：
1. 失败不改变任何可见状态；
2. 没有失败时间，UI 无法表达"一直在失败"；
3. iOS 甚至用当前时刻冒充数据时间。

所以规则执行了，但用户看不到真相 —— 这是比"没执行"更危险的状态。

## 六、仍未完成 / 边界

- **Android 仅编译通过，未安装真机验证**；按 USB 调试规则不发布。
- **HarmonyOS 未编译**（本机无 DevEco 构建环境），仅代码改动，**运行时未验证**。
- **iOS 未编译**（Windows 无 Xcode），仅代码改动，**运行时未验证**。
- 设备本身为什么在 16:43 停止上报（没电 / 蓝牙断开 / 被其他手机占用）**尚未确认**，
  需要用户看设备屏幕电量或充电后再观察。
- `WearableAlertNotifier` 的 2 小时阈值是新加的，**未做真机长跑验证**。

## 七、建议用户现在做的

1. **给 IZ18/手环充电**，然后打开 App 首页点「立即同步」；
2. 若仍不更新，查看首页横幅下方会直接显示失败原因（如「连接智能穿戴设备失败」）；
3. 装新版 Android 包后，超过 5 分钟就会看到橙色「数据过期」提示，不会再被旧时间骗。

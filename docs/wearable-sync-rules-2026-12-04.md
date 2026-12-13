# 穿戴设备同步规则总表（跨会话梳理，2026-12-04，Android 1.5.433）

> 目的：把 Android / IZ18、C16、玉成 YC、CoolWear K6 的同步节奏、存储、睡眠语义和验收口径固定下来，避免再次出现“首页不更新 / 午睡丢失 / 5 分钟和 10 分钟节奏被说成丢了”的重复排查。

## 0. 数据口径（2026-12-12 起强制，WEAR-004）

> 事故：用户「步数是不对」，设备连续三轮回「只给我最后一条 14 步和 180 条记录」。
> 结论：数值不准多数不是采集问题，而是**取数口径**问题。详见 docs/wearable-metric-accuracy-2026-12-12.md。

- **设备口径按物理 MAC 合并**：device_service.resolve_device_scope() 把同一台设备历次绑定行（含 revoked）视为一个范围；
  不同 MAC 仍隔离。**禁止**再写「只取最新 active 设备」，否则解绑重绑后历史全丢（实测 38,272 → 1,940）。
- **累计型指标跨天播合计**：steps/active_energy/distance 是每日增量高频写入；
  跨天窗口必须 sum，单日才播最新值。**禁止**默认 latest 播步数。
- **按天一律用本地自然日**：DB 是 naive UTC，统一走 service/local_time.py（local_date_of / local_day_key）；
  days=N 窗口从**本地零点**起算（_local_day_window），不是滚动 N×24 小时。
- **查询必须 desc + 足量扫描**（ROW_SCAN_LIMIT=20000）；截断时响应带 window_total/truncated，回答要说明，
  不得把「最近 1 条」当成全量。
- 回归：python zhongyi-agentic/backend/tests/test_wearable_metric_accuracy.py（55 项）。

## 1. 两条时间规则，互不替代

| 规则 | 代码位置 | 行为 |
|---|---|---|
| 前端每 5 分钟更新 | `RingAutoSync.FRESH_MS=5min`、`MIN_INTERVAL_MS=5min`；`HomeFragment` 5 分钟轮询；`WearableLatest.TTL_MS=5min` | 首页数据新鲜度不超过 5 分钟；轮询时强制触发一次设备同步 |
| 数据表每 10 分钟落库 | `HomeFragment.DB_SAVE_MS=10min`、`DataPrefetcher.DB_SAVE_MS=10min`、`LocalDataDb.saveHealthSnapshot` | 落库与前端刷新解耦；10 分钟内已有快照时日志显示 `db snapshot skipped, 10min window remaining=...`，这是节流，不是丢失 |
| 后台巡检 | `HealthMonitorService.TICK_MS=60s` | 每 60 秒调度一次；自动同步本身仍受 5 分钟新鲜度门控 |

**关键结论：日志里 `db snapshot skipped` ≠ 没有保存；它表示 10 分钟窗口未到。只有 `db snapshot saved` 才是本轮实际写入。**

## 2. 2026-12-04 真机复盘的三个事实

### 2.1 5 分钟同步在跑，但 BLE 连接失败会被退避

2026-12-04 14:59–15:01 模拟器日志：

```text
HealthMonitor: tick #1 ... autoSyncRunning=false
RingAutoSync: silent connect mac=EA:53:FE:52:50:28
RingAutoSync: connectState code=-1
RingAutoSync: auto sync failed #1: 连接智能穿戴设备失败 code=-1 backoffMs=120000
```

- 5 分钟轮询/60 秒巡检都在执行；
- 连接 `code=-1` 时进入 2 分钟（连续 3 次后 5 分钟）退避；
- 这不是同步定时器丢失，而是 BLE 没连上（常见：戒指被另一台手机/App 占用、离手机远、蓝牙关闭）。
- 1.5.433 起首页 5 分钟轮询使用 `syncNow` 强制重试，退避期间也会再试一次；但物理连接失败仍无法产生新数据。

### 2.2 设备日期落后一天，午睡被记成昨天

真机睡眠读取日志（2026-12-04 15:06）：

```text
sleep attempt day=0 ... complete dataCallbacks=0
sleep data #1 dayParam=1 date=2026-12-03 allSleepTime=234 down=01:36 up=05:30
sleep data #2 dayParam=1 date=2026-12-03 allSleepTime=21  down=12:49 up=13:10
sleep resolved date=2026-12-03 minutes=21
```

解释：

- 手机是 12/4，IZ18 的 `day=0` 没返回记录；
- `day=1` 返回 12/3 的夜间 234 分钟 + 中午 21 分钟；
- 说明**设备内部日期比手机落后一天**，所以“今天午睡”被设备归档成 12/3；
- App 原样用 `12/3 13:10` 上报，后端最新 sleep 即为 12/3；
- 首页查询 `summary?days=1` 是 `now-24h`，到 12/4 15:00 后 12/3 13:10 已超出 24 小时，`summary` 不再返回 sleep，页面只能回退旧的 0.4h 或 `--`。

**根因不是“睡眠没读”，也不是“10 分钟数据表丢了”，而是设备日期错一天 + App 从未给设备校时。**

### 2.3 后端实际数据（黄磊 IZ18）

```text
devices: last_sync_at=2026-12-04T15:00:22  last_metric_at=2026-12-04T15:00:21
summary?days=1: sleep 无该类型（窗口外）
summary?days=2: sleep latest=0.4h, latest_at=2026-12-03T05:10:00Z（本地 12/3 13:10）
```

这组数据同时证明：

- 设备/后端同步不是完全没跑；
- 最新睡眠确实落在昨天；
- `days=1` 摘要窗口会把超过 24 小时的睡眠剔除。

## 3. 1.5.433 的代码修复

1. `RingAutoSync.syncDeviceTime()`：密码校验成功后把手机年月日时分秒写入设备，再延迟 350ms 读取；手动玉成/Veepoo 连接页也调用同一方法。
2. `RingReader.pickSleep()`：先按 `sleepDate` 新旧选择，同日期再按醒来时间；避免“今天的段醒来时间不可解析”被昨天可解析的段覆盖。
3. `RingReader.sleepMeasuredAt(data,dateKey)`：醒来时间不可解析时，用“睡眠日期 + 醒来时分”兜底，不再退化成当天 00:00。
4. `HomeFragment` 5 分钟轮询改为 `RingAutoSync.syncNow()`，强制触发同步（`running`/页面可见/BLE 互斥保护仍保留）。
5. 保留 10 分钟 `LocalDataDb` 节流，不把“落库窗口未到”误改成每 5 分钟写表。

## 4. 睡眠语义（所有设备统一）

- `readSleepDataSingleDay(write, listener, day, watchDataDay)`：day=0 今天、1 昨天、2 前天；IZ18 `watchDataDay=3`；三天都读。
- 单天可能返回多段（夜间 + 午睡），不能“读到一段就停”。
- 选择顺序：**日期新 → 醒来时间新 → 同时间时长更长**。
- 上报 `start_at`：优先“睡眠日期 + 醒来时间”；不可解析时用睡眠日期 00:00，并打日志。
- 午睡/夜间标签由 `SleepInsight` 按本地时间判断：11:00–17:59 午睡，18:00 后小睡，05:00–10:59 昨夜。
- 绑定当天：绑定前夜/绑定前历史睡眠不展示、不上报。
- 不把 `allSleepTime<=0` 当 0 小时上报。
- **设备日期错一天不是靠删数据修**：先校时，再重新读取；历史已写错的记录不伪造改期。

## 5. 首页回退链

1. `LocalDataDb` 最近 10 分钟快照；
2. `/members/{id}/wearables/summary?days=1&refresh=true`；
3. 缺失指标用 `WearableLatest` 拉 `/wearables/metrics?days=7&limit=10`；
4. 仍无数据才显示 `--`。

注意：summary `days=1` 的睡眠窗口只有 24 小时，超过后必须依赖 `WearableLatest` 才能显示旧睡眠；本轮设备日期修正后，新的午睡会落在窗口内。

## 6. 验收/排查命令

```powershell
adb logcat -d | findstr "RingAutoSync HealthMonitor DataPrefetch HomeMetrics WearableLatest"
```

重点看：

- `RingAutoSync: syncInternal force=... running=...`
- `sync: skip: data fresh` / `skip: backoff` / `auto sync failed ... code=-1`
- `sleep attempt ... day=0/1/2`
- `sleep data #... date=... allSleepTime=... up=...`
- `sleep resolved date=... minutes=...`
- `db snapshot saved reason=...` / `db snapshot skipped ... remaining=`
- `WearableLatest: hit sleep ... at=...`

后端只读核对：

```text
GET /api/v1/members/{member_id}/wearables/summary?days=1
GET /api/v1/members/{member_id}/wearables/summary?days=2
GET /api/v1/members/{member_id}/wearables/metrics?metric_type=sleep&days=7
GET /api/v1/devices?status=active
```

## 7. 发布

- Android **1.5.433 / 467**
- SHA256 `AA8436EC46769750D61BCD185A9E7B9871B15FD1F730F3122C1F5C8A94709BC2`
- 下载：https://tend.ldityun.com/downloads/lingdong-kangyang-1.5.433.apk
- 线上 HEAD 200；语音门禁 PASS。
- **未完成真机复测**：本机 adb 当前只有 emulator-5554，无法验证 IZ18 校时后的真实睡眠归档；升级后需在戒指页重新连接一次并等 5 分钟，检查上述日志。

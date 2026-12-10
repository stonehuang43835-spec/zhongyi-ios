# IZ18 睡眠记录为空：真机取证 + 修复报告（task-3 / 1.5.171）

> 真机 R5CY92FPJMR（SM-S9280 / Android 16），戒指 IZ18 `EA:53:FE:52:50:28`，密码 0000。
> 现网取证版本 1.5.170 / versionCode 204；修复版本 1.5.171 / 205（APK 已构建）。
> 本文档为内部分析报告：不含 token/密码/用户身份信息；后端数据仅记录指标口径与时间。

## 1. 结论（先看这个）

「睡眠记录为空」不是单点 bug，而是 **3 个问题叠加**；真机证据已把链路钉死：

1. **只读第一个非空 day**：`readSleepDataSingleDay` 只请求 day=1；1.5.170 真机 day=1 返回的是
   11-27 12:49–13:14 的 **25 分钟午睡**（`sleep day=1 complete minutes=25 date=2026-11-27`），
   昨夜整夜睡眠（若设备记在 day=0）永远不会被读取。旧逻辑"有数据就停"。
2. **睡眠 start_at 口径错**：旧代码用"当天 00:00"，不随睡眠日期走 →
   后端 `dedupe_key` 每天变化（同夜 7.6h/7.4h 出现两条），且该时间落在 `summary?days=1` 的
   `now-24h` 窗口之外 → 首页睡眠卡显示 `--`。
3. **本地 duplicate 判定**：`last_sleep_date=2026-11-27` + `last_sleep_minutes=25` 让今天每次同步都
   `sleep duplicate skipped`，睡眠 metric 根本没进 ingest（`ingest inserted=1 duplicates=5` 里的新增不是睡眠）。

修复后需真机验证 `summary?days=1` 能返回 sleep（见 §6）。

## 2. 真机证据链

### 2.1 App 日志（1.5.170 旧 tag `RingRead`，06:46 现场）

```text
06:46:12 Veepoo connect EA:53:FE:52:50:28
06:46:13 connectState code=0 → notifyState=0
06:46:14 confirmDevicePwd write response=0 → pwd verified CHECK_AND_TIME_SUCCESS（功能位回调 ×5）
06:46:15 readAndSync start → battery=83 → sport steps=132
06:46:16 vepo onWrite action=read_battery_sleep value=E0,01        ← 只请求 day=1
06:46:16 vepo onNotify E0,14,02,01,... → E0,13,... → … → E0,00    ← 设备返回 21 帧（有数据）
06:46:16 RingRead: sleep day=1 complete minutes=25 date=2026-11-27 ← 只解析出 25 分钟午睡
06:46:17 RingRead: sleep duplicate skipped date=2026-11-27 minutes=25
06:46:17 RingRead: ready metrics=6 summary=… 睡眠 0.4h（深睡 -- / 浅睡 0h 25m）…
06:46:17 RingSync: ingest ok status=ok inserted=1 duplicates=5 invalid=0
06:46:59 / 06:47:31 / 06:48:31 静默同步重复同一结果（HealthMonitorService 每 60s tick）
```

设备 prefs：`last_sleep_date=2026-11-27`、`last_sleep_minutes=25`、
`sleep_structure={"total":25,"deep":0,"light":25,"wake":0,"down":"12:49","up":"13:14"}`。

### 2.2 厂商原始包解析（反编译核对）

- 请求：`{0xE0, (byte)day}`（`vp_cl.vp_a(int)` 构造；`watchDataDay` 不下发）。
- 响应：`{0xE0, 包序号递减, 0x02, day, …}`，序号到 0 表示一帧结束 →
  与 `vp_cl.vp_b(byte[])` 的完成条件一致。
- 单天读取结束**一定**回调 `onReadSleepComplete()`（即使该天无记录）→ "complete" ≠ 有数据。
- 解析器由 `VpSpGetUtil.isSupportPreciseSleep()` 选择（普通 `parse.sleep.vp_b` / 精准 `parse.sleep.vp_c`），
  该标志来自设备能力 `FunctionDeviceSupportData.getPrecisionSleep()`。

### 2.3 后端只读证据（口径记录，不含账号/token）

- `summary?days=7`：sleep 历史 3 条 —— 11-26T16:00Z（=11-27 00:00 +08）7.6h、7.4h，以及 0.4h
  （`value_text=深睡 -- / 浅睡 0h 25m`）。两条 7.x h 说明**设备此前确实记录过整夜睡眠**。
- `summary?days=1` 窗口 = now-24h，0.4h 那条 `start_at` 是旧的"当天 00:00"口径 → 落在窗口外 → 首页 `--`。
- 今天同步因本地 duplicate 判定，睡眠 metric 未进入 ingest → 后端停在旧数据。

## 3. 根因候选矩阵（最终版）

| 优先级 | 候选 | 状态 | 证据/判据 |
|---|---|---|---|
| **P1（已确认，本次修复）** | day 归属错 + "第一个非空 day 就停"：day=1 是昨天午睡，昨夜睡眠在 day=0 时永远读不到 | 已修：三天全读 + 挑 up 最新 | `E0,01` + `sleep day=1 complete minutes=25 date=2026-11-27`；后端 7.x h 历史证明设备能记整夜 |
| **P5（已确认，本次修复）** | `start_at` 用当天 00:00：后端 dedupe_key 每天变、`summary?days=1` 窗口外 | 已修：start_at=醒来时间（36h 内可信） | 后端 0.4h 条 start_at=11-27T00:00+08；同夜出现 7.6/7.4 两条 |
| **P5（已确认，间接修复）** | 本地 duplicate（同日期 ±15min）把午睡当成已报，睡眠 metric 未进 ingest | 选段/日期变化后可上报 | `sleep duplicate skipped date=2026-11-27 minutes=25` + `inserted=1 duplicates=5` |
| P0 | 设备没记昨夜（未佩戴/未生成） | 待真机复测排除 | 06:46 当天 origin 5 分钟包全夜 `hr=0`（未佩戴迹象）；但后端有 7.x h 整夜历史 → 更可能是 day 归属，需 1.5.171 三天日志确认 |
| P2 | SDK 解析器丢弃/字段口径 | 低风险，保留日志 | day=1 能解析出 25min 午睡 → 解析链路通 |
| P3 | 并发/重入踩 SDK 单例状态 | 已加单会话守卫 + 日志 | 06:46 页面读数与 06:47 auto sync 先后执行；`ignored complete` 等新日志可验证 |
| P4 | 指令写入失败/设备忙 | 已加 write code 日志 | 取证期间 `write response=0` 全成功 |
| P6 | 读取时机过早 | 已加三天全读 + 时间线日志 | 需早晚各抓一次对比 |

## 4. 修复摘要（1.5.171）

`hardware/android/app/src/main/java/com/lingdong/kangyang/voice/RingReader.java`

| 改动 | 说明 | 风险 |
|---|---|---|
| `SLEEP_DAYS {1,0,2}` → `{0,1,2}` + 三天全读 | day=0（今天，昨夜睡眠通常归属日）优先，且不再"有数据就停" | 低：每次多 2 次单天读，单次 ~0.2–2s，实测 day=1 读完整帧约 0.25s |
| 新增 `pickSleep()`：按 `SleepData.getSleepUp()`（醒来时间）挑最新段；同时间取更长；设备时间不可信时退化"保留第一条" | 昨天午睡(up 13:14) vs 今晨整夜(up≈06:xx) → 选整夜 | 低：纯选择逻辑，不伪造/不插值 |
| 睡眠 metric `start_at = 醒来时间`（`sleepMeasuredAt`，年份≥2020 且与手机差≤36h 才用，否则回退当天 00:00 并打日志） | 后端 dedupe_key 稳定 + 落在 summary 24h 窗口内 | **待真机确认**：`summary?days=1` 是否返回 sleep；同一夜是否不再重复插入 |
| 单会话守卫 `SESSION_ACTIVE`（200s 兜底释放）+ `session#N start/finish reason` + `caller=类#方法` | 防两个读数会话踩坏 SDK 单例睡眠读状态 | 低：并发时第二个会话立即失败（复用既有文案"上一次同步尚未完成…"） |
| 每条指令 `<op> write ok/failed code=`、`elapsedMs`；睡眠回调计数/原始字段/`upEpochMs`；`ready metrics types=` | 3 分钟内定位 P0/P1/P2/P3/P4/P5 | 仅日志，业务行为不变 |

`hardware/android/app/src/main/java/com/lingdong/kangyang/voice/RingAutoSync.java`
- 让路原因 `skip: busy running/pageVisible/bpMeasuring/hasContext`；
- `pwd状态变化 event=onPwdDataChange status=<EPwdStatus> deviceVersion=`（只加日志，不改判定）；
- `read start mac=`、`read ready metrics=N types=… readMs=`、`read error afterMs=`、`broadcast ACTION_RING_SYNCED`。

> 未改：`YuchengRingActivity`（超出本任务写权限；其 `onPwdDataChange` 未校验 `PwdData.mStatus`，
> 是否需要去重需真机日志确认），未改 build.gradle/res/后端。

## 5. 日志增强点（真机复测时按这些行判读）

| 日志 | 用途 |
|---|---|
| `session#N start … preciseSleep= watchDataDay= caps= caller=` | 会话来源/解析器标志/设备能力 |
| `sleep attempt i/3 day=D …` / `sleep packet #n` | 三天是否都读了、设备是否回包 |
| `sleep data #n dayParam date type allSleepTime deep light wake quality down up upEpochMs lineLen` | 每天原始记录（判定 day 归属的核心） |
| `sleep segment picked/skipped` / `sleep resolved segments=…` | 最终选了哪一段 |
| `sleep metric startAt=… source=sleepUp/todayStart` | 上报时间口径 |
| `session#N ready metrics=N types=…` | sleep 是否进入上报数组 |
| `session rejected/stale`、`write failed code=`、`ignored complete` | 并发/写入/时序证据 |

## 6. 真机复测步骤（1.5.171）

```powershell
$adb='D:\tools\android-sdk\platform-tools\adb.exe'
& $adb -s R5CY92FPJMR install -r hardware\android\app\build\outputs\apk\debug\app-debug.apk
powershell -NoProfile -ExecutionPolicy Bypass -File _scratch\ring_sleep\capture_ring_log.ps1 -DurationSec 240
# 手机：我的→玉成戒指→连接 IZ18→密码 0000→等 3~5s→点同步；可再点一次复测
python _scratch\ring_sleep\analyze_ring_sleep.py _scratch\ring_sleep\out\<日志>.log
```

判据：
1. `sleep data #` 应出现 day=0、1、2 的记录（至少 day=0/1）；若 day=0 有 6–8h 且 `up`≈今晨 → **P1 成立，修复生效**。
2. `sleep resolved segments=… minutes≈整夜`；`sleep metric startAt=… source=sleepUp`（不是 todayStart）。
3. 上报后 `ready types` 含 sleep 且 `ingest inserted≥1`（不再是 duplicate）。
4. 后端 `summary?days=1` 应返回 sleep（不再 `--`）。
5. 若三天都只有午睡/空 → 设备侧没记整夜（P0），记录结论，不伪造数据。

## 7. 遗留/需决策

1. 后端历史 sleep 3 条（旧的当天 00:00 口径、同夜 7.6/7.4 重复）是否清理/迁移 → 需产品决策。
2. `summary?days=1` 的窗口语义（now-24h）对"昨夜睡眠"是否足够 → 需后端评估。
3. `YuchengRingActivity.onPwdDataChange` 中间态多次回调的日志与去重 → 需授权另改或真机日志确认。
4. `HealthMonitorService` 每 60s tick + `RingAutoSync` 让路条件在读数进行中是否足够（本次会话守卫已兜底）。

## 8. 1.5.171 真机复测状态（2026-11-28 06:50–06:59）

| 项 | 结果 |
|---|---|
| APK | `app-debug.apk`，SHA256=`9CCEDF375199CD2753F912EDAC24736AF31521B74F8707AD0E1D0457B32FC2D1`，18,366,223 B |
| 安装/版本 | `install -r` 成功；`dumpsys package` = versionCode 205 / versionName 1.5.171；App「关于」显示 v1.5.171；无 crash |
| 新日志生效 | 已见 `RingAutoSync: skip: busy running=… pageVisible=… bpMeasuring=…`（本轮新增行） |
| 戒指连接 | **失败**：`Veepoo connect EA:53:FE:52:50:28` → `onConnectionStateChange status = 147, newState = 0` → `connectState code=-1` |
| 扫描 | 主动扫描 10+ 轮（06:56:57–06:59:00）均无 `IZ18 · Veepoo` 广播；附近可见 SUN/CSS R16/HUAWEI WATCH D2/未命名标准 BLE/AFU/midea |
| 已尝试 | 蓝牙关开一次、重装+重启 App、Veepoo 扫描 + 标准 BLE 扫描、页面自动重连 |
| 结论 | 物理戒指不可达（在充电盒/超距/电量耗尽/被其他中心占用），**睡眠 day=0 假设与 summary 恢复尚无法真机确认**；需现场取出戒指贴近手机后重跑 §6 |

## 9. ✅ 1.5.171 真机验证结果（2026-11-28 07:48，戒指就位后首次启动自动同步）

最终 APK：18,968,475 B / SHA256 `DCBE6365BAC81E92B92DC70426F6FB0DF3C339CE9EDB6CAB57867C789F56F961`；
安装后 versionCode 205 / versionName 1.5.171，无 crash。一次自动同步即完成取证（无需手动点同步）。

### 9.1 day=0/1/2 原始值（`sleep data #` 日志）

| day | date | type | allSleepTime | deep | light | wake | quality | down | up |
|---|---|---|---|---|---|---|---|---|---|
| **0** | 2026-11-28 | SleepPrecisionData | **328 min** | 90 | 162 | 0 | 3 | 00:08 | **05:36** |
| 1 | 2026-11-27 | SleepPrecisionData | 443 min | 75 | 278 | 1 | 2 | 22:58 | 06:21 |
| 1 | 2026-11-27 | SleepPrecisionData | 25 min | 0 | 25 | 0 | 3 | 12:49 | 13:14 |
| 2 | — | — | 无记录 | | | | | | |

**新发现**：day=1 同一天有两段（443min 整夜 + 25min 午睡）。旧代码用 `d >= sleepDate` 判断，
后到的 25min 午睡会覆盖 443min 整夜 → 旧版稳定只能拿到"25 分钟午睡"，不仅 day 选错，段也选错。
本版 `pickSleep()` 按醒来时间（05:36 今晨 > 06:21 昨天 > 13:14 昨天午休）正确选中 day=0 的 328min。

### 9.2 选段 / startAt / 上报

```text
session#1 sleep segment picked dayParam=0 date=2026-11-28 minutes=328 down=00:08 up=05:36
sleep segment skipped (older) dayParam=1 ... minutes=443 up=06:21
sleep segment skipped (older) dayParam=1 ... minutes=25  up=13:14
sleep resolved segments=3 date=2026-11-28 minutes=328 deep=90 light=162 wake=0 quality=3 down=00:08 up=05:36
sleep metric startAt=2026-11-28T05:36:00+08:00 source=sleepUp date=2026-11-28 minutes=328
ready metrics=10 types=steps,active_energy,distance,sleep,heart_rate,blood_pressure,spo2,hrv,stress,met
RingSync: ingest ok status=ok inserted=10 duplicates=0 invalid=0
```

- `preciseSleep=1`（精准睡眠解析器）、`watchDay=3`，与设备能力位一致。
- 首页「健康数据」卡恢复显示 **睡眠 5h 30m（昨夜）**，`更新于 07:48`；戒指页「后台同步完成 · 更新于 07:48」。

### 9.3 判定

- **P1 成立**：day 归属 + 首个非空 day 就停 + 同天多段被后段覆盖；修复后正确取到整夜睡眠。
- **P5 成立且已修**：`start_at` 改为醒来时间；本次 `inserted=10 duplicates=0`，睡眠成功入库（不再是 duplicate 挡住）。
- **P0 排除**：设备确实记录了整夜睡眠，此前是 App 读错 day/段，不是设备没数据。

### 9.4 证据文件

- 日志：`out/ring_sleep_R5CY92FPJMR_20261128_0748*.log`（240s 窗口，含 vepo `read_battery_sleep` 原始包）
- 截图：`out/ui_20_ring_retry.png`、`out/ui_21_home_sleep_card.png`、`out/ui_22_home_sleep_card.png`
- 小遗留：`caller=VMStack#getThreadStackTrace` 说明 `callerTag()` 跳帧漏了 `jdk.internal.vm.*`（仅日志可读性，待下版顺手修）

## 10. 旧版「day=1 同天两段被后段覆盖」缺陷（新证据 + 代码位置）

1.5.171 新日志证实在**同一天 day=1** 上返回了两段睡眠：

```text
sleep data #2 dayParam=1 date=2026-11-27 type=SleepPrecisionData allSleepTime=443 deep=75  light=278 wakeCount=1 quality=2 down=22:58 up=06:21
sleep data #3 dayParam=1 date=2026-11-27 type=SleepPrecisionData allSleepTime=25  deep=0   light=25  wakeCount=0 quality=3 down=12:49 up=13:14
```

1.5.170 旧版 `RingReader.onSleepDataChange`（本次已被 `pickSleep()` 取代）的取值逻辑是：

```java
String d = data.getDate() != null ? data.getDate() : date;
if (sleepDate == null || (d != null && d.compareTo(sleepDate) >= 0)) {
    sleepDate = d; sleepMinutes = minutes; deepSleepMinutes = data.getDeepSleepTime(); ...
}
```

两段 `date` 都是 `2026-11-27` → `compareTo == 0 >= 0` 恒真 → **后回调的 25min 午睡覆盖先到的 443min 整夜**，
再加外层"day=1 有数据就 `readOriginToday` 不读 day=0"，旧版每次稳定只上报 25 分钟午睡（现场日志
`sleep day=1 complete minutes=25 date=2026-11-27` + `sleep duplicate skipped ... minutes=25`）。
→ 旧版不是"读不到睡眠"，而是"读到了但选错了天、又被同天后段覆盖"，所以后端只剩 0.4h 那一条。

现版修复：`SLEEP_DAYS={0,1,2}` 三天全读（RingReader.java:186、`trySleepRead()` :282），
`pickSleep()`（RingReader.java:400）按 `SleepData.getSleepUp()` 的 epoch（`upEpochMs()` :957）取最新，
同时间才比时长；设备时间不可信时退化为"保留第一条"。

## 11. 发布后待办

1. **未佩戴夜的表现**：某晚未佩戴 → 设备三天都可能无睡眠记录。预期：`sleep all day offsets empty`，
   不上报 sleep、不把旧睡眠按新日期重复上报；一次读数会多花 2 次单天读（实测单天约 0.1–0.4s，可接受）。
   需真机在"未佩戴夜后的早晨"验证：首页不显示旧睡眠、不误报。
2. **其他机型 / 其他 Veepoo 戒指**：`pickSleep()` 的假设是"醒来时间最新 = 最近一次睡眠"。
   其他机型若存在"跨天午睡晚于夜间睡眠""设备时间整体偏移 >36h"等情况，需要抽 1 台设备验证：
   正常应仍选整夜；时间不可信时应退化为第一条并打 `sleep measuredAt suspicious` / `upEpochMs=-9223…` 日志。
3. **逐日进度差异**：个别设备单天返回包数较多（本次 day=1 有 33 包），三天全读实测总耗时 < 1.5s，
   若后续机型明显更慢，可评估"先读 day=0，命中整夜(>3h)则跳过 1/2"的短路优化（需再验证不会漏）。
4. **后端历史 sleep 3 条**（旧 start_at=当天 00:00、同夜 7.6h/7.4h 重复）是否清理/迁移，需产品决策；
   `summary?days=1` 窗口语义（now-24h）是否满足"昨夜睡眠"定义，需后端评估。

## 12. 已知小问题（不重建当前发布包，下一版顺手修）

1. `RingReader.callerTag()` 跳帧漏了 `jdk.internal.vm.*`：日志里出现 `caller=VMStack#getThreadStackTrace`
   而不是真实调用方（仅影响诊断可读性；下一版过滤 `jdk.`/`java.` 前缀帧即可）。
2. **读数缺少"每步看门狗"**：本次验证后段 session#2 在 `battery write ok` 后 BLE 静默断链，
   battery 回调永远没来，会话一直空转到 150s 整体超时（日志：`session#2 finish enter reason=读数超时 elapsedMs=150005`）。
   期间 `RingAutoSync.running=true` 让后续自动同步全部让路 150s。建议下版给 battery/sport 加 10–15s 每步看门狗，
   并在 SDK 断连/`onConnectStatusChanged` 失败时提前结束会话。
3. `YuchengRingActivity.onPwdDataChange` 未校验 `PwdData.mStatus` 中间态（本次只加了 RingAutoSync 侧日志，
   页面侧日志与去重待授权/真机确认）。

## 13. 本次真机验证证据文件

- 最终日志（240s，含完整会话#1成功 + 会话#2超时）：`out/ring_sleep_R5CY92FPJMR_20261128_074830.log`
- 分析器输出：`out/ring_sleep_R5CY92FPJMR_20261128_074830.report.md`
- 截图：`out/ui_20_ring_retry.png`（戒指页同步完成）、`out/ui_21_home_sleep_card.png`、`out/ui_22_home_sleep_card.png`（首页睡眠 5h 30m）
- 发布包：`hardware/android/app/build/outputs/apk/debug/app-debug.apk`，SHA256
  `DCBE6365BAC81E92B92DC70426F6FB0DF3C339CE9EDB6CAB57867C789F56F961`（18,968,475 B）

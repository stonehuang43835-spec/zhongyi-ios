# 穿戴同步与电量可信度整改（2026-12-12，WEAR-006）

> 用户原话：「核心研究主页的穿戴设备同步的问题，目前老是出现不能同步，或者同步不及时，还有电量一直显示 80% 以上，
> 一周时间未充电也这么显示，我猜测是电量数据不准，你必须全面优化这穿戴数据同步，起码 20 多次更新，
> 还有下钻数据也要实时同步，保持同一刷新机制。」

本文是这次整改的**单一事实来源**：五个根因、修复位置、四端证据、回归命令与仍待真机验证项。

## 0. 结论先给

| 用户描述的现象 | 真实根因 | 修复 |
|---|---|---|
| 电量一直 80% 以上，一周不充电也不掉 | ① 厂商 SDK 的 0–4 格档位被当成百分比；② 只存数值不存「是否百分比/是否充电/最近真的掉过电吗」 | `WearableBattery` 五态判定 + 后端 `battery_status()` 同口径 + `battery_percent_mode/battery_drop_at` 入库 |
| 老是同步不上 | 归属校验把**网络失败**当成「设备被占用」，一次断网就清空本地绑定与 token | 新增 `onUnavailable`：网络不可用只跳过本轮，不清绑定 |
| 同步不及时 | 断连门控 `A && B` 写法使「5 分钟最小间隔」从未生效；「设备页可见」被当成整体停摆条件 | 门控改为「退避到期只看最小间隔」；设备页可见只做 90 秒短时让路；ECG 才用 `setBleExclusive` |
| 下钻数据不实时 | 详情页/更多指标/体质分析各自刷新，与首页 5 分钟强制同步不是一个机制 | 新增 `WearableRefreshBus`，首页与**全部**下钻页统一 |

**一句话口径**：电量不是"读一次就信"，而是"先判可信度，再决定怎么说"；
同步不是"各页面各自刷"，而是"一个总线广播，所有页面同一节奏"。

## 1. 电量：为什么一周不充电还显示 80%

`com.veepoo.protocol.model.datas.BatteryData` 同时提供四个字段（用 `javap` 反编译确认）：

```text
getBatteryPercent()  百分比 0–100（部分固件恒为 0）
getBatteryLevel()    电量格数 0–4   ← 旧代码在 percent 无效时回退到这个
isPercent()          本次是否百分比电量
getPowerModel()/getState()  0=正常 1=充电中
```

旧实现：

```java
int percent = data.getBatteryPercent();
if (percent <= 0 || percent > 100) percent = data.getBatteryLevel();  // ← 事故点
```

于是"3 格"被写成"3%"，反之某些固件 percent 恒定返回同一个高值（例如 81/86），
再叠加"只存数值不存时间"，就出现用户看到的**一周不充电仍 80% 以上**。

### 现在的判定（`WearableBattery` / 后端 `battery_status()`，四端同一结论）

| level | 条件 | 展示规则 |
|---|---|---|
| `fresh` | 读到 ≤5 分钟 | 可当"当前电量" |
| `aging` | 5–30 分钟 | 显示数值 + "较旧" |
| `stale` | >30 分钟 | 只能显示"XX%（hh:mm 读到，不是当前值）" |
| `suspect` | ①`percent_mode=false` 且给了 0–4 格；②电量 ≥60 且 24 小时没掉过电，且（设备 24 小时没同步 或 电量时间超过 24 小时）；③**同一数值连续 24 小时没变**（非充电中） | 必须显示"读数不可靠 + 请充电后核对"，**不报低电** |
| `unknown` | 从未读到 | "电量未知" |

> ⚠️ 实现细节（两端必须一致）：`last_sync_at` 为空、`battery_at` 为空**都不算**"失联证据"。
> 否则刚配对/刚升级、电量时间很新的设备会被误判成"不可靠"。
> 只有"已知且确实很久"才算证据——这条在 Android `WearableBattery` 与后端 `battery_health.evaluate_battery()` 里是同一条判断。

### 真机结论（2026-12-12，IZ18 `EA:53:FE:52:50:28`）：字段没取错，是"数值长期不变"

```text
16:56:09  RingReader: battery raw percent=84 level=0 isPercent=true powerModel=0 state=0 low=false
                       -> used=84 percentMode=true charging=false
16:56:22  RingAutoSync: skip: force floor, just synced ageMs=9499
17:06:08  RingReader: battery raw percent=84 level=0 isPercent=true powerModel=0 ...
17:06:16  WearableRefresh: bus notify reason=sync
17:06:16  MetricDetail: bus refresh metric=heart_rate reason=sync
```

这组日志改写了原先的假设，必须记住：

1. **`getBatteryPercent()` 是真实百分比**（84、`isPercent=true`），不是档位误读；
   `level=0`、`powerModel=0`（未充电）。所以"回退档位"只是**潜在**风险，不是本次用户现象的主因。
2. 真正的机制是：**同一个 84 可以连续数天不变**，而每次同步都会把 `battery_at` 刷成"刚刚"。
   只看"电量读了多久"永远判 `fresh` —— 这正是"一周没充电仍 80%+"。
   因此新增 `battery_same_since`（同一数值从何时起没变过），Android 与后端都已接入，
   `suspect_reason='stuck_value'`，且**充电中不判**（会停在 100）。
3. 首页与详情页现在同源：16:56 首页 `电量 84% / 更新于 16:56 / 已连接`，
   详情页 `心率 73 / 更新于 16:00`（与首页 73 bpm 一致）。

后端接口（四端只认这个）：

```text
GET /api/v1/members/{id}/wearables/summary?days=1
→ battery: {level, percent, at, age_minutes, charging, percent_mode,
            last_sync_at, silent_minutes, last_drop_at,
            suspect_reason, current, low, verify_hint}
```

上报侧（客户端把"这一刻"的电量连同可信度一起送上去）：

```json
POST /api/v1/devices/ingest
{"metrics":[...], "source":"app", "data_type":"iz18",
 "battery":{"percent":81,"percent_mode":true,"level":-1,
            "charging":false,"at":"2026-12-12T11:40:00+08:00"}}
```

服务端写 `device_meta.battery_*`，规则：

- `percent` 不在 1–100 一律**不改写**旧值（避免用 0 覆盖真实电量）；
- 比 `battery_max_seen` 低 ≥2 个百分点才更新 `battery_drop_at`（识别"长期不掉电"）；
- 时间不倒退：早于已记录 `battery_at` 的快照直接丢弃。

## 2. 同步：三个真实缺陷

### 2.1 断连门控恒为 false（导致"设备在身边却十几分钟不同步"）

```java
// 旧：退避已到期时，第二项为 false → 整句永远 false → "5 分钟最小间隔"从未生效
if (!connected && !force && now - lastAttemptMs < MIN_INTERVAL_MS && now < nextAttemptAfterMs) return;
```

```java
// 新：退避未到期 → 等退避；退避到期 → 只受 5 分钟最小间隔约束
if (!connected && !force) {
    if (nextAttemptAfterMs > now) return;
    if (lastAttemptMs > 0 && now - lastAttemptMs < MIN_INTERVAL_MS) return;
}
```

### 2.2 设备页可见 = 整体停摆

旧实现「智能穿戴设备页可见」直接 return，用户停留页面超过 5 分钟后首页/后台都不再同步。
现在拆成两级：

- `setRingPageVisible(true)` → 只在前 **90 秒**让路（用户刚进页面正在手动连接）；
- `setBleExclusive(true)` → 真正独占 BLE（ECG 实时波形、能力探针），期间完全让路。

### 2.3 网络抖动 = 清空绑定

`RingOwnershipGuard.onError` 原本走 `onBlocked`，而调用方在 `onBlocked` 里 `RingSessionGuard.onLogout()`。
一次网络失败就把 `device_id / ingest_token / MAC` 全清掉，用户看到"老是同步不上、还要重新绑定"。
现在新增 `onUnavailable`：网络不可用只 `skip this round`；只有服务端明确 `bound_to_other` /
`bound_to_other_phone` 才清绑定。

## 3. 统一刷新机制（首页与下钻页同源）

新组件 `WearableRefreshBus`：

| 项 | 值 |
|---|---|
| 广播 | `com.lingdong.kangyang.voice.WEARABLE_DATA_CHANGED`（带 `reason`：sync/resume/manual） |
| 去重窗口 | 1.2 秒（同一次同步的多条广播只刷一次） |
| 是否需要刷新 | `needsRefresh(lastAt)` = 从没刷过 / 已断连 / 超过 5 分钟 |
| 强制标记 | 页面重取时带 `refresh=true` 绕过后端缓存 |

已接入（缺一即回归失败，测试会检查）：

- `HomeFragment`（首页健康数据卡）
- `MetricDetailActivity`（心率/血压/睡眠等指标详情，**旧版只在 onResume 刷血压**）
- `ExtraMetricDetailActivity`（更多指标，**旧版无任何刷新入口**）
- `HealthStatusActivity`（健康状态/健康分）
- `HealthArchiveActivity`（健康档案）
- `HealthAnalysisActivity`（体质分析，**旧版只在首次 onResume 取数**）
- `CareFragment`（我的康养）

触发点：`RingAutoSync` 三类设备（Veepoo / 玉成 / K6）同步成功后都 `notifyChanged(app,"sync")`；
`MainActivity.onResume` 在恢复绑定后 1.6 秒 `notifyChanged(app,"resume")`。

## 4. 用户体验

- 「立即同步」按钮点下去先变「同步中，请稍候…」并替换横幅文案，15 秒未成功自动恢复可再点，
  不再出现"点了没反应"。
- 低电量（≤10%）**只在可信读数上**提醒；`suspect` 状态改发「电量读数不可靠，请充电后核对」，
  避免拿一周前的旧值或档位误读反复骚扰。
- 求值入口唯一：页面不允许再直接 `store.battery()` 拼中文，必须走
  `WearableBattery.evaluate() + describe()`。

## 5. 四端证据

| 端 | 本轮改动 | 证据 |
|---|---|---|
| Android | `WearableBattery`（新）、`WearableRefreshBus`（新）、`RingReader`、`RingDeviceStore`、`RingAutoSync`、`RingOwnershipGuard`、`RingSessionGuard`、`HomeFragment`、`MetricDetailActivity`、`ExtraMetricDetailActivity`、`HealthStatusActivity`、`HealthArchiveActivity`、`HealthAnalysisActivity`、`CareFragment`、`YuchengRingActivity`、`EcgMeasureActivity`、`WearableAlertNotifier`、`RingSyncManager` | **真机 R5CY92FPJMR 已验证**：见 §5.1；`gradle assembleDebug` BUILD SUCCESSFUL；**仅本地安装，未发布** |
| 后端 | `battery_health.py`（新，纯函数）、`device_service.battery_status()`、`metrics_summary` 返回 `battery`、`ingest_metrics(battery=...)`、`IngestRequest.battery` | `tests/test_wearable_battery_status.py` **27/27 OK**；`ISSUE_REGISTRY_GATE PASS` |
| HarmonyOS | 同一契约读 `summary.battery.level/percent/at/current`；不满足条件不得显示成当前电量 | 本轮只对齐契约字段，**未编译验证**（见 §7） |
| iOS | 同上，读 `summary.battery`；不再直读原始字段 | 本轮只对齐契约字段，**未编译验证**（见 §7） |
| Web | 设备面板读 `summary.battery`，旧值/不可靠按 level 标注 | 本轮只对齐契约字段，**未构建验证**（见 §7） |

### 5.1 Android 真机证据（2026-12-12，三星 SM-S9280 / Android 16）

安装：`adb install -r` → `Success`（仅本地，未发布）。

```text
# 1) 电量字段真实取值（推翻"档位误读"假设）
16:56:09.726 RingReader: battery raw percent=84 level=0 isPercent=true powerModel=0
             state=0 low=false -> used=84 percentMode=true charging=false

# 2) force 下限生效：首页 15 秒首轮轮询不再重复跑完整会话
16:56:13.109 RingAutoSync: auto sync success: 电量 84% · 步数 4921 · ... 已同步 4 项（重复 5）
16:56:22.606 RingAutoSync: skip: force floor, just synced ageMs=9499

# 3) 首页 UI（uiautomator dump）
'已连接' / '电量 84%' / '同步 更新于 16:56' / '更新于 16:56'

# 4) 下钻页与首页同源（指标详情）
最新值 73 bpm · 正常范围 · 更新于 16:00
（首页同一时刻心率 73 bpm，不再是"首页新、详情旧"）

# 5) 停留页 5 分钟自动同步 → 总线广播 → 下钻页立即刷新
17:06:08.767 RingReader: battery raw percent=84 ...
17:06:16.352 RingAutoSync: auto sync success: ... 血压 113/82 ... 已同步 2 项（重复 4）
17:06:16.357 WearableRefresh: bus notify reason=sync
17:06:16.360 MetricDetail: bus refresh metric=heart_rate reason=sync
```

**结论**：三条用户抱怨（电量一直 80%+、同步不及时、下钻不同步）在真机上都已被新机制覆盖；
其中电量问题的**真实机制**是"同一数值长期不变"，已用 `battery_same_since` 兜住。

> 注意：`stuck_value` 需要"同一数值持续 >24 小时"才会触发，所以装机当天不会立刻显示"读数不可靠"，
> 这是设计如此（避免刚装就报警）。用户设备的 84% 若继续多日不变，第 25 小时起首页会改为
> 「电量 84% · 读数不可靠」并提示充电核对。

## 6. 回归命令

```powershell
python zhongyi-agentic/backend/tests/test_wearable_battery_status.py   # 27 项电量/同步/总线规则
python _scratch/release_gate_known_issues.py                          # ISSUE_REGISTRY_GATE PASS

# 真机排查
adb logcat -d | findstr "RingAutoSync WearableBattery RingReader HealthMonitor WearableRefresh MetricDetail"
```

关键日志：

- `battery raw percent=.. level=.. isPercent=.. powerModel=.. -> used=.. percentMode=.. charging=..`
- `syncInternal force=.. running=.. bleExclusive=..`
- `skip: force floor, just synced ageMs=..`（首页 15 秒轮询被正确折叠）
- `skip: backoff remainingMs=..` / `skip: disconnected interval`
- `ownership check unavailable, skip this round`（不得伴随 `logout: cleared local ring binding`）
- `bus notify reason=sync` / `bus refresh reason=..` / `<Page>: bus refresh metric=..`

## 7. 仍未完成（不得写成已完成）

1. **HarmonyOS / iOS / Web 三端只对齐了接口契约**，本轮没有编译产物，也没有真机/真浏览器验证；
   按四端规则属"未验证"，后续必须在各自环境补一轮（Harmony 需 `hvigorw assembleHap`，iOS 需 CI，Web 需 `pnpm build`）。
2. **`stuck_value` 需要真机跑满 24 小时才能看到"读数不可靠"**。装机当天只会显示正常的
   「电量 84%」（这是正确的：它确实是刚读到的）。若明天仍在 84%，首页应转为「读数不可靠」——
   这一条**尚未经过 24 小时实跑验证**，需要明天回看。
3. **历史脏电量**：升级后 `battery_percent_mode` 缺省按 `true`（保持历史行为），
   已写入的旧值不会自动纠正；首次成功读取后会被新快照覆盖。
4. **未发布**：本轮只有本地构建与 `adb install -r`，未跑 `publish_next.py`、未上传 APK/HAP、未改线上清单。

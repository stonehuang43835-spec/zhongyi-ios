# 智能穿戴数据同步 · 全景梳理（2026-12-03）

> 范围：Android（IZ18 戒指 / C16 手环 / 玉成 YC）、后端 `zhongyi-agentic`、鸿蒙端现状。
> 基线版本：Android `1.5.403`（versionCode 437）。本文以**仓库代码**为准；生产部署版本可能落后，涉及后端结论需先核对线上镜像。

## 0. 一页结论

- **三条读取链路**：IZ18 戒指（Veepoo origin 5 分钟包 + 可选出温历史）、C16 手环（`bandMode`：origin 只累加步数/热量/距离 + 心率/血氧/体温点测）、玉成 YC（`YCBTClient.healthHistoryData` 拉 6 类历史）。
- **一个上报出口**：`RingSyncManager` → 有 token 走 `POST /api/v1/devices/ingest`（`X-Device-Token`）；无 token 走登录态 `POST /api/v1/devices/{id}/sync`；无设备先 `POST /devices` 拿配对码 → `POST /devices/pair` 换一次性 token。
- **三个硬性频率**：设备数据 **5 分钟**同步一次（`HealthMonitorService` 60s tick + `RingAutoSync` 的 `FRESH_MS=5min` 门控）；本地数据表 **10 分钟**落一次（`DataPrefetcher.maybePersistEvery10Min` + `HomeFragment.saveHomeSnapshot`）；AI 栏目按 **2 小时**时段、边界前 1 分钟预取（`AiSlotPrefetcher` + `AiSlotCache`）。
- **三层展示数据**：`LocalDataDb`（SQLite，冷启动首屏）→ `LastKnownStore`（SharedPreferences 快照）→ 内存 `WearableLatest`（缺项兜底，5 分钟 TTL）；所有展示位带更新时间（`WearableFreshness`）。
- **口径保护**：C16 不读不报不展示血压/HRV/压力/MET；绑定日只算绑定后的步数/热量/距离、绑定前睡眠不上报；累计型指标只传当日增量，手环另有“后端当日 sum 校准”。
- **最大风险**：后端仍有若干处按“睡眠=分钟 / 距离=米”的旧单位做换算，而客户端现在上报 **睡眠=h、距离=km**，会导致历史时间线与部分 AI 上下文数值缩小 60/1000 倍；`summary` 只统计“最新创建的一台 active 设备”且 5000 行升序截断，多设备/长窗口会看不到最新数据。

## 1. 设备与入口

| 设备 | 识别 | 读取器 | 协议/路径 | 能力口径 |
|---|---|---|---|---|
| IZ18 智能戒指 | 广播名 `IZ18 · Veepoo`，MAC `EA:53:FE:52:50:28` | `RingReader`（`bandMode=false`） | Veepoo `VPOperateManager`，密码 `0000` | 心率/血氧/HRV/压力/MET/睡眠/步数；血压=光电估算；**无体温** |
| C16 智能手环 | `Smart band · Veepoo`，MAC `41:42:1D:C0:9C:BA` | `RingReader`（`bandMode=true`） | 同上 | 心率/血氧/睡眠/步数/热量/距离；**不读不报血压/HRV/压力/MET**；体温按能力位 |
| 玉成 YC 戒指 | 广播名 `YC…`，`profile_id=yucheng_ring` | `YuchengRingReader` | `YCBTClient`（`connectBleDevice` / `healthHistoryData`） | 按 profile 全量（含 ECG/体温），**尚未真机验证** |

- 画像注册表：`WearableProfiles`（内置 3 个 profile + 后端 `GET /api/v1/devices/profiles` 24h 缓存）；`isBandDevice()` 决定手环口径，`supports()` 能力矩阵按“型号名 → 实连能力位”优先级判断（`WearableProfiles.java:228-303`）。
- 设备页：`YuchengRingActivity`（统一“智能穿戴设备”页，按 profile 分派 Veepoo/YC）；`DevicesActivity` 只做后端设备列表/解绑，不参与读数。

## 2. 端到端链路

```text
[设备] IZ18 / C16 / YC 本地缓存（5 分钟包、睡眠段、当日累计）
   │  BLE 串行指令（RingReader / YuchengRingReader）
   ▼
[App] RingReader.onReady(metrics JSONArray)
   │  RingSyncManager.sync()
   ├─ 手环：reconcileDayTotals（拉后端当日 sum，用 desired-sum 生成修正值）
   ├─ 有 token：POST /api/v1/devices/ingest  (X-Device-Token)
   ├─ 无 token：POST /api/v1/devices/{id}/sync (Bearer)
   └─ 无设备：POST /devices → POST /devices/pair → ingest
   ▼
[后端] normalize_metric → dedupe_key → wearable_metrics
   │  副作用：health_events / 健康目标 / 档案缓存失效
   ▼
[查询] GET /members/{id}/wearables/summary?days=N   （单设备 + 5000 行）
       GET /members/{id}/wearables/metrics?days=1&limit=300（首页本地日重算）
   ▼
[前端] LocalDataDb / LastKnownStore / WearableLatest → 首页·健康状态·档案·设备页
```

广播 `ACTION_RING_SYNCED` 是“同步完成 → 页面刷新”的唯一信号（`RingAutoSync.java:44`，首页/档案/健康状态/详情页均注册）。

## 3. 设备侧读取链路

### 3.1 连接与密码

- 自动同步：`VPOperateManager.connectDevice` → `notifyState` → `confirmDevicePwd("0000", true)`；密码回调**不判断状态**，直接置“已连接”并开始读数（`RingAutoSync.java:198-246`）。
- 手动连接：`YuchengRingActivity.connectVeepoo/connectYuchengLast`，连接前先 `RingOwnershipGuard.check`（`/devices/binding-status`，断网也阻断）。
- 能力位：`RingCapabilities.update(FunctionDeviceSupportData)` 反射抓取全部 getter，`temperature/bp/heartDetect/spo2/met/hrv` 单独暴露（`RingCapabilities.java:35-112`）。

### 3.2 读取顺序与超时（`RingReader`）

| 步骤 | 看门狗 | 说明 |
|---|---|---|
| `readBattery` | 15s | 电量仅本地展示，不上报 |
| `readSportStep` | 15s | 设备当日累计步数/热量/距离 |
| `readSleepDataSingleDay` × day 0/1/2 | 每 20s | **三天都读**，按醒来时间挑最新段（`pickSleep`） |
| `readOriginDataSingleDay(day=0)` | 停滞 30s | 5 分钟包/半小时聚合/血氧/HRV；手环只累加 step/cal/dis |
| 手环点测 心率→血氧→体温 | 18s / 40s（手动可重试 20s）/18s | 失败跳过不 abort；≤15 分钟 `last_read` 兜底 |
| 戒指体温回退 | 20s | origin 体温恒 0 时读体温历史；能力位不支持直接跳过 |
| 整会话 | 120s | 超时 abort，**整批不上报** |

- 单会话锁：`SESSION_ACTIVE` + 200s 陈旧兜底（`RingReader.java:73-122`），避免页面手动读数与自动同步并发踩坏 SDK 单例的睡眠状态。
- 关键指令 `write` 返回非 0 立即 abort（`RingReader.java:1378-1392`）；abort 一律 `onError`，不把半截数据当成功（`finish()` `:1043-1049`）。

### 3.3 数据可信度与时间

- 设备时间：年份 <2020 或与手机差 >2 天 → 用读取时刻（`timeIsoSafe`，`:1473-1487`）。
- 睡眠 `start_at` = 睡眠日期 + 醒来时间（差 >36h 回退当天 00:00）；同一段睡眠重复同步靠 `start_at` 稳定去重（`:1201-1223`）。
- 有效值过滤：HR 30–210、BP 60–260/30–160 且高>低、SpO2 1–100、体温 30–45、HRV 1–300、压力 1–100、MET ≤25（`:1533-1566`）；**IZ18 `getWear()` 恒 0，不能作为过滤条件**。
- 手环绑定日：origin 只累计 `slot >= bound_at` 的增量；绑定前夜睡眠直接丢弃（`:877-881, 1186-1196`）。

### 3.4 累计指标（步数/热量/距离）

- 上报**当日增量**：`delta = 当日累计 - uploadedCounter`；跨天基线归零并把当日累计当增量首报；换设备 MAC 变化/计数回落都重设基线（`:1102-1157`）。
- 手环额外做后端校准：`desired(设备当日累计) - backendTodaySum` 生成修正指标（可为负），保证任何页面当日合计=设备口径（`RingSyncManager.java:116-283`）。
- 注意：修正值会在后端明细里留下负数记录，`summary.total` 正确但 `latest` 不能当累计值用。

## 4. 指标口径表

| 指标 | IZ18 | C16 | YC | 单位 / 时间 / 上报条件 |
|---|---|---|---|---|
| 心率 | origin 5 分钟包最新有效值；手动可点测 | **仅点测** `startDetectHeart` | 历史 `heartValue` | bpm；设备槽时间；`>0` |
| 血压 | origin 估算（全天近乎恒定）+ 手动/自动 `startDetectBP` | 不读 | 历史 `bloodSBP/DBP` | mmHg + `value_text`；`value=收缩压`；仅戒指 |
| 血氧 | origin 血氧列表 | 点测（40s，手动重试） | 历史/组合 `OOValue` | %；`>0` |
| HRV | origin HRV 列表 | 不读 | 历史/body `hrv` | ms；仅戒指 |
| 压力 | origin `pressure` | 不读 | body `pressureInteger` | score；仅戒指 |
| MET | origin `met` | 不读 | 无 | MET；仅戒指 |
| 体温 | **硬件不支持** | 能力位支持才点测 | `tempIntValue + tempFloatValue/10` | °C；30–45 |
| 睡眠 | 三天睡眠段挑最新 | 同左 + 绑定日过滤 | 历史睡眠段（秒/分双兼容） | **h**（`value` 小时，`value_text` 深浅睡）；同日期 ±15min 去重 |
| 步数/热量/距离 | `readSportStep` 当日累计 → 增量 | origin 累加 + 校准 | 历史运动段今日合计 | count / kcal / **km** |
| 电量 | 读 | 读 | `getDeviceBatteryValue` | 仅本地展示 |

> 后端还支持 `weight/glucose/respiratory_rate/body_fat/…` 等，但当前 App 不上报。

## 5. 上报与后端契约

### 5.1 绑定 / 配对 / token

- 登录态 `POST /api/v1/devices`（member/name/platform/model/external_id/profile_id）→ `pairing_code`（6 位，10 分钟）。
- 免登录 `POST /api/v1/devices/pair {pairing_code, external_id}` → `device_id` + **一次性明文** `ingest_token`（服务端只存 sha256）。
- 之后 `POST /api/v1/devices/ingest`（`X-Device-Token`，批量 ≤500）；token 失效/缺失时登录态 `POST /devices/{id}/sync` 兜底，**不重建设备**（`RingSyncManager.java:94-107,437-451`）。
- 绑定换设备会清空本地旧快照（`RingDeviceStore.saveBinding`），并清 `LocalDataDb` 快照、`LastKnownStore`、`WearableLatest`。
- 归属校验：`GET /devices/binding-status?external_id=` → `bound_to_other` 阻断；`RingSessionGuard` 在登录/回前台校验“本地绑定成员=当前成员”，不一致直接清绑定并断开。

### 5.2 换机恢复与多设备切换（`RingDeviceRestore`）

- 登录成功 / 回前台 / 每 5 个 tick：本地无绑定且有 token → `GET /devices?status=active&limit=50`，只挑**当前成员**名下、非 health-import 平台的设备，按 `last_metric_at → last_sync_at → updated_at → created_at` 选最近活跃。
- 本地已绑定：每 10 分钟核对一次；本地设备 >30 分钟无新指标、另一台 10 分钟内有指标且新 ≥5 分钟 → `switchDevice`（断旧连、写绑定、`boundAt`、立即 `syncNow`）。
- 恢复时 `ingest_token` 为空是正常的（服务端只返回一次），后续走登录态兜底。

### 5.3 后端归一化 / 去重 / 校验

- 白名单 24 类（`service/device_service.py:78-104`），未知类型整条 invalid；单条非法只累加 `invalid`，接口仍 200。
- 数值校验很弱：非血压仅 `-1e9<value<1e9`；血压收缩压 40–300、舒张压 20–200（`:373-391,417-418`）——**服务端不会拦 70/40 这类历史脏值**。
- 单位：`DEFAULT_UNITS` 睡眠=h、距离=km、步数=count（`:182-207`），但 **ingest 不做单位换算**，原样入库；`devices/normalize.py` 是另一套（给导入适配器用，会换算成 min/m），两套白名单/单位不一致。
- `start_at` 一律转 **UTC naive**（带时区先换算，裸字符串按 UTC）；`_iso()` 输出裸时间，客户端按 UTC 解析——两端假设一致，前提是**容器时区为 UTC**。
- `dedupe_key = sha256(device_id|metric_type|start_at|value|unit)`（`:438-456`）；`value_text` 只在 `value` 为空时参与 → **同秒同收缩压、不同舒张压的血压会判重丢弃**。
- 累计型（steps/active_energy/distance/breathing_training）查询/汇总一律 `sum`，服务端不识别“累计值 vs 增量”。

### 5.4 查询与汇总

- `GET /members/{id}/wearables/metrics`：`metric_type/from/to/limit(≤500)/days(默认30)`，按 `start_at` 倒序；**不按设备过滤**。
- `GET /members/{id}/wearables/summary?days=N`（1–90）：`now-N×24h` 滚动窗口；**只统计 `status=active` 中 created_at 最新的一台设备**（`device_service.py:1444-1461`）；`order asc limit 5000`（`:1462-1466`）→ 长窗口/高频指标会先截掉最新数据。
- `summary.types[*]` = `latest/latest_text/latest_at/unit/total/mean/min/max`；`blood_pressure_latest={value,value_text,unit,at}`；`latest_at` 就是 `start_at`（没有独立 measured_at）。
- 历史 `GET /records/members/{id}/history?types=wearable` 按 **UTC 日**汇总；AI 注入 `devices/integration.wearable_summary` 也按 UTC 日。

## 6. 触发与频率（谁在什么时候同步）

| 触发 | 代码入口 | 门控 |
|---|---|---|
| App 回前台 | `MainActivity.onResume` → 1.2s → `RingDeviceRestore` → `RingAutoSync.maybeSync` | 会话守卫/新鲜度/退避 |
| 常驻 60s tick | `HealthMonitorService.tick` | 先 `RingBpMonitor`，再 restore（每 5 tick），再 `maybeSync`；随后异常检查/久坐/天气/10 分钟落库/AI 预取 |
| 首页轮询 | `HomeFragment.pollTask` 每 **5 分钟** | 先本地表，5 分钟内不重复请求 |
| 设备同步 | `RingAutoSync` | `FRESH_MS=5min`；未连接 `MIN_INTERVAL=5min`；失败退避 2min/5min；戒指页可见/血压测量中让路 |
| 自动血压 | `RingBpMonitor.measureIfDue` | 10 分钟周期、90s 超时、手环/不支持直接跳过；结果经 `BpDynamicModel` 动态化后上报 |
| 手动 | 戒指页按钮 / 首页刷新 / 久坐前置 / 晨间问候 / 设备切换 | `force=true` 绕过新鲜度 |
| 同步完成 | `ACTION_RING_SYNCED` | 首页/档案/健康状态/指标详情/问候刷新 |
| 本地落库 | `DataPrefetcher.maybePersistEvery10Min` + `saveHomeSnapshot` | 双层 10 分钟窗口（force 只绕第一层） |
| AI 预取 | `AiSlotPrefetcher` | 每 2 小时边界前 1 分钟；跨边界 90s 补一次；`AiSlotCache` 6 小时上限 |

## 7. 前端展示与缓存

- **首屏顺序**：`LocalDataDb.getHealthSnapshot(member)` → `LastKnownStore` → 网络；失败保留旧值，只改提示行（`HomeFragment.loadHomeMetrics:1904-2032`）。
- **首页两请求**：`summary?days=1` + `metrics?days=1&limit=300`，后者按**本地日期**重算 steps/active_energy/distance（后端 summary 是 UTC 滚动窗口）。
- **更新时间**：`WearableFreshness` 解析后端裸 UTC → 本地“今天 HH:mm / 昨天 HH:mm / MM-dd HH:mm”；`tvMetricsUpdated`、健康状态页、档案页、戒指页都有。
- **缺项兜底**：`WearableLatest.fetch` 对缺失指标查 `metrics?days=7&limit=1`，内存缓存 5 分钟（失败也缓存负结果）。
- **C16 过滤**：隐藏血压/HRV/压力/空体温；累计指标用 `RingDeviceStore` 当日累计（绑定日=绑定后增量）；绑定前睡眠不显示。
- **YC 过滤**：`filterHomeSummaryForCurrentDevice` 按 `types[*].last_device_id` 过滤，再用本机 YC `last_metrics` 注入；YC 下不启用 `WearableLatest` 兜底（避免回退到旧 C16 数据）。
- **电量**：`RingDeviceStore.battery` + `LocalDataDb.ai_data(ring_battery)` 兜底。

## 8. 后端数据面与 AI 注入

- 每次 ingest 后按“每类最新一条”写 `health_events(event_type=device_metric_import)`（近 300 条内按 metric+start_at 幂等），并更新血压/体重/血糖/睡眠/步数健康目标。
- AI 问询：`tcm_service` 并发拉 `wearable_summary()`（7 天，300s 缓存）；`chat_servcie._load_wearable_daily_context` 再按日注入 14 天明细。
- 晨起问候/今日方案/提醒/日报/干预/分享卡都读取 `summary.types`；日报把“睡眠/血压/心率/当日步数”拼进 `daily_summary`。
- 健康评分不直接读穿戴；`health-overview` 只用“近 14 天有无 sleep/steps/hr/bp”判断数据充分性。

## 9. 鸿蒙端现状（对比 Android）

- 文件：`services/RingSdk.ets`（连接/读数）、`RingSync.ets`（绑定/上报）、`RingAutoSync.ets`（门控）、`pages/Index.ets`（单页应用内戒指页）。
- 连接：`ble.startBLEScan(0xF8F8)` + `processScanResults`，`VPBleSDK.connectDevice`；**未调用 `verifyPassword`**，密码校验结果不可见。
- 读取：`getHealthData` → 5 分钟槽倒序 → 电量 → 步数 → 心率/血氧/体温点测 → 睡眠；**无整会话看门狗、无失败 abort、无重试**。
- 自动同步：仅 `onPageShow` 延迟 2s + 手动按钮；`RingAutoSync` 只有 5 分钟新鲜度/退避门控，**没有 BLE 定时器**，不是“每 5 分钟同步”。
- 上报：`ingest`（X-Device-Token）失败后 Bearer `/devices/{id}/sync`；`data_type`/指标 `source` 写死 `iz18`；无 C16 判定、无绑定日口径、无当日累计校准。
- 本地：只有 prefs 存基线，**无 LocalDataDb、无 10 分钟落库、无云端设备恢复/多设备切换**；断连后无静默重连。
- 展示：首页/健康状态/档案有更新时间；戒指页只显示即时读数，`ringSyncAt` 不持久化。

## 10. 风险与不一致清单

> 均以仓库代码为依据；标注“需确认”的项依赖生产部署/容器配置。

### P1 · 会造成用户可见数值错误

1. **睡眠/距离单位混用（后端旧假设）**：客户端上报 `sleep=h`、`distance=km`（`docs/device-ingestion.md:136,144`；`RingReader.java:1210,1175`），但下列位置仍按“睡眠=分钟、距离=米”换算：
   - `service/records_service.py:3892-3906`（历史日汇总：`distance/1000`、`sleep/60`）→ 时间线显示“距离 0.00 km、睡眠 0.0 小时”；
   - `service/chat_servcie.py:929`（AI 问询按日上下文：`sum(values)/60`）→ 夜间睡眠被缩小 60 倍；
   - `devices/integration.py:384-386`（AI 7 天穿戴摘要：`avg_minutes/60`）→ 同上；
   - 对照：`daily_report_service.py:277-279` 直接按小时用 `latest`，说明“h”才是现行契约。
2. **`/wearables/summary` 只认“最新创建的一台 active 设备”**（`device_service.py:1444-1461`）：客户端按 `last_metric_at` 切换佩戴设备，但服务端不会跟着切；两台设备都 active 时，戴较早创建那台会看到旧设备/无数据。`/wearables/metrics` 又不过滤设备，首页本地日聚合可能把两台设备相加（客户端已有部分补偿）。
3. **summary 5000 行升序截断**（`:1462-1466`）：`days=7` 时“心率+血氧+HRV+压力…”很容易超过 5000 行，截断保留最旧、丢掉最新 → 设备页 `days=7` 的 latest 可能过期。
4. **时区假设**：`_now()` 是 `datetime.now()`（naive），ingest 一律转 UTC naive；`docker-compose` 未显式设 `TZ`。若容器不是 UTC，summary 的 24h/7d 窗口会整体偏移 8 小时（需确认生产容器时区）。
5. **血压去重不含舒张压**（`:432-456`）：同一秒 `120/80` 与 `120/90` 会被判重复，后者丢弃。

### P2 · 稳定性/体验

6. **120s 整会话看门狗偏紧**：C16 首次读要跑 3 天睡眠 + origin + 心率 18s + 血氧 40s(+20s 重试) + 体温 18s，弱网/慢固件容易在最后一步 abort，整批指标作废。
7. **后台依赖单一前台服务**：`HealthMonitorService` 被 OEM 杀掉后没有 WorkManager/Alarm 兜底（`BootReceiver` 只在开机/自启时拉起），需要用户把 App 加入电池白名单（`BackgroundSettingsActivity`）。
8. **戒指页可见时自动同步让路**：用户停留在设备页时后台 5 分钟链路停摆，页面自身不做定时读。
9. **自动血压与自动同步互斥**：`RingBpMonitor` 先执行、90s 超时；期间自动同步被跳过，极端情况下两者互相饿死（已有 skip 原因日志）。
10. **YC 未真机验证**：字段单位/历史结构靠兼容猜测（距离按米→km、睡眠秒/分双兼容），不能当作已支持。
11. **鸿蒙缺口**：见 §9——密码校验、5 分钟 BLE 定时、10 分钟落库、C16 口径、断连重连均未实现。

### P3 · 一致性与可维护性

12. **两套归一化**：`service/device_service.normalize_metric`（不换算、24 类）与 `devices/normalize.py`（换算到 min/m、23 类）白名单/单位不一致；导入路径与 App 直传路径口径不同。
13. **本地快照按成员存**：`LocalDataDb.health_snapshots` 主键是 `member_id`，换设备靠 `saveBinding` 清理；恢复同一 deviceId 时不清，可能短暂显示旧设备快照。
14. **`WearableLatest` 负缓存**：请求失败也缓存 5 分钟，弱网下首页缺项会 5 分钟不重试。
15. **文档漂移**：`HomeFragment` 注释写“每 60s 轮询”，实际 5 分钟；`docs/wearable-sync-model.md` 仍描述“无后台定时同步”（已被 1.5.55+ 推翻）。

## 11. 排查手册

- 日志 tag：`RingReader`（读数细节）、`YuchengRing`（流程）、`RingAutoSync`、`RingSync`、`RingRestore`、`RingGuard`、`RingBpMonitor`、`HealthMonitor`、`DataPrefetch`、`AiSlotPrefetch`、`WearableProfiles`、`YuchengRingRead`。
- 关键日志：`session#N step=…`、`origin complete`、`band day totals`、`steps delta=`、`reconcile steps desired=… backendSum=…`、`sleep segment picked`、`skip: …`、`db snapshot saved`。
- 常用命令（Windows）：
  ```powershell
  & D:\tools\android-sdk\platform-tools\adb.exe logcat -d | Select-String -Pattern 'RingReader|RingAutoSync|RingSync|RingRestore|RingBpMonitor|HealthMonitor|DataPrefetch'
  ```
- 接口冒烟：`GET /api/v1/members/{id}/wearables/summary?days=1`、`GET …/wearables/metrics?days=1&limit=300`、`GET /api/v1/devices?status=active`。
- 证据文档：`docs/android-iz18-real-device-verify.md`、`docs/c16-data-accuracy-2026-11-30.md`、`docs/wearable-cloud-restore-2026-11-30.md`、`docs/sleep-label-semantics-2026-11-30.md`、`docs/device-ingestion.md`。

## 12. 待确认

1. 生产容器时区（UTC？）与后端镜像是否已包含 §10 的代码版本。
2. `summary` 的“最新创建 active 设备”是否是有意产品决策；多设备场景是否应改为 `last_metric_at`。
3. 睡眠/距离单位修复应放在后端（改为按 `unit` 判断）还是统一契约（改成 min/m）；修复前需回归 AI 问询、日报、历史时间线。
4. 鸿蒙端补齐优先级（密码校验 → 5 分钟定时 → 10 分钟落库 → C16 口径）。

# 穿戴设备 · 域规则（P0-1 / P0-7）

> 从根 `AGENTS.md` 外移（2026-12-13）。**子目录 AGENTS.md 不占首次注入**，只在 read/write/edit 本目录时追加。
> 跨域规则（问询口径/登记册/发布门禁）在根 `../../../AGENTS.md`。
> 本期总表见 `../../../docs/wearable-battery-and-sync-2026-12-12.md`。

## 同步节奏（用户指定 10 次以上，最高优先级）

- **前端 5 分钟**：`RingAutoSync.FRESH_MS = MIN_INTERVAL_MS = 5min`；首页 `pollTask` 5min 强制 `syncNow`；`WearableLatest.TTL_MS=5min`；`WearableFreshness.FRESH=5min / STALE_ALERT=30min`（`isStale` 控过期横幅）。未连接也每 5min 重连；失败退避 2/5min，成功清零。
- **数据表 10 分钟**：`DataPrefetcher.DB_SAVE_MS=10min`，`maybePersistEvery10Min` 用 `force=true` 绕 60s 节流；`saveHomeSnapshot` 同窗口。`skipped…remaining` 是节流非丢失，只有 `saved` 才算写入。
- **AI 栏目 2 小时**：`AiSlotPrefetcher`（边界前 60s 预取 + 跨段 90s catch-up）+ `AiSlotCache.isCurrentSlot`。读到当前 slot 快照**直接展示，不得再用 10min 新鲜度重复触发 AI**；首页 15s ticker 跨段重绘。`AiSnapshotStore.MAX_AGE_MS` 仅兜底。
- 四端：Android 齐全；Harmony 覆盖准则+健康概览、无本地表；iOS 都未补齐；Web 只读后端。

## 电量可信度（WEAR-006）

- 唯一入口 `WearableBattery.evaluate/describe` + 后端 `device_service.battery_status()`，五态 `fresh(≤5min)/aging(5–30)/stale(>30)/suspect/unknown`。
- **严禁**把 `getBatteryLevel()`（0–4 格）当百分比；`percent_mode=false` 或「≥60% 且 24h 没掉电且 24h 没同步」判 `suspect` → 显示「读数不可靠/旧值+时间」，不得当当前电量。
- 上报须带 `battery{percent,percent_mode,level,charging,at}`，后端写 `device_meta.battery_*`。

## 刷新与同步门控

- **统一刷新（同轮强制）**：`WearableRefreshBus`（`ACTION_WEARABLE_DATA`）是首页与**全部下钻页**唯一信号，重取必须带 `refresh=true`。**禁止**新增"只 onResume 刷一次"或"只刷单指标"的页。
- **同步门控**：断连时"未到退避等退避，到期只受 5min 最小间隔约束"（不得用 `&&` 串起）；设备页可见只让路 90s（`setRingPageVisible`），仅 ECG/探针才 `setBleExclusive(true)`；归属校验**网络失败不得清绑定**（`onUnavailable`），只有 `bound_to_other*` 才 `onLogout`。

## 数据口径（WEAR-004）

- 取数走 `resolve_device_scope()`（同 MAC 合并）；累计型跨天播合计、单日播最新；按天用 `local_time.py` 本地自然日；days=N 从本地零点起算；截断须显式说明。
- 回归 `tests/test_wearable_metric_accuracy.py`；历史虚高属 WEAR-005。

## 失联（WEAR-008）

- `code=-1` 且重连/充电即恢复 = 固件 BLE 不响应，非电量。
- 恢复：前 2 次 8s 快重试 + `ChargingWakeReceiver` +「立即同步」清退避；告警须说「放上充电器 10–15 秒」。

## 型号与能力

- 型号：IZ18 戒指（`IZ18 · Veepoo`）、C16 手环（`Smart band · Veepoo`）、玉成 YC、K6（仅验证，不写档案）。
- **能力位优先、不得屏蔽硬件**：型号 profile 仅兜底；IZ18 的 ECG 恒支持，「更多」固定显示「心电图 · 可测量」；只有固件明确 `UNSUPPORT` 才隐藏（IZ18 体温）。**禁止隐藏 ECG/血压/HRV/压力**。
- **设备归属禁止张冠李戴**：用户可见页面禁止写死型号，只用"可穿戴设备"或当前账号/成员 `GET /devices?status=active` 的 active 名；只有硬件探针页可指定 MAC。
- **C16 口径**：只累加 origin 的 step/cal/dis，**不读不报血压/HRV/压力/MET**；心率/血氧靠点测；`bound_at` 之前不报不展；累计指标用设备当日累计，不用后端日 sum。
- **睡眠读取**：`readSleepDataSingleDay(write, listener, day, watchDataDay=3)`，`SLEEP_DAYS {0,1,2}` 全读；选择顺序=日期新→醒来时间新→同时间更长；`allSleepTime<=0` 不上报。
- **设备校时**：连接/密码校验成功后 `RingAutoSync.syncDeviceTime()` 写手机时间再读（设备日期落后一天会把午睡记成昨天）。
- **密码安全**：首次绑定后必须设 4 位新密码（出厂 `0000` 是公开值），三端 validate 拒绝 0000；未设密码每 4h 提醒一次（`DEV-002/003`）。密码存 `device_meta.device_pwd`，不落文档。

## 解绑与恢复

- **解绑 / 解绑并清除历史数据**：见 `../../../docs/device-unbind-and-factory-reset-2026-12-12.md`。解绑只释放账号↔设备绑定；"解绑并清除"额外向设备下发**恢复出厂/清空设备端历史数据**指令（清设备数据而非 APP 记录），后端删 `member_devices` 绑定并记审计；不可恢复须二次确认。
- **账号级绑定与换机恢复**：MAC ↔ 成员 ↔ 家庭 owner；`RingDeviceRestore` 登录/回前台从 `GET /devices` 恢复，只恢复当前登录成员名下设备；无 `ingest_token` 走 `/devices/{id}/sync` 兜底，不重复建。
- 测试设备只在测试账号创建，验证后 `DELETE /api/v1/devices/{id}`；禁止给真实账号造绑定数据。

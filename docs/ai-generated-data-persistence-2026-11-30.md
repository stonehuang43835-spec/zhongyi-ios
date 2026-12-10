# AI 生成内容落库与 10 分钟刷新强制规则（2026-11-30）

## 用户要求

> 如果是 AI 生成的，把最新数据保存到数据库数据表中，用户登录后必须能立即看到数据，不是白板/等待刷新；只有 10 分钟到了才刷新最新数据。全局强制，以后都要规避。

## 当前落地（端侧数据库表）

`LocalDataDb`（SQLite `lingdong_local.db`）已有 `ai_data` 表：

| member_id | kind | payload | updated_at |
|---|---|---|---|
| 成员 ID | personal_care_plan | JSON 快照 | 毫秒 |
| 成员 ID | intervention_today | JSON 快照 | 毫秒 |
| 成员 ID | daily_guidance | JSON 快照 | 毫秒 |
| 成员 ID | ring_battery | JSON 快照 | 毫秒 |

统一入口：`AiSnapshotStore`

- `save(context, memberId, kind, payload)`：成功生成后立即写库，payload 内含 `saved_at`。
- `load(context, memberId, kind)`：登录/页面打开先读表。
- `isFresh(payload)`：`now - saved_at < 10 分钟`。
- 有快照且未满 10 分钟：**只展示，不发网络请求**。
- 快照超过 10 分钟：先展示旧快照，再后台刷新；刷新成功覆盖，失败保留旧值。
- 没有快照时才允许显示加载态；有旧快照时**禁止 removeAllViews 清成白板**。
- 旧版本只存在 SharedPreferences 的缓存，首次读取时补写 `ai_data` 表。

## 已接入

1. **适合你的活动与三餐**（`personal_care_plan`）
   - 生成后写入 `ai_data`；登录/冷启动先读表立即显示。
   - 10 分钟内不请求 HealthContext；超时后保留旧内容再刷新。
   - 档案接口失败时不拿通用模板覆盖好快照。

2. **AI 今日行动**（`intervention_today`）
   - SharedPreferences + `ai_data` 双写；旧 prefs 首次读取补写表。
   - 10 分钟内直接展示；不重复请求。

3. **今日康养方案**（`daily_guidance`）
   - `DailyGuidanceCache` 保存时双写 `ai_data`；读取时表兜底。
   - 首页和方案详情页 10 分钟内只展示缓存，不请求。
   - 方案详情页刷新时保留旧内容，不再先清空成加载页。

## 新增 AI 卡片的强制做法

1. 先定义稳定的 `kind`，不得只放 Activity/Fragment 字段。
2. 成功生成后调用 `AiSnapshotStore.save(...)`。
3. 页面首帧先 `AiSnapshotStore.load(...)` 并渲染。
4. 只有快照不存在或 `isFresh=false` 才发请求。
5. 请求期间旧内容保持可见；失败不清空、不回顶。
6. 任何 `removeAllViews()` 前先判断是否有可用快照。
7. 代码审查必须检查：登录/冷启动/断网三个场景都能立刻看到上次内容。

## 真机实测（1.5.295/329，仅 adb 未发布）

- 落库结果（拉取 `lingdong_local.db` 验证）：
  - `personal_care_plan`（537 bytes）
  - `intervention_today`（1527 bytes）
  - `daily_guidance`（1953 bytes）
  - `ring_battery`
- 断网冷启动：`适合你的活动与三餐` 直接显示“依据：51岁·男·BMI24.5超重·高血压…”等上次内容，没有“正在读取”白板。
- 10 分钟门禁：两次冷启动前后数据库 `updated_at` 完全不变（personal_care_plan / intervention_today / daily_guidance），证明 10 分钟内没有刷新。
- 证据：`_scratch/real_device/evidence_20261130_snapshot/`。

## 边界

- 当前是**端侧 SQLite 数据库表**：同一设备登录/退出/重装前可立即恢复；换手机/卸载重装需要服务端表才能跨设备恢复。
- 服务端通用 `ai_snapshots` 表与新接口尚未部署；需要 `DEPLOY_PASS` 才能上线，不能声称已跨设备同步。

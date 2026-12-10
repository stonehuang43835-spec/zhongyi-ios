# 数据口径表（X2，2026-12-06）

> 一张表说清：什么时间、什么日期、谁的设备、怎么算。新代码照此执行；改口径必须先改这里。

## 1. 时间存储

| 字段 | 口径 | 说明 |
|---|---|---|
| `created_at` / `recorded_at` / `occurred_at` | **naive UTC** | 数据库 `TimeZone=UTC`；展示时按手机本地时区转换 |
| `due_at`（提醒/任务） | **naive Asia/Shanghai 本地时间** | `reminder_service.create_reminder_event` 写入；比较时必须用 `now_local()` |
| `record_date` / `check_date` | **本地日期**（Asia/Shanghai） | 首检、舌象、每日档案按此归日 |
| `daily_summary` 的 `report_date` | 本地日期 | 23:50 任务生成 |

## 2. 日期边界

- 定时/提醒判断：一律 `reminder_service.now_local()` + `matches_local_day()`；
  **禁止**用 `datetime.now()`（UTC）判断“今天”，否则本地 00:00–08:00 会漏掉当天提醒（REM-004）。
- 按天查询位置/首检/每日档案：用 `location_insight.utc_day_bounds(day)` 得到 UTC 窗口
  （本地 00:00–24:00 对应的 UTC 区间），**禁止**直接 `date == day` 比较 UTC 时间。
- 客户端展示：后端返回的 UTC ISO 时间由客户端转本地时区（Android 已有格式化工具）。

## 3. 睡眠

- `sleep.latest_at` 是**醒来时间**（UTC naive）；
- 用 `service/sleep_insight.summarize()` 分类：**整夜睡眠**与**午睡/小睡**分开，不相加；
- 只有整夜 <6 小时才提示“睡眠不足”；只有午睡时写“昨晚整夜睡眠还没有完整记录”；
- 36 小时窗口内取明细，跨零点时昨天午睡不得标成“今日午睡”。

## 4. 设备与指标

- 设备归属：账号 → 成员 → `GET /devices?status=active` 的当前设备；不得写死型号；
- 单成员多设备时只汇总**当前 active 设备**的历史，避免旧设备数据混入；
- 累计指标（步数/能量/距离）按**本地日**聚合，不能用 UTC 日 sum；
- 可穿戴“最新值”是最近一个 5 分钟记录点，不是实时值；展示必须带更新时间。

## 5. 定位

- 上报坐标 WGS-84；地图展示转 GCJ-02；
- “离家”判定：距离 > 家围栏半径（多区域围栏另有独立半径）；
- “久未出门”：本地日 00:00 起算，连续 2 天没有 >100 米记录；
- 地址名称：优先后端 Photon POI（`location_reverse.reverse`），客户端只做兜底。

## 6. 首检 / 舌象

- 首检：每人每天一条（`check_date` 本地日），同日重做覆盖，不重复写每日健康事件；
- 每日档案 `sections["first_check"]` 只读首检记录，数据源唯一；
- 舌象照片落盘 `/app/uploads/tongue/...`，历史返回 `/api/v1/media/...`（需登录）。

## 7. 导出/转介

- 就医转介单只整理已记录事实，不做推断；固定带“不构成诊断”；
- 慢病/用药来自档案，去重限长（6–10 条）。

## 8. 新代码检查清单

- [ ] 涉及“今天/昨天”的判断用 `now_local()` 或 `utc_day_bounds()`；
- [ ] 涉及设备数据用 active 设备；
- [ ] 涉及睡眠区分整夜/午睡；
- [ ] 涉及照片/媒体走 `/api/v1/media/` 登录态；
- [ ] 新增用户可见时间在 Android 端转本地时区。

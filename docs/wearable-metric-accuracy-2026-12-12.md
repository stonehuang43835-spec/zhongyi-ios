# 健康数据口径修复（步数不准 / 七天只回最后一条）— 2026-12-12

> 用户指令：「步数是不对，全面排查相关问题，不局限步数」。
> 登记册：`WEAR-004`（P0）。
> 结论：不是单个 bug，而是**四个独立的取数口径缺陷叠加**。已全部修复，并留下 55 项自动化回归 + 生产只读 SQL 证据。

## 1. 现象

| 端口 | 现象 |
|---|---|
| ESP 设备（COM4 真人对话） | 「近七天步数才 1643 步」；追问后连续三轮回答「系统还是只回这一句，只给我最后一条 14 步和 180 条记录，不给七天总数」 |
| 用户口述 | 「没有系统里面都有 6 天的，7 天的数，你看嘛」「你自己去抓去，你找数据库自己抓去」 |
| 生产库 | 同一天（12-12 01:16）重新绑定后，近 7 天步数总量从 **38,272 步** 变为 **1,940 步** |

## 2. 根因（四个，逐一有量化证据）

### ① 换绑后历史全部丢失（最严重）

`member_devices` 每次「解绑 → 重新绑定」都会**新建一行**，旧行置 `revoked`：

```
a8b0fcde… IZ18 EA:53:FE:52:50:28 revoked 2026-11-30 09:25:57   ← 12-05~12-11 的 36,332 步都挂在这行
114ae723… IZ18 EA:53:FE:52:50:28 active  2026-12-12 01:16:43   ← 新行只有 1,940 步
```

而 `metrics_summary()` 只取 `created_at` 最新的**那条 active** 设备：

```python
active_devices = ... where(status == "active") order_by(created_at.desc())
active_device_id = active_devices[0].id      # 只认一条
metric_query = metric_query.where(WearableMetric.device_id == active_device_id)
```

→ 换绑瞬间，之前所有历史在页面上「消失」。

### ② 累计型指标被「最近一条」覆盖

`metric_drilldown.detect_agg()` 对「我这七天走了多少步」返回 `latest`，
而步数是**每日增量、高频写入**（204 条/7 天），于是只播最后一条 **14 步**。
这正是设备说的「只给我最后一条 14 步和 180 条记录」。

### ③ 把 UTC 日期当成本地日期

DB 里 `start_at` 是 **naive UTC**，多处直接 `start_at.date()` 分桶：

```
本地 00:00–08:00 的步数（UTC 16:00–24:00）会被算进前一天
生产实测：12-05 少 93 步、12-09 多 466 步
```

另外 `_time_range(days=1)` 是「滚动 24 小时」而不是「本地今天 00:00 起」，
会把昨天下午的步数并进「今日步数」。

### ④ 查询静默截断

`metrics_summary` / `daily_series` 用 `order_by(start_at.asc()).limit(5000)`：
7 天血压 880 行、90 天 8000+ 行时，**丢掉的是窗口末端（最近几小时）**。
下钻窗口 180 条只统计到 1 条时，回答也不说明。

## 3. 修复

| 文件 | 改动 |
|---|---|
| `service/device_service.py` | 新增 `resolve_device_scope()`：按 MAC 合并同物理设备的历次绑定行（含 revoked），不同 MAC 隔离；`summary`/`query_metrics`/`daily_series` 统一走该口径，响应新增 `device_scope{device_id,mac,row_count}` |
| 同上 | 查询统一 `desc + ROW_SCAN_LIMIT=20000`；`query_metrics` 新增 `window_total` / `truncated` |
| 同上 | 新增 `_local_day_window()`：`days=1/7` 从**本地零点**起算（显式传 from/to 时保持原语义） |
| `service/local_time.py`（新增） | 本地日单一事实来源：`LOCAL_TZ_OFFSET_HOURS=8`、`to_local` / `to_utc_naive` / `local_date_of` / `local_now` / `local_today` / `local_day_bounds_utc` / `local_day_key` / `parse_local_day_key`；**纯计算、无 DB 依赖** |
| `service/metric_drilldown.py` | 累计型指标跨天标记 `summed`，渲染「合计 + 日均」；`DrillResult` 增 `window_total`/`summed`；趋势按本地日聚合；截断显式播报 |
| `service/records_service.py` | 每日健康档案的按天汇总改用 `local_date_of` |
| `service/chat_servcie.py` | Agent AI 上下文的按天分组改用 `local_day_key` |

## 4. 验证

### 自动化回归（新增）

```powershell
python zhongyi-agentic/backend/tests/test_wearable_metric_accuracy.py
# 55 passed, 0 failed
```

覆盖：本地日分桶、趋势按本地日、七天步数播合计、单日仍播最新、截断显式说明、
源码不变量（不允许改回 asc+5000 / 只取 active 设备）、`local_time` 纯函数、两处时区口径一致、
自然日窗口（days=1 不混入昨天）、MAC 口径归一。

### 既有回归未破

```powershell
python zhongyi-agentic/backend/tests/test_bp_calibration_global.py   # 24 passed
python _scratch/backend_fix/test_consultation_quality.py            # Ran 21 tests OK
python _scratch/release_gate_known_issues.py                        # ISSUE_REGISTRY_GATE PASS (138 checks)
```

### 生产只读 SQL（member `8830ddb9…` / MAC `EA:53:FE:52:50:28`）

| 指标 | 修复前 | 修复后口径 |
|---|---|---|
| 近 7 天步数合计 | 1,940（只算换绑后新行） | **36,628 步**（同 MAC 4 行合并 + 本地日窗口） |
| 观测天数 | 1 | **7 天** |
| 日均 | — | 约 5,233 步 |

```sql
SELECT round(sum(value)::numeric,1) FROM wearable_metrics
 WHERE member_id='8830ddb9-…' AND metric_type='steps'
   AND start_at >= timestamptz '2026-12-06 00:00:00+08' AT TIME ZONE 'UTC';
-- 36628.0
```

## 6. 六端一致性（同一轮补齐，2026-12-12 续）

发现并修复了**客户端各自判断“步数该取哪个字段”**导致的端间差异：

| 端 | 修复前 | 修复后 |
|---|---|---|
| 后端 | 只给 `latest`（最后一次增量） | `summary.types[*]` 新增 `display_value / display_text / display_label / display_kind` |
| Web 设备面板 | `formatMetricValue` 优先 `latest` → 显示 **14 步** | 优先 `display_text` → **36692 步**，并显示「7天合计」 |
| Web 指标详情 | `values[values.length-1]` → 最后一次增量 | 累计型指标按窗口求和 |
| iOS | `wearableLatestText` 优先 `latest_text/latest` | 新增 `wearableDisplayText/DisplayLabel`，`wearableLatestText` 优先它们 |
| Android | 已用 `total` + 本地日求和（正确） | 不变 |
| Harmony | 已用 `typeTotal` + 本地日求和（正确） | 不变 |
| ESP 语音 | `render_drilldown` 播「合计」 | 不变 |

统一入口 `service/metric_display.py::fill_display_fields()`（纯计算、无 DB 依赖），
由 `device_service.metrics_summary` 对全部 `types` 调一次。

**验证**：生产容器内 `_scratch/backend_fix/verify_display_fields_prod.py` 11 项 PASS —
`steps display_value=36692 / display_text="36692 步" / display_label="7天合计" / display_kind=sum`，
而同一响应里 `latest=48`（正是修复前 Web 会显示的“最后一条增量”）。

回归：`tests/test_wearable_metric_accuracy.py` 70 项（新增 11b/11c 覆盖 display_* 与客户端接入）。
前端 `npm run build` 通过；Web 已部署（`FRONTEND_DEPLOY_DONE`）。
iOS 为源码级修正（Windows 无 Xcode，**未编译未验证**）。

## 5. 未做 / 待跟进

- **历史脏数据不减**：12-08 有一条 7,094 步与若干 600–1,100 步的重复上报（当日全天累计被当增量上报过），
  属 `WEAR-004` 之前的历史遗留。本次只修「读口径」，不盲删用户数据；如需清理另行确认。
- 生产 `wearable_metrics` 里仍有 15 条**负值修正记录**（11-29/11-30 的 `reconcileDayTotals` 产物），
  当前被读路径计入 sum。若用户看到某天步数偏小再处理。
- Android 首页仍保留「再拉一次 metrics 按本地日期重算」的客户端兜底（与后端新口径一致，不冲突），
  待后端稳定后可简化。
- 本次未新增客户端构建；ESP 侧无需改动（问题在服务端取数）。

# 体检指标趋势（health-trends）

> 深挖 ④后端：把 `health_checkups` / `health_checkup_items` 的历史体检指标整理成时间序列，
> 做确定性的趋势统计与中文解读，并通过 API 与**对话上下文注入**两处消费。
> 实现：`zhongyi-agentic/backend/app/src/service/trend_service.py`；
> 测试：`backend/tests/test_trends.py`（38 条）。

- [1. 能力概览](#1-能力概览)
- [2. 指标口径与算法](#2-指标口径与算法)
- [3. API](#3-api)
- [4. 对话注入](#4-对话注入)
- [5. 实测（demo 数据）](#5-实测demo-数据)
- [6. 已知限制](#6-已知限制)
- [7. 扩展建议](#7-扩展建议)

---

## 1. 能力概览

| 能力 | 入口 | 说明 |
|---|---|---|
| 单指标序列 | `indicator_series(member_id, item_name/category, limit)` / `GET .../trends/{item_name}` | 按日期聚合历史点，返回 `points[{date,value,unit,abnormal,ref_low,ref_high}]` + 分析 |
| 趋势分析 | `analyze_trend(points)` | 最新/首值/变化量/变化%/斜率（每 30 天）/方向/参考范围状态/波动性/异常次数/中文解读/风险分级/建议 |
| 批量趋势 | `member_trends(member_id, categories)` / `GET .../trends` | 常用指标（血压/血糖/血脂/尿酸/血红蛋白/肝肾功能等 14 组）+ 异常汇总 + 建议 |
| 对话注入 | `trend_context(member_id)` → `tcm_service._enrich_persona` | 异常指标 Top3 + 变化方向拼进 `user_profile`，与档案/人物画像/健康目标合并，无数据不注入 |

纯函数与 IO 分离：解析/聚合/统计/解读都是无副作用函数（单测覆盖），
`indicator_series` / `member_trends` / `trend_context` 只负责读库与组装。

---

## 2. 指标口径与算法

### 2.1 数值解析（`parse_numeric`）

1. 优先 `value_num`（float 直读）；
2. `value_num` 为空时用正则 `[-+]?\d[\d,]*(?:\.\d+)?` 从 `value_text` 解析：
   `"6.2 mmol/L"` → 6.2、`"<0.5"` → 0.5、`">= 10"` → 10、`"1,234.5"` → 1234.5；
3. 定性结果（`阴性`/`阳性`/`未见`/`正常`/`异常`）与无可解析数字的文本 → 丢弃该点。

### 2.2 按日期聚合（`aggregate_points`）

- 数据源：`health_checkup_items` JOIN `health_checkups`；
- 日期优先级：`checkup.checkup_date` → `item.measured_at` → `item.created_at`；
- 同一日期同一指标多条记录（重复导入/多次抽血）：**value 取均值**（保留 3 位小数），
  `unit`/参考范围取当日非空最新值，`abnormal` 取"任一为 True 即 True"，
  若全部为 None 则用 `ref_low/ref_high` 现算；
- 输出严格按日期升序；`limit` 保留最近 N 个点（默认 30，API 上限 200）。

### 2.3 斜率与方向

- 线性回归：`x = 距首日天数`、`y = value`，最小二乘斜率 × 30 = **每 30 天变化量**；
- 方向判定：
  1. `|slope| / |mean| > 2%` → `up` / `down`；
  2. 斜率不显著但序列**单调**且累计变化 ≥3% → 仍判 `up` / `down`
     （2 个点的稀疏数据也能识别方向，避免"6.2→6.5 判成平稳"这种无信息量结论）；
  3. 其余 → `stable`；点数 <2 → `unknown`。

### 2.4 参考范围状态

最新点 vs `ref_low` / `ref_high`：

| status | 含义 |
|---|---|
| `high` | 最新值 > 参考上限 |
| `low` | 最新值 < 参考下限 |
| `normal` | 在参考范围内 |
| `abnormal` | 无参考范围，但该次记录 `abnormal=True` |
| `unknown` | 既无参考范围也无异常标记 |

### 2.5 波动性、异常次数、连续变化

- `std`：总体标准差（`statistics.pstdev`）；`cv = std / |mean|`；
- `abnormal_count`：历史 `abnormal=True` 或超出参考范围的次数；
- `streak`：末尾连续同向变化次数，`+2` = 最近两次连续升高，`-3` = 连续三次下降。

### 2.6 中文解读与风险分级

解读模板（示例为实测输出）：

```
总胆固醇整体呈上升趋势：最新 6.5mmol/L（2026-01-08），高于参考上限 5.2mmol/L；
参考范围 2.8–5.2mmol/L；较首值 6.2 变化 +0.3（+4.8%）；历史异常 2 次。
线性斜率约 +0.082mmol/L/30 天。
```

风险分级（**工程口径，不是医学诊断**）：

| risk_level | 触发条件（摘要） |
|---|---|
| `high` | 参考范围异常 **且**（方向恶化 + 变化≥15% 或连续≥2次 或历史异常≥2次）；或异常 + CV≥0.25 + 异常≥2次 |
| `medium` | 参考范围异常（未达 high）；或方向非平稳且变化≥15% |
| `low` | 其余（含参考范围内平稳） |

`alerts`：按指标关键词（血脂/血糖/血压/尿酸/转氨酶/血红蛋白/体重）给出生活方式与复查建议，
统一措辞为"建议…/必要时就诊"，不输出药物剂量或诊断结论。

### 2.7 常用指标分组（`COMMON_INDICATORS`）

收缩压、舒张压、空腹血糖、总胆固醇、甘油三酯、低密度/高密度脂蛋白、尿酸、血红蛋白、
谷丙/谷草转氨酶、肌酐、体重、白细胞（共 14 组，含别名匹配：`胆固醇→总胆固醇`、
`SBP→收缩压` 等）。批量模式额外纳入"不在常用清单但历史异常"的指标，并过滤
门诊病历/影像结论等非量化条目与复合文本（如 `血压 142/92`）。

---

## 3. API

统一信封 `{RequestId, Code, Message, HostId, Data, Success}`；权限与体检记录一致
（家庭 owner 可读全家；成员绑定账号仅可读本人；否则 403）。

### 3.1 批量趋势

```http
GET /api/v1/records/members/{member_id}/trends?limit=30&categories=血脂,血糖
Authorization: Bearer <patient-token>
```

`Data` 关键字段：

```json
{
  "member_id": "2f0698bd-…",
  "generated_at": "2026-11-20T10:59:18",
  "data_range": {"first_date": "2025-09-20", "last_date": "2026-01-08", "point_count": 9, "indicator_count": 8},
  "indicators": [
    {"item_name": "总胆固醇", "point_count": 2, "latest": 6.5, "unit": "mmol/L",
     "direction": "up", "slope_per_30d": 0.0818, "ref_status": "high", "status": "high",
     "abnormal_count": 2, "cv": 0.0236, "risk_level": "high",
     "interpretation": "总胆固醇整体呈上升趋势：…", "alerts": ["建议减少油炸食品…"], "points": [...]}
  ],
  "abnormal_summary": [
    {"item_name": "总胆固醇", "status": "high", "status_label": "偏高", "latest": 6.5, "unit": "mmol/L", "risk_level": "high", "message": "…"}
  ],
  "abnormal_count": 3,
  "suggestions": ["建议减少油炸食品…", "建议限制高嘌呤食物…", "建议低盐饮食…"],
  "coverage": {"common_indicator_total": 14, "with_data": 8}
}
```

### 3.2 单指标趋势

```http
GET /api/v1/records/members/{member_id}/trends/总胆固醇?limit=30
Authorization: Bearer <patient-token>
```

`item_name` 可 URL 编码（中文）；精确匹配失败退化为包含匹配（`胆固醇 → 总胆固醇`）。
`Data` 含 `matched_item_name` / `point_count` / `unit` / `analysis`（字段同上面 indicator 结构）/
`points[{date,value,unit,abnormal,ref_low,ref_high,samples}]`；无数据时 `point_count=0`、
`analysis.status="no_data"`（HTTP 仍 200，前端可显示"暂无数据"）。

### 3.3 权限与错误

| 场景 | 结果 |
|---|---|
| 未登录 | 401（统一信封 `Code=Unauthorized`） |
| 非本人成员且非家庭 owner | 403（"无权访问该成员档案"） |
| 成员不存在 | 404 |
| member_id 非法 UUID | 400（`RecordsValidationError`） |
| 指标无数据 | 200 + `point_count=0` |

---

## 4. 对话注入

入口：`TCMAgentService._enrich_persona()`（每次对话生成前）→ 读 `trend_service.trend_context(member_id)`。

- 注入内容：**异常指标 Top3 + 变化方向 + 当前异常指标 + 数据范围**，示例：

```
【体检趋势摘要（系统自动统计，仅供问诊参考，不构成诊断）】
- 总胆固醇整体呈上升趋势：最新 6.5mmol/L（2026-01-08），高于参考上限 5.2mmol/L；…历史异常 2 次。
  · 提示：建议减少油炸食品/动物内脏/肥肉，…3 个月后复查血脂。
- 当前异常指标：总胆固醇（偏高）、尿酸（偏高）、收缩压（偏高）。
- 数据范围：2025-09-20 ~ 2026-01-08，共 9 个指标点。
```

- 合并方式：`_prepare_profile()` 中与「健康档案 → 人物画像 → 健康目标/任务」顺序拼接为
  `profile_context`（SystemMessage 注入），steps 追加
  `已加载体检趋势（异常指标 N 项 / 指标 M 项）`；
- 失败安全：读取趋势异常只记 warning，**不注入、不阻塞对话**；无数据（`trend_context={}`）不注入；
- 只读、确定性：注入前不做 LLM 二次总结，避免幻觉与额外 token；对话节点可据此引用
  "胆固醇近两次上升""尿酸偏高"等事实。

实测（demo 账号 `records_demo` / 默认成员王小明）合并后的 steps：

```
已加载人物画像（健康素养中等/风险标签 5）；当前健康目标 5 个/待办任务 5 个（逾期1）；
已加载体检趋势（异常指标 3 项 / 指标 8 项）
```

---

## 5. 实测（demo 数据）

数据：demo 账号 `records_demo@example.com / Demo123456`，默认成员 **王小明**
（`2f0698bd-8067-4e31-b041-bab1aec79660`，13 条体检指标，2 次体检日期）。

### 5.1 单指标「总胆固醇」

```json
{"matched_item_name": "总胆固醇", "point_count": 2, "unit": "mmol/L",
 "points": [
   {"date": "2025-09-20", "value": 6.2, "ref_low": 2.8, "ref_high": 5.2, "abnormal": true},
   {"date": "2026-01-08", "value": 6.5, "ref_low": 2.8, "ref_high": 5.2, "abnormal": true}
 ],
 "analysis": {
   "direction": "up", "slope_per_30d": 0.0818, "change": 0.3, "change_pct": 4.8,
   "status": "high", "cv": 0.0236, "abnormal_count": 2, "risk_level": "high",
   "interpretation": "总胆固醇整体呈上升趋势：最新 6.5mmol/L（2026-01-08），高于参考上限 5.2mmol/L；参考范围 2.8–5.2mmol/L；较首值 6.2 变化 +0.3（+4.8%）；历史异常 2 次。线性斜率约 +0.082mmol/L/30 天。",
   "alerts": ["建议减少油炸食品/动物内脏/肥肉，增加蔬菜与膳食纤维，保持有氧运动；3 个月后复查血脂。"]
 }}
```

### 5.2 批量趋势（王小明）

| 指标 | 点数 | 最新 | 方向 | 斜率/30天 | 风险 | 异常次数 |
|---|---|---|---|---|---|---|
| 总胆固醇 | 2 | 6.5 mmol/L（参考 2.8–5.2） | up | +0.082 | high | 2 |
| 尿酸 | 1 | 486 umol/L（参考 208–428） | unknown | — | medium | 1 |
| 收缩压 | 1 | 138 mmHg（参考 90–130） | unknown | — | medium | 1 |
| 体重/甘油三酯/空腹血糖/血红蛋白/谷丙转氨酶 | 各 1 | 正常范围 | unknown | — | low | 0 |

`abnormal_count=3`，`suggestions` 3 条（降脂/降尿酸/降压），`data_range={2025-09-20 ~ 2026-01-08, 9 点}`。
（注：王小明只有 2 次体检，更多次数的"持续上升"模板需 ≥3 点数据；当前输出为"整体呈上升趋势"。）

### 5.3 权限 / 参数校验（实测）

| 场景 | 实测结果 |
|---|---|
| demo 账号访问自己成员趋势 | 200 + 数据（`abnormal_count=3, indicators=8`） |
| 另一个用户账号（非 owner/非绑定）访问 demo 成员 | **403**（"无权访问该成员档案"） |
| `member_id=not-a-uuid` | **400**（`RecordsValidationError`，统一信封） |
| 单个指标无数据 | 200 + `point_count=0` + `analysis.status="no_data"` |

### 5.4 对话注入（实测）

demo 用户真实发起一轮对话「结合我最近的体检指标趋势，需要注意什么？」：

- 后端日志（生成前）：

```text
INFO [chat_service] [personalization] 已加载健康档案 member=2f0698bd-…: 已加载个人健康档案：过敏2项/用药1项/既往史1项/体检异常7项
INFO [tcm_service] [persona] 已加载人物画像 member=2f0698bd-… version=18
INFO [tcm_service] [trends] 已加载体检趋势 member=2f0698bd-… 异常指标=3 指标数=8
POST /api/v1/chat/generate HTTP/1.1 200 OK  (16.2s)
```

- 合并后的 `profile_context`（脚本直接调用 `_enrich_persona` + `_prepare_profile`，不调 LLM）：

```text
=== merged step ===
已加载人物画像（健康素养中等/风险标签 5）；当前健康目标 5 个/待办任务 5 个（逾期1）；
已加载体检趋势（异常指标 3 项 / 指标 8 项）
=== merged context（1192 字符）===
【体检趋势摘要 -> YES / 健康目标 -> YES / 人物画像 -> YES / 档案 -> YES
```

- 说明：注入的是 SystemMessage 级的 `profile_context`，各节点是否引用取决于节点 prompt 与模型；
  本轮回答偏向"请补充体检单原文"（LLM 未充分利用趋势段），属模型行为而非注入失败——
  日志已证明趋势段在生成前完成加载与合并（详见 6.7 已知限制）。

### 5.5 单元测试

```text
docker exec -w /app zhongyi-backend /app/.venv/bin/python -m unittest tests.test_trends -v
→ Ran 38 tests ... OK

# 回归（确认 records_controller 新增路由未破坏既有档案链路）
docker exec -w /app zhongyi-backend /app/.venv/bin/python -m unittest tests.test_records
→ Ran 42 tests ... OK (skipped=1)
docker exec -w /app zhongyi-backend /app/.venv/bin/python -m unittest tests.test_smoke
→ Ran 6 tests ... OK
```

覆盖：数值解析（5）、日期聚合（3）、斜率/方向（5）、参考范围（2）、波动性（3）、
异常次数/连续变化（1）、中文解读/风险分级/无数据（5）、上下文渲染/指标匹配/建议汇总（5）、
`_prepare_profile` 合并（2）、`_enrich_persona` mock 服务（2）、HTTP API（4：批量/单指标/无数据/未登录）。

---

## 6. 已知限制

1. **数据稀疏**：1 次记录无法判断趋势（`direction=unknown`）；2 次记录只能用"单调性+累计变化"
   辅助判方向，统计置信度低；"近 N 次持续升高"需要 ≥3 个连续同向点。
2. **不同医院参考范围差异**：以每次记录自带的 `ref_low/ref_high` 为准，不做跨院统一；
   若同一指标不同医院范围不同，最新值状态可能受最近一次记录范围影响（引用时请带"参考范围"）。
3. **单位不一致**：同一指标混用单位（如 g/L vs g/dL）时不做换算，序列取最近一次单位，
   数值可能不可比；导入侧应尽量统一单位。
4. **同日多次记录取均值**：可能掩盖日内波动（如早晚血压差）；需要日内波动时应看原始 checkup 明细。
5. **复合指标**：`血压 142/92` 这类文本值无法单值化，批量汇总已排除；请用收缩压/舒张压单项。
6. **风险分级是工程规则**：由阈值/方向/异常次数组合得出，**不是医学风险模型**，
   不能替代医生判断；`alerts` 仅为生活方式建议。
7. **对话注入是只读摘要**：LLM 可能忽略或误读趋势段，回答正确性仍需人工抽检；
   注入内容不包含原始检验单全文（隐私与 token 控制）。

---

## 7. 扩展建议

- **更多指标别名**：在 `COMMON_INDICATORS` 增加分组即可（含 aliases/unit/category）；
- **参考范围统一**：可加"指标标准范围表"配置，把不同医院范围归一（需标注来源）；
- **趋势图数据**：API 已返回 `points`，前端可直接画折线；
- **目标联动**：趋势值与 `health_goals.baseline/current/target` 对比，生成达标进度；
- **异常提醒任务**：`abnormal_summary` 可直接生成 `health_tasks`（复查提醒）；
- **向量/LLM 解读**：可另加"趋势解读 LLM 摘要"（当前刻意保持确定性，避免幻觉与费用）。

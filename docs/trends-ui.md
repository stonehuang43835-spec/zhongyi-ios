# 健康趋势 UI（趋势 Tab / SVG 折线图 / 舌象区域）

> 任务：task-37｜范围：`frontend/src/views/Records/**`、`frontend/public/tongue.html`、`frontend/src/api/**` + 本文档
> 后端接口（task-36，验证期间已上线）：`GET /api/v1/records/members/{id}/trends`、`GET .../trends/{item_name}`
> 约束：只改前端与本文档；不新增依赖（折线图为纯 SVG 自绘）；不改后端/compose。

---

## 1. 档案「健康趋势」Tab

新增 `components/TrendsPanel.tsx`（MemberDossier TabKey `trends`）：

- **异常指标汇总**：异常数量 + 异常指标 chip（含异常次数）+ 后端建议列表；
- **指标卡片**（每个指标一张）：
  - 指标名/分类、最新值 + 单位 + 日期、参考范围、较前方向箭头（↑/↓/→ + 变化百分比）、线性斜率（/30 天）、异常次数、记录次数；
  - **SVG 折线图**：自绘坐标轴（Y 轴数值、X 轴首末日期）、参考范围绿色虚线带、橙色趋势线、数据点（异常点红色，含 `<title>` 悬浮提示）；
  - 点击卡片展开：加载 `GET /trends/{item_name}` 显示详细趋势（大图 260px、序列点列表、斜率/变化百分比、后端解读）；
- **空/降级**：无数据空态；接口 404/未部署时整 Tab 显示「趋势服务暂不可用」+ 重试；
- 图表全部为 SVG，无第三方图表库。

### 1.1 数据归一化（兼容后端实际字段）

| 后端字段 | 前端使用 |
| --- | --- |
| `indicators[]`（`item_name/category/unit/points/ref_low/ref_high`） | 指标卡片与序列 |
| `latest`（也兼容 `latest_value`） | 最新值 |
| `direction`（up/down/stable） | 方向箭头 |
| `change_pct`（也兼容 `change_percent`） | 变化百分比 |
| `slope_per_30d`（也兼容 `slope`） | 斜率文案 |
| `abnormal_count` / `points[].abnormal` | 异常次数/异常点 |
| `abnormal_summary` / 派生 `abnormal_count>0` | 异常指标汇总 |
| `suggestions` | 建议列表 |
| 单指标 `analysis.{points, interpretation, change_pct, slope_per_30d}` | 展开明细（兼容顶层字段） |

---

## 2. 体检表增强

`CheckupsPanel.tsx` 中每个指标名称下方新增：

- `↑/↓/→ 较上次 x%`（来自 trends `direction` + `change_pct`）；
- `异常 N 次`（红色，`abnormal_count>0` 时）；
- 数据在 Tab 挂载时请求一次 trends，失败静默（不显示、不影响体检表原有功能）。

---

## 3. 舌象区域展示（`frontend/public/tongue.html`）

调用 `/api/v1/tongue/analyze` 后，若响应（兼容 `Data` / `data` 包装）含以下字段则展示：

- **区域分析卡片**：`regions`（数组或对象）→ 舌尖/舌中/舌根/舌边特征网格；
- **标记徽标**：`tooth_marks`（齿痕）/ `cracks`（裂纹），支持 bool / 字符串 / 数组 / 对象；
- 无字段时区域卡片保持隐藏，页面与原有分析/证型提示不变。

---

## 4. 截图（docs/）

| 文件 | 说明 |
| --- | --- |
| `trends-ui-tab.png` | 真实后端趋势 Tab：异常指标汇总（总胆固醇/尿酸/收缩压 3 项异常）+ 总胆固醇指标卡（最新 6.50、参考带 2.80–5.20、↑ 较前 4.8%、异常 2 次） |
| `trends-ui-expanded.png` | 点击「总胆固醇」展开：详细趋势图 + 单指标明细（加载 `GET /trends/总胆固醇`） |
| `trends-ui-checkups.png` | 体检表 Tab 指标旁显示「较上次 ↑/↓ x% · 异常 N 次」 |
| `trends-ui-degrade.png` | trends 接口 404（CDP mock）时「趋势服务暂不可用」+ 重试 |
| `tongue-regions-cards.png` | 舌象结果区域分析（舌尖/舌中/舌根/舌边）+ 齿痕/裂纹徽标（CDP mock 响应，后端字段未就绪时前端自动隐藏） |

---

## 5. 验证结果（真实容器 + CDP）

| 项 | 结果 |
| --- | --- |
| 构建/部署 | ✅ `docker compose build frontend` 成功；容器 healthy |
| 页面 | ✅ `/`、`/public`、`/records`、`/tongue.html` 可打开 |
| 真实趋势接口 | ✅ 后端 task-36 已上线：8 项指标、3 项异常（总胆固醇/尿酸/收缩压），数据范围 2025-09-20 ~ 2026-01-08 |
| 折线图 | ✅ 坐标轴/参考带/数据点/趋势线渲染；异常点红色；展开详情正常 |
| 单指标展开 | ✅ `GET /trends/总胆固醇` 返回 analysis，前端展示详细图与解读 |
| 体检表增强 | ✅ 指标旁显示「较上次 ↑ 4.8% / 异常 2 次」 |
| 降级 | ✅ trends 404（mock）显示「趋势服务暂不可用」 |
| 舌象区域 | ✅ mock 响应含 regions/tooth_marks/cracks 时显示区域卡片与徽标；无字段时隐藏（真实接口当前未返回这些字段） |
| 其他 Tab | ✅ 概览/人物画像/健康目标/体检表/时间线回归正常 |
| 对话页 | ✅ 切换家人到李芳、发消息/取消正常 |
| 控制台 | ✅ 最终无 console.error（后端滚动重启时偶发 502 已重测） |

---

## 6. 已知限制

1. **趋势数据稀疏**：demo 多数指标仅 2 个时间点，折线/斜率意义有限；需多次体检后趋势更可靠。
2. **后端舌象 regions 字段未上线**：区域卡片目前只在响应包含 `regions/tooth_marks/cracks` 时显示；截图使用 CDP mock 响应验证 UI，后端就绪后无需改前端。
3. **图表交互有限**：数据点 hover 仅显示 title（日期/值），未做 tooltip/缩放/多指标对比。
4. **参考范围差异**：不同医院参考范围可能不同；趋势图按每次点位自带的 ref_low/ref_high 画带，缺值时不画带。
5. **异常指标汇总**：当前以后端 `abnormal_indicators`/派生异常指标展示，异常次数以 `abnormal_count` 为准（部分指标为 1 次）。
6. **CheckupsPanel 额外请求**：打开体检表 Tab 时会请求一次 trends，失败静默；不影响原有体检表使用。
7. **对话趋势注入**属后端 task-36，前端仅展示；未在对话页额外展示趋势摘要（可选徽标未做，避免挤压 header）。

---

## 7. 改动文件

```
frontend/src/views/Records/MemberDossier.tsx                # 新增「健康趋势」Tab
frontend/src/views/Records/components/TrendsPanel.tsx       # 新增趋势面板（SVG 折线图）
frontend/src/views/Records/components/CheckupsPanel.tsx     # 指标旁趋势摘要
frontend/src/api/modules/records.ts                         # getMemberTrends/getIndicatorTrend + 归一化
frontend/src/api/types/records.types.ts                     # TrendPoint/TrendIndicator/TrendsResult/IndicatorTrendDetail
frontend/public/tongue.html                                 # 区域分析 + 齿痕/裂纹展示
docs/trends-ui.md                                           # 本文档
docs/trends-ui-*.png / tongue-regions-cards.png
```

未改后端/compose/路由与其它页面；未新增依赖。

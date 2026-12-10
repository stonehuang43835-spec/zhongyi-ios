# 西药产品目录与药物相互作用（western-drugs）

> 深挖 ⑨：补齐"云医 = 中医 + 西医"里的**西药产品目录**（openFDA NDC）与**药物相互作用**查询/检查，
> 配合已有点评：`docs/western-medical-knowledge.md`（ICD/说明书/检验）、`docs/clinical-guidelines.md`（WHO 指南）。

- 导入脚本：`zhongyi-agentic/backend/scripts/import_western_drugs.py`
- 服务：`backend/app/src/service/drug_service.py`
- API：`backend/app/src/controller/knowledge_controller.py`（4 个端点）
- 测试：`backend/tests/test_drug_products.py`（25 条）
- 模型：`DrugProduct(drug_products)`、`DrugInteraction(drug_interactions)`

- [1. 数据源与规模](#1-数据源与规模)
- [2. 字段](#2-字段)
- [3. 相互作用抽取口径](#3-相互作用抽取口径)
- [4. API](#4-api)
- [5. 导入命令](#5-导入命令)
- [6. 实测](#6-实测)
- [7. 局限](#7-局限)

---

## 1. 数据源与规模

| 数据集 | 来源 | 表 | 规模 |
|---|---|---|---|
| 西药产品目录 | openFDA NDC Directory `https://api.fda.gov/drug/ndc.json` | `drug_products` | **23,733 条**（目标 ≥20k） |
| 药物相互作用 | 从已导入的 openFDA 药品说明书 `drug_labels.drug_interactions` 文本抽取（DDInter 不可达时的降级方案） | `drug_interactions` | **8,744 条**（目标 ≥500） |

* openFDA NDC：分页 `limit=1000&skip=N`，25 页；全局限速 ≤2 req/s（`NDC_MIN_INTERVAL=0.55`），
  `IncompleteRead`/429/5xx 自动重试 + 失败页补抓 2 轮。
* DDInter（`https://ddinter.scbdd.com`）探测结果：容器内连接超时（HTTP 000），未取得公开下载/API，
  因此按任务约定降级为说明书文本抽取；文档如实注明来源与置信度。
* `data_sources` 登记 2 条（batch=`western-drugs-2026-11`）：
  `openFDA NDC Directory`（record_count=23,733）、
  `openFDA Drug Label Interactions (extracted)`（record_count=8,744，risk_level=medium）。

---

## 2. 字段

### 2.1 `drug_products`

| 字段 | 来源 |
|---|---|
| `brand_name` / `generic_name` | `brand_name` / `generic_name` |
| `ndc` | `product_ndc`（归一：大写、去空格） |
| `manufacturer` | `labeler_name` |
| `dosage_form` / `route` / `strength` | `dosage_form` / `route` 列表拼接 / `active_ingredients` 名称+剂量 |
| `product_type` | `product_type`（HUMAN PRESCRIPTION DRUG 等） |
| `source` | `openfda-ndc` |
| `raw` | product_id/spl_id/application_number/marketing_category/packaging/active_ingredients 精简 JSON |

* 幂等：按 `ndc` 去重（缺失时 brand|generic 兜底）。

### 2.2 `drug_interactions`

| 字段 | 说明 |
|---|---|
| `drug_a` / `drug_b` | 药物对（去盐型后缀、小写、按字母排序存储） |
| `severity` | `major` / `moderate` / `minor` / `unknown`（由文本关键词推断） |
| `description` | 抽取的说明文字段（≤600 字符，优先含两个药名的句子） |
| `mechanism` / `management` | 说明书文本未结构化，暂为空（扩展位） |
| `evidence` | `openfda-label` |
| `source` / `source_url` | `openfda-label` / openFDA label API 链接 |
| `created_at` | 导入时间 |

* 幂等：按 `(drug_a, drug_b)` 无序对去重（同一对只保留首次抽取结果）。

---

## 3. 相互作用抽取口径

1. 词表：`drug_products.generic_name/brand_name` + `drug_labels.drug_name/generic_name`，
   归一后去重（本次 15,451 个药名）；
2. 对每条 `drug_labels.drug_interactions` 文本（本次 915 条有相互作用文本），
   用**预编译正则**一次性匹配文本中出现的药名（排除自身、常见停用词、长度 <4 的词）；
3. 每条说明书最多取 30 个其它药名，按 `(label 药名, other)` 生成无序对；
4. 严重度：匹配位置 ±220 字符窗口内出现
   `major/severe/contraindicated/fatal/life-threatening` → **major**；
   `moderate/monitor/caution/adjust/increase the risk` → **moderate**；
   `minor/mild/minimal` → **minor**；否则 **unknown**；
5. 风险分级（检查 API）：任一对 major → `high`；否则 moderate → `medium`；否则 minor → `low`；无 → `unknown`。

---

## 4. API

统一信封 `{RequestId, Code, Message, HostId, Data, Success}`，只读（除 POST 为无副作用检查）。

| 方法 | 路径 | 说明 |
|---|---|---|
| GET | `/api/v1/knowledge/drugs/products/search?q=&limit=` | 品牌名/通用名/NDC/厂商检索（默认 20，≤100） |
| GET | `/api/v1/knowledge/drugs/products/{ndc}` | 按 NDC 查产品详情（支持忽略连字符/末 8 位容错） |
| GET | `/api/v1/knowledge/drugs/{name}/interactions?limit=` | 某药参与的相互作用（按严重度排序，含 risk_level/免责声明） |
| POST | `/api/v1/knowledge/drugs/check-interactions` | body `{"drugs": ["aspirin","warfarin"]}`（2-20 个），返回两两相互作用、风险分级、免责声明 |

示例：

```bash
curl "http://localhost:7640/api/v1/knowledge/drugs/products/search?q=metformin&limit=3"
curl "http://localhost:7640/api/v1/knowledge/drugs/products/64764-158"
curl "http://localhost:7640/api/v1/knowledge/drugs/aspirin/interactions?limit=5"
curl -X POST "http://localhost:7640/api/v1/knowledge/drugs/check-interactions" \
  -H "Content-Type: application/json" -d '{"drugs":["aspirin","warfarin","omeprazole"]}'
```

> 项目统一信封约定：未找到返回 HTTP 200 + `Code=NotFound`；`drugs` 少于 2 个 → 422。
> 注意与 task-51 的药品说明书接口区分：`/knowledge/drugs/search|{name}` 是**说明书全文**，
> `/drugs/products/*` 是**产品目录**（NDC/品牌/剂型），`/drugs/{name}/interactions` 是**相互作用**。

---

## 5. 导入命令

```bash
# 全部：NDC 25 页（25k 产品）+ 相互作用抽取
docker exec -w /app -e PYTHONPATH=/app zhongyi-backend \
  /app/.venv/bin/python scripts/import_western_drugs.py --all --pages 25

# 分项
docker exec ... scripts/import_western_drugs.py --ndc --pages 25
docker exec ... scripts/import_western_drugs.py --interactions [--limit-interactions 500]
```

参数：`--ndc`、`--interactions`、`--all`、`--pages N`、`--max-pairs-per-label N`、
`--limit-interactions N`。脚本输出 JSON 统计（fetched/rows_built/inserted/skipped/elapsed）。
可重复执行（幂等）：产品按 ndc、相互作用按药对去重。

---

## 6. 实测（2026-11-20，容器内）

### 6.1 导入统计

```text
NDC: fetched=24,000  rows_built=23,733  inserted=23,733  elapsed=351.7s（25 页，含补抓）
相互作用: labels_with_interactions=915  vocabulary=15,451  rows_built=8,744  inserted=8,744  elapsed=88.9s
合计: drug_products=23,733  drug_interactions=8,744
```

### 6.2 API 示例

```text
GET /drugs/products/search?q=metformin → Success, total=3
  - ndc=64764-158 brand=Actoplus Met generic=pioglitazone and metformin hydrochloride TABLET, FILM COATED ORAL
GET /drugs/products/64764-158 → Success
  strength=PIOGLITAZONE HYDROCHLORIDE 15 mg/1; METFORMIN HYDROCHLORIDE 850 mg/1
GET /drugs/aspirin/interactions?limit=5 → Success, total=5, risk=high
  - aspirin + ibuprofen  severity=major（严重）
  - low dose aspirin + naproxen  severity=moderate（中等）
POST /drugs/check-interactions {"drugs":["aspirin","warfarin","omeprazole"]} → Success
  pair_count=3 interaction_count=1 risk=medium risk_counts={"moderate":1}
  - omeprazole + warfarin: moderate（中等）
GET /drugs/products/0000-0000 → HTTP 200 + Code=NotFound；POST drugs=[aspirin] → 422
```

### 6.3 测试

```text
docker exec -w /app zhongyi-backend /app/.venv/bin/python -m unittest tests.test_drug_products
→ Ran 25 tests ... OK
```

覆盖：NDC 归一/解析/多途径/去重、药名归一、严重度推断、药物对构造、说明书文本抽取
（排除自身/max_pairs）、多药组合、风险聚合、序列化、服务层检索/详情/相互作用/检查、
4 个 HTTP API（信封/404/422/免责声明）。

---

## 7. 局限

1. **相互作用非权威数据库**：DDInter 不可达，当前 8,744 条由 openFDA 说明书文本**规则抽取**，
   severity 由关键词推断，**未经药师审核**；不能替代 DDInter/DrugBank/UpToDate 等专业库。
2. **英文数据**：NDC/说明书均为英文原文；中文药名（如"阿司匹林"）暂不能直接匹配，
   需先映射为英文通用名（后续可加中文别名表）。
3. **抽取精度**：说明书文本中的品牌名/复方名可能造成误配（如复方产品、品牌词）；
   部分说明书 drug_interactions 缺失则无对应条目（915/3031 有相互作用文本）。
4. **产品目录完整性**：仅抓取前 25k（openFDA NDC 总记录约 138k）；可按需增加 `--pages` 续抓（幂等）。
5. **无剂量/适应症**：NDC 目录不含适应症与剂量建议；说明书摘要见 `/knowledge/drugs/{name}`。
6. **免责声明**：所有相互作用/检查接口均返回"仅供参考，不能替代药师/医生审核"；临床用药必须遵医嘱。

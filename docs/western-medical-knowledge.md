# 西医知识层（western-medical-knowledge）

> 深挖 ⑦：给中医问诊系统补上**西医知识底座**——ICD-10 编码、openFDA 药品说明书、
> 检验参考范围，并暴露只读检索 API。
>
> 代码：
> - 导入脚本 `zhongyi-agentic/backend/scripts/import_western_data.py`
> - 服务 `backend/app/src/service/western_data_service.py`
> - API `backend/app/src/controller/knowledge_controller.py`（6 个只读端点）
> - 测试 `backend/tests/test_western_data.py`（34 条）
>
> 模型：`Icd10Code(icd10_codes)` / `DrugLabel(drug_labels)` / `LabReferenceRange(lab_reference_ranges)`
> （启动自动建表，`backend/app/src/model/medical_models.py`）。

- [1. 数据源与规模](#1-数据源与规模)
- [2. 字段与入库规则](#2-字段与入库规则)
- [3. API](#3-api)
- [4. 导入命令](#4-导入命令)
- [5. 数据来源登记（data_sources）](#5-数据来源登记data_sources)
- [6. 实测](#6-实测)
- [7. 局限](#7-局限)

---

## 1. 数据源与规模

| 数据集 | 来源 | 表 | 规模 | 许可 / 风险 |
|---|---|---|---|---|
| ICD-10 编码 | WHO ICD-10 2019 browse10 公开浏览接口（英文爬取）+ [chaseliu/ICD-10-CN](https://github.com/chaseliu/ICD-10-CN)（中文名，MIT） | `icd10_codes` | **9,870 条**（1,634 个三字符类目 + 8,236 个亚目） | WHO 公版分类体系（检索展示用途）；MIT（中文映射） |
| 药品说明书 | openFDA Drug Label API（`https://api.fda.gov/drug/label.json`，3 页 × 1,000 条） | `drug_labels` | **3,031 条**（3,000 条抓取 + 团队早前手工导入的 5 条/重复去重后累计；本轮 inserted 2,929 / skipped 71） | openFDA 公开数据（U.S. FDA 公共领域） |
| 检验参考范围 | 项目自建（常用 128 项，按 12 个分类） | `lab_reference_ranges` | **128 条** | 自建通用参考值（非实验室标准） |

ICD-10 覆盖：WHO 2019 版章（22）→ 区段（211）→ 类目（1,634）→ 亚目（8,236），
中文名 1,502 条（来自 chaseliu 数据，其余为英文原名）。数据中 `source` 区分：
`who-icd10-2019`（纯英文）、`who-icd10-2019+icd-10-cn`（中英合并）、`icd-10-cn`（中文补充码）。

---

## 2. 字段与入库规则

### 2.1 `icd10_codes`

| 字段 | 说明 |
|---|---|
| `code` | ICD-10 编码（A00 / A00.0，大写） |
| `name_cn` | 中文名；无中文数据时回退英文原名为展示名 |
| `name_en` | WHO 英文名 |
| `chapter` | 章（中文优先，如「内分泌、营养和代谢疾病」） |
| `category` | 区段（中文优先，如「糖尿病」；英文时如「General symptoms and signs」） |
| `source` | 见上 |

* 幂等：按 `code` 去重；重复执行会**刷新**已存在行的名称/章节/分类（修正数据源变更），不新增重复行。
* WHO 爬取：`JsonGetRootConcepts` + `JsonGetChildrenConcepts?ConceptId=...` 递归章/区段/类目/亚目；
  HTTP 结果缓存在 `/tmp/western_cache`（可用 `--no-cache` 关闭），重跑秒级完成。
* 中文解析：`disease.csv`（code→中文名）+ `diseases.json`（章/区段层级），按**深度**区分章/区段/编码。

### 2.2 `drug_labels`

| 字段 | 来源 |
|---|---|
| `drug_name` | `openfda.brand_name[0]` → `generic_name[0]` → `set_id` |
| `generic_name` / `brand_name` / `manufacturer` | `openfda.*_name[0]` |
| `indications` | `indications_and_usage`（英文原文，截断 ≤20,000 字符） |
| `dosage` | `dosage_and_administration` |
| `warnings` | `warnings`（缺失时 `warnings_and_cautions`） |
| `contraindications` | `contraindications` |
| `interactions` | `drug_interactions` |
| `label_id` | `set_id`（缺失时按名称+厂家+时间生成稳定 hash） |
| `effective_time` | openFDA `effective_time` |
| `raw` | 精简后的 openfda 名称与 set_id（不存整包原文，控体积） |

* 幂等：按 `label_id` 去重；同一 label 多次抓取不重复入库。
* 容错：无任何名称/ID 的记录跳过；长文本截断；openFDA 分页 404/空页自动停止。
* 抓取：`--drugs --drugs-pages 3`，`limit=1000&skip=N`，请求带 `Accept-Encoding: gzip` 解压
  （openFDA 单页原始 JSON 约 30MB+，压缩后显著减小）。

### 2.3 `lab_reference_ranges`

字段：`item_name/item_code/category/unit/ref_low/ref_high/ref_text/gender/age_range/specimen/source`。

12 个分类（128 项）：血常规 22、肝功能 16、肾功能 10、血糖血脂 14、电解质 8、心肌标志物 6、
炎症指标 7、凝血功能 6、甲状腺功能 6、尿常规 15、血气分析 8、其他 10。

* 幂等：按 `(item_name, gender, age_range, specimen)` 去重；
* 性别差异项目（Hb/HCT/RBC/肌酐/尿酸/铁蛋白/ESR/PSA）拆为男/女两行；
* 定性项目（尿蛋白/尿糖/隐血等）`ref_text="阴性"`，无数值范围；
* 校验在导入前执行（缺名/缺码/缺分类/下限>上限/重复 → 拒绝导入）。

---

## 3. API

全部只读、统一信封 `{RequestId, Code, Message, HostId, Data, Success}`，无需登录。

| 方法 | 路径 | 说明 |
|---|---|---|
| GET | `/api/v1/knowledge/icd10/search?q=&limit=` | 编码前缀 / 中文名 / 英文名 / 章 / 区段模糊检索（默认 20，≤100） |
| GET | `/api/v1/knowledge/icd10/{code}` | 按编码查询（`A00`、`A00.0`；支持 `A000→A00.0` 容错） |
| GET | `/api/v1/knowledge/drugs/search?q=&limit=` | 药名/通用名/品牌名/厂家检索，返回摘要（含适应症前 240 字符） |
| GET | `/api/v1/knowledge/drugs/{name}` | 按 `label_id` 或名称查详情（含 indications/dosage/warnings/contraindications/interactions） |
| GET | `/api/v1/knowledge/labs/search?q=&category=&limit=` | 检验项目检索（名称/缩写/分类） |
| GET | `/api/v1/knowledge/labs/{item_name}` | 按项目名查询（精确优先，其次包含；同一项目性别版本返回列表） |

示例：

```bash
curl "http://localhost:7640/api/v1/knowledge/icd10/search?q=%E7%B3%96%E5%B0%BF%E7%97%85&limit=5"
curl "http://localhost:7640/api/v1/knowledge/icd10/E11"
curl "http://localhost:7640/api/v1/knowledge/drugs/search?q=metformin&limit=5"
curl "http://localhost:7640/api/v1/knowledge/labs/search?q=%E8%82%8C%E9%85%90"
```

> 项目统一信封约定：**HTTP 状态通常 200**，业务结果看 `Code`；未找到时 `Code=NotFound, Success=false`
> （与既有 `/knowledge/provenance/{id}` 等接口一致）。参数非法（如 `limit=0`）仍由 FastAPI 返回 422。

---

## 4. 导入命令

容器内（backend 镜像已含依赖；无需重建镜像）：

```bash
# 全部导入（ICD 爬取约 1-3 分钟，首次；有缓存后秒级）
docker exec -w /app -e PYTHONPATH=/app zhongyi-backend \
  /app/.venv/bin/python scripts/import_western_data.py --all

# 分项
docker exec -w /app -e PYTHONPATH=/app zhongyi-backend \
  /app/.venv/bin/python scripts/import_western_data.py --icd10 [--skip-who] [--limit-icd 500]
docker exec -w /app -e PYTHONPATH=/app zhongyi-backend \
  /app/.venv/bin/python scripts/import_western_data.py --drugs --drugs-pages 3
docker exec -w /app -e PYTHONPATH=/app zhongyi-backend \
  /app/.venv/bin/python scripts/import_western_data.py --labs
```

参数：`--all/--icd10/--drugs/--labs`、`--drugs-pages N`、`--skip-who`、`--limit-icd N`、
`--no-cache`、`--who-workers N`（默认 12）。脚本打印 JSON 统计（`inserted/skipped/metadata_updated/elapsed`）。

> 说明：容器内跑脚本需 `PYTHONPATH=/app`（脚本位于 `/app/scripts`，默认 sys.path 不含 `/app`）。
> 若直连数据库（不经过 backend 进程），设置 `POSTGRESQL_HOST=postgres` 等环境变量即可。

---

## 5. 数据来源登记（data_sources）

脚本会为每类数据 upsert 一条 `data_sources`（按 `name + batch` 幂等）：

| name | dataset | license / note |
|---|---|---|
| `WHO ICD-10 2019 + chaseliu/ICD-10-CN` | `icd10` | WHO 公版分类；ICD-10-CN MIT；编码仅检索展示 |
| `openFDA Drug Label (drug/label)` | `drugs` | openFDA 公开数据；英文原文；不构成用药建议 |
| `Lab Reference Ranges (self-built)` | `labs` | 自建通用参考；非实验室标准 |

查询：`GET /api/v1/knowledge/provenance`（既有接口会列出这些记录及 `record_count`）。

---

## 6. 实测

### 6.1 导入统计

| 数据 | 结果 |
|---|---|
| ICD-10 | `rows_built=9,870`，`inserted=9,870`，重复执行 `inserted=0/metadata_updated=…`（幂等 + 元数据刷新） |
| openFDA 药品 | `fetched=3,000`（3 页×1,000），`rows_built=3,000`，`inserted=2,929`，`skipped=71`；表内合计 **3,031 行**（含团队早前手工导入的 5 条） |
| 检验参考范围 | `rows_built=128`，`inserted=128`，`inserted=0`（二次幂等） |
| data_sources | 3 条：icd10=9,870 / drugs=3,000 / labs=128 |

ICD 数据分布：`who-icd10-2019+icd-10-cn` 1,338 + `who-icd10-2019` 8,368 + `icd-10-cn` 164 = **9,870**；
中文名 1,502 条。示例：`E11 → 非胰岛素依赖型糖尿病 / Type 2 diabetes mellitus / 糖尿病 / 内分泌、营养和代谢疾病`。

### 6.2 测试

```text
docker exec -w /app zhongyi-backend /app/.venv/bin/python -m unittest tests.test_western_data
→ Ran 34 tests ... OK
```

覆盖：ICD 编码归一/WHO 标签解析/中文树层级/中英合并/去重排序、openFDA 字段映射/截断/
缺字段/非 dict 容错/按 label_id 去重、检验表 100-150 项与校验、序列化、服务层检索（ICD/药品/检验/分类/统计）、
6 个 HTTP API（成功/未找到信封/参数校验）。

### 6.3 关键 bug 修复记录

初版服务误用 `sqlalchemy.select` 搭配 SQLModel `AsyncSession.exec`，导致返回 `Row` 而非模型对象，
API 报 `InternalError: code` / `item_name`；改为 `from sqlmodel import select` 后恢复。
同时修正了 WHO 并发结果与输入顺序对齐、中文树章/区段按深度识别（此前部分指标 chapter/category 串位）。

---

## 7. 局限

1. **编码仅检索展示**：ICD-10 数据用于检索、展示与互操作映射的起点，**不构成病案编码建议**；
   临床编码需编码员按当地规范与完整病历确定（ICD-10-CM/国家临床版可能更细）。
2. **药品为英文原文**：openFDA 是英文说明书摘要，未做中文翻译/剂量换算；**不构成用药建议**，
   处方与剂量必须遵医嘱；中成药/国内药品说明书不在 openFDA 覆盖范围。
3. **检验参考范围非标准**：自建通用成人参考值，不同实验室方法学/仪器/人群参考区间不同；
   仅用于检索与科普展示，不能替代检验报告或用于诊断；儿童/孕期等特殊人群需专用范围
   （表中 `age_range` 字段已预留）。
4. **数据规模受网络影响**：openFDA 单页原始 JSON 30MB+，国际链路慢时抓取耗时较长；
   脚本支持 gzip、分页、缓存与幂等重跑，可分批导入。
5. **中文覆盖有限**：chaseliu 数据约 1,500 条中文名，其余编码显示英文名；可后续补齐中文映射。
6. **未做向量化**：当前仅结构化检索（ILIKE/精确），未接入 Qdrant 语义检索；可作为后续扩展。
7. **无鉴权**：6 个 API 为公开只读接口（与既有中医知识 API 一致），如需限流可在路由层加中间件。

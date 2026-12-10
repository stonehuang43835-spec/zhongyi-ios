# 数据来源与许可（Provenance）登记

> 目的：把本项目知识库的**数据来源、许可协议、版权风险、实际行数、导入批次/脚本**登记成可查询、可审计的数据，并给出商用前的替换与合规清单。
> 实现：`backend/app/src/model/provenance_models.py::DataSource`（表 `data_sources`） + `backend/scripts/register_data_sources.py`（幂等登记） + `GET /api/v1/knowledge/provenance`（只读 API）。
> 配套文档：数据导入细节与字段映射见 [`knowledge-import.md`](./knowledge-import.md)。

---

## 1. 结论速览

| 数据 | 实际行数 | 风险 | 商用结论 |
|---|---|---|---|
| LingYi 知识库（代码/清洗规则） | 导入 herbs+prescriptions = **2469** | 🟢 low | Apache-2.0，保留 NOTICE 可用 |
| 公版古籍文本（LingYi 清洗版） | classic_texts **5034** | 🟢 low | 原文公版；ctext 整理成果再分发条款需复核 |
| jobkoko/tcm-database（方剂） | 来源 **1833** 首（本库实际 prescriptions 1855） | 🔴 high | **不可直接商用，必须替换/授权** |
| 2015 年版《中国药典》（本草字段） | 来源 **581** 味（本库实际 herbs 614） | 🔴 high | **不可直接商用，必须替换/授权** |
| 自建 ICD-10 常用编码映射 | **127** 条 | 🟢 low | WHO 公开编码体系，自建映射，可用 |
| APIYI bge-m3 向量（Qdrant） | tcm_classics **5034** 点 | 🟢 low | 向量不改变版权；APIYI 条款与 bge-m3 MIT 需法务复核 |

> 一句话：**古籍可商用（注意底本声明），本草/方剂在替换掉无许可/有版权来源之前不可商用。**

---

## 2. 数据来源清单（登记内容）

登记脚本以 `(name, batch)` 为天然键幂等写入，`batch` 默认 `lingyi-import-2026-11`（可用 `--batch` 覆盖）。每条记录字段：

| 字段 | 含义 |
|---|---|
| `name` | 来源名称（与下表一致） |
| `dataset` | 归属数据域：knowledge / classics / formulas / herbs / icd / vectors |
| `source_url` | 上游地址 |
| `license` | 许可/版权状态摘要 |
| `risk_level` | `low` / `medium` / `high` / `unknown` |
| `note` | 风险说明、实际行数与使用限制 |
| `record_count` | 行数（LingYi/古籍/向量为**实时查询**的行数；jobkoko/药典为来源声明数） |
| `batch` | 导入批次（如 `lingyi-import-2026-11`） |
| `imported_by` | `backend/scripts/register_data_sources.py` |
| `imported_at` | 登记/更新时间 |

### 2.1 六条登记记录

1. **LingYi 中医知识库（代码/清洗规则）** — dataset=`knowledge`，`https://github.com/gstaryu/LingYi`，license=`Apache-2.0`，risk=`low`，record_count=herbs+prescriptions 实时值（2469）。
2. **公版古籍文本（LingYi 清洗版）** — dataset=`classics`，`https://github.com/gstaryu/LingYi/tree/master/TCM_data`，license=`Public Domain（原文）；ctext.org 整理成果再分发条款待核`，risk=`low`，record_count=classic_texts 实时值（5034）。
3. **jobkoko/tcm-database（方剂数据）** — dataset=`formulas`，`https://github.com/jobkoko/tcm-database`，license=`无 LICENSE 文件（默认保留所有权利）`，risk=`high`，record_count=1833。
4. **2015 年版《中国药典》（本草字段）** — dataset=`herbs`，`https://www.chp.org.cn/`，license=`受版权保护（国家药典委员会），未获授权`，risk=`high`，record_count=581。
5. **自建 ICD-10 常用编码映射** — dataset=`icd`，`https://icd.who.int/`，license=`ICD-10 由 WHO 公开发布；本映射自建，不含 SNOMED CT/CPT`，risk=`low`，record_count=127（数据文件：`backend/app/src/clinical/data/icd10_common.json`）。
6. **APIYI bge-m3 向量（Qdrant tcm_classics）** — dataset=`vectors`，`https://api.apiyi.com/v1/models`，license=`APIYI 服务协议 / BAAI bge-m3（MIT）待法务复核`，risk=`low`，record_count=Qdrant `points_count` 实时值（5034）。

---

## 3. 风险分级定义

| 等级 | 含义 | 处置 |
|---|---|---|
| `low` | 公版/宽松许可（Apache-2.0、Public Domain、WHO 公开编码），或有明确可核许可 | 保留许可声明即可使用 |
| `medium` | 原文公版但第三方整理成果权利/ToS 不明确（如 ctext 数字化版本） | 商用前法务/合规确认，或改用可授权底本 |
| `high` | 无许可证（默认保留所有权利）或明确受版权保护的数据 | **禁止直接商用**，必须替换或取得授权 |

当前 6 条中：`high` = 2（jobkoko 方剂、2015 药典），其余 4 条为 low。

---

## 4. 替换方案（高风险数据怎么换）

### 4.1 替换范围

| 数据 | 是否必须替换 | 替换对象建议 |
|---|---|---|
| 方剂（prescriptions 1855，其中约 1833 首来自 jobkoko） | **必须** | ①《中国药典》授权方剂数据；②国家/省级中医药数据中心授权数据集；③购买商业中医方剂库；④组织持证中医师按教材/经典重写并逐条审核 |
| 本草（herbs 614，其中约 581 味字段来自 2015 药典） | **必须** | ①药典委员会授权（如已购买药典电子版授权）；②国家级中医药科学数据平台授权数据；③自建并由执业中药师复核 |
| 古籍文本（classic_texts 5034） | 视商用形态 | 原文公版可保留；若直接再分发 ctext 整理文本，建议改用可授权点校本或自行点校，并注明底本 |
| ICD-10 映射（127） | 否 | 自建低风险；如对外发行需保留 WHO 编码声明与免责声明 |
| 向量（Qdrant 5034 点） | 随源数据 | 源数据替换后重新生成向量（脚本 `import_classics_vectors.py`） |

### 4.2 替换流程（可回滚）

1. **准备新数据源**：确认书面授权/许可，落到与 LingYi SQLite 等价的中间格式，或直接写 JSON/CSV。
2. **回滚旧数据（只删本批次来源，不动账号/业务数据）**：

   ```powershell
   docker exec zhongyi-backend /app/.venv/bin/python /tmp/import_lingyi_knowledge.py `
     --sqlite /tmp/lingyi/storage/patient_profiles.db --tcm-dir /tmp/lingyi/TCM_data `
     --pg-dsn postgresql://zhongyi:zhongyi_2026@postgres:5432/zhongyi_db --rollback
   # 古籍只删 source_url LIKE 'lingyi://%' 的行；本草/方剂按 LingYi 源 name 列表删除
   ```

3. **按新数据源改写导入脚本**：复用 `import_lingyi_knowledge.py` 的字段映射与幂等逻辑（见 `knowledge-import.md` 第 3 节），替换读源部分；保持 `name` 天然键/`(title, md5(content))` 去重策略。
4. **重新导入并核对**：`/api/v1/knowledge/stats` 行数、抽样中文内容、`/api/v1/knowledge/provenance` 风险清单。
5. **更新登记**：改 `register_data_sources.py` 中对应记录（license/source_url/risk_level/record_count），`--batch` 用新批次名（如 `licensed-2027-01`）重新登记，保留旧批次记录作为审计历史。
6. **重新生成向量**：`import_classics_vectors.py --recreate`。

### 4.3 登记数据自身的清理

```sql
-- 删除某个批次的登记（审计上不建议物理删除，建议保留历史批次）
DELETE FROM data_sources WHERE batch = 'lingyi-import-2026-11';
```

---

## 5. 商用前 Checklist

- [ ] 法务确认：LingYi Apache-2.0 合规（保留 LICENSE/NOTICE、标注修改）。
- [ ] **替换 jobkoko 方剂数据**（或取得无许可数据的书面授权）。
- [ ] **替换 2015 药典本草字段**（或取得药典电子数据授权）。
- [ ] 古籍：确认 ctext 整理成果再分发许可，或改用可授权点校本；页面/文档注明底本与来源。
- [ ] ICD-10：保留 WHO 编码声明、本项目自建声明与免责声明；不用于医保结算/法律用途。
- [ ] 向量：确认 APIYI 服务条款允许该用途、bge-m3（MIT）合规；不把 embedding 当版权规避手段。
- [ ] 数据质量：高风险表替换后由持证中医师抽样复核（重点：性味归经、配伍禁忌、用法用量）。
- [ ] 免责声明：产品内保留“仅供健康咨询参考，不构成诊疗建议；处方须由执业医师开具”。
- [ ] 合规审计：`GET /api/v1/knowledge/provenance` 能列出全部来源、风险与行数，且无 `high` 风险项残留（或已标注“内部评测用”）。
- [ ] 变更留痕：新批次登记写入 `data_sources`，旧批次保留。

---

## 6. 运行与验证

### 6.1 环境前提

`data_sources` 表由后端启动时 `create_db_tables()` 依据 `model/provenance_models.py` **自动创建**（`checkfirst=True`，不删改既有表）。若容器里还是旧代码，需要：

```powershell
# 把新增/修改文件同步进容器后重启（容器无挂载）
docker cp backend/app/src/model/provenance_models.py zhongyi-backend:/app/app/src/model/provenance_models.py
docker cp backend/app/src/controller/knowledge_controller.py zhongyi-backend:/app/app/src/controller/knowledge_controller.py
docker cp backend/scripts/register_data_sources.py zhongyi-backend:/tmp/register_data_sources.py
docker cp backend/tests/test_provenance.py zhongyi-backend:/app/tests/test_provenance.py
# 在容器 model/__init__.py 末尾追加：from .provenance_models import DataSource
docker restart zhongyi-backend
```

### 6.2 登记（幂等）

```powershell
# 预演：查实时行数 + 打印清单，不写库
docker exec zhongyi-backend /app/.venv/bin/python /tmp/register_data_sources.py `
  --pg-dsn postgresql://zhongyi:zhongyi_2026@postgres:5432/zhongyi_db `
  --qdrant-url http://qdrant:6333 --dry-run

# 正式登记（可重复执行，按 name+batch 更新/插入）
docker exec zhongyi-backend /app/.venv/bin/python /tmp/register_data_sources.py `
  --pg-dsn postgresql://zhongyi:zhongyi_2026@postgres:5432/zhongyi_db `
  --qdrant-url http://qdrant:6333
```

### 6.3 查询 API（只读、统一信封）

```bash
# 列表 + 风险汇总
curl http://localhost:7640/api/v1/knowledge/provenance
# 风险过滤
curl "http://localhost:7640/api/v1/knowledge/provenance?risk_level=high"
# 单条详情
curl http://localhost:7640/api/v1/knowledge/provenance/<uuid>
```

响应 `Data` 结构：

```json
{
  "items": [{"id": "…", "name": "…", "dataset": "…", "license": "…",
             "risk_level": "high", "record_count": 1833, "batch": "lingyi-import-2026-11",
             "imported_by": "backend/scripts/register_data_sources.py", "imported_at": "…"}],
  "count": 6,
  "summary": {"total": 6, "by_risk": {"high": 2, "medium": 0, "low": 4, "unknown": 0},
              "by_dataset": {"knowledge": 1, "classics": 1, "formulas": 1, "herbs": 1, "icd": 1, "vectors": 1},
              "total_records": 15078},
  "filter": {"risk_level": null}
}
```

### 6.4 测试

```powershell
docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_provenance -v
docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_knowledge_api -v
```

测试分层：纯函数测试（不连库/不依赖服务）+ API 冒烟（服务不可达或路由未部署时 `skipTest`，不会误报失败）。

### 6.5 本次实测结果（2026-11-20）

```
# 登记脚本（容器内，首次 / 重跑）
登记完成：新增 6 / 更新 0，data_sources 现有 6 条。
登记完成：新增 0 / 更新 6，data_sources 现有 6 条。   ← 幂等

# data_sources（psql）
                   name                   |  dataset  | risk_level | record_count |         batch
------------------------------------------+-----------+------------+--------------+-----------------------
 2015 年版《中国药典》（本草字段）        | herbs     | high       |          581 | lingyi-import-2026-11
 jobkoko/tcm-database（方剂数据）         | formulas  | high       |         1833 | lingyi-import-2026-11
 APIYI bge-m3 向量（Qdrant tcm_classics） | vectors   | low        |         5034 | lingyi-import-2026-11
 LingYi 中医知识库（代码/清洗规则）       | knowledge | low        |         2469 | lingyi-import-2026-11
 公版古籍文本（LingYi 清洗版）            | classics  | low        |         5034 | lingyi-import-2026-11
 自建 ICD-10 常用编码映射                 | icd       | low        |          127 | lingyi-import-2026-11

# GET /api/v1/knowledge/provenance
status 200 Success True Code Success Message 已返回 6 条数据来源登记
count 6
summary {"total": 6, "by_risk": {"high": 2, "medium": 0, "low": 4, "unknown": 0},
         "by_dataset": {"herbs": 1, "formulas": 1, "vectors": 1, "knowledge": 1, "classics": 1, "icd": 1},
         "total_records": 15078}

# GET /api/v1/knowledge/provenance/{id}
status 200 Success True Data.name 2015 年版《中国药典》（本草字段） risk high

# GET /api/v1/knowledge/provenance?risk_level=high
count 2

# 非法 UUID / 不存在 UUID
status 200 Success False Code BadRequest Message source_id 必须是合法 UUID: not-a-uuid
status 200 Success False Code NotFound  Message 未找到数据来源: 00000000-…

# OpenAPI
['/api/v1/knowledge/provenance', '/api/v1/knowledge/provenance/{source_id}']

# 容器内 unittest
docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_provenance -v
Ran 15 tests ... OK
docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_knowledge_api -v
Ran 10 tests ... OK
```

> 说明：业务错误（400/404）沿用项目统一信封风格，HTTP 状态仍为 200、`Code` 表示错误类型；与 `/capability` 等现有接口一致。

---

## 7. 已知限制

1. `record_count` 中 jobkoko 方剂（1833）与药典本草（581）是**来源声明数**，不是当前表行数（表内为 1855/614，差额来自补充整理）；LingYi/古籍/向量条目为实时查询行数。
2. `source_url` 只记录到上游仓库/机构，未逐条记录单条知识的出处；若未来需要条级 provenance，需在 `herbs`/`prescriptions` 增加 `source_ref` 字段并回填。
3. ctext.org 整理成果的授权状态无法从代码侧确认，标记为“待核”，需要法务/数据采购确认。
4. README 第 7/8 节（快速开始 / 运行示例截图）不涉及数据风险描述，故本次未改 README；数据风险以本文档 + provenance API 为准。

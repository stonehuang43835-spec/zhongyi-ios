# 医学检索集成：病证 / 西医向量集合 + 疾病·药品·检验工具

> 目标：把 task-50（病-证-症-方药知识图谱）、task-51（ICD-10 / openFDA 药品说明书 / 检验参考）
> 导入的结构化医学知识，接进「语义检索 + 对话工具」链路，使通用对话可以回答
> 「消渴有哪些证型」「二甲双胍说明书禁忌」「肌酐正常范围」这类问题，并做到：
> **数据未就绪时逐级降级、不阻塞对话、不破坏既有 RAG 协议。**

---

## 1. 一句话结论

| 问题 | 结论 |
|---|---|
| 向量集合 | `tcm_diseases`（疾病/证型/关系文档）、`western_medical`（ICD-10/药品说明书/检验参考） |
| 怎么建 | `backend/scripts/import_medical_vectors.py`：从 PG 结构化表生成文档 → bge-m3 embedding → Qdrant（幂等 uuid5、可 `--rebuild`） |
| 怎么检索 | `knowledge_service.search_medical_terms(query, collections, top_n=5)`：多集合向量召回 → 合并去重 → `bge-reranker-v2-m3` 重排 |
| 对话集成 | `respond_to_general_query`：命中疾病/药品/检验意图词时检索并注入 system prompt，steps 标注 `医学病证库检索: 命中 N` / `西医知识检索: 命中 N` |
| 工具 | `tcm_disease_lookup(name)`、`western_drug_lookup(name)`、`lab_reference_lookup(item)`（只读 DB，加入 `MEDICAL_TOOLS`，可被 tool-calling 自主调用） |
| 数据未就绪 | 表不存在/集合为空/embedding 失败/rerank 失败 → 返回空或结构化错误，steps 标注「未命中/失败（降级为通用回答）」，对话正常继续 |
| 前端 | 无改动；沿用既有 steps 与 tool-calling SSE 步骤事件 |

---

## 2. 数据链路

```
task-50 导入 ──► PG: diseases / syndromes / medical_relations
task-51 导入 ──► PG: icd10_codes / drug_labels / lab_reference_ranges
                         │
        import_medical_vectors.py（按表存在性读取，缺表跳过）
                         │  文档文本 + payload{type,name,content,source}
                         ▼
      Qdrant: tcm_diseases / western_medical（bge-m3, 1024 维, Cosine）
                         │
   knowledge_service.search_medical_terms()
     ├─ embed_query_text(query)（Redis 缓存 7d）
     ├─ 各集合 points/search TopK（合并去重）
     ├─ rerank_classics()（bge-reranker-v2-m3，失败回落向量分）
     └─ topN ≤ 5
                         │
   general handler
     ├─ 意图门控：疾病/证型 → tcm_diseases；药品/ICD/检验 → western_medical
     ├─ 命中：注入 system prompt（含来源类型与免责声明），steps 标注命中数
     └─ 未命中/失败：steps 标注降级，继续普通回答
                         │
   tool-calling（RAG_TOOL_AGENT=1 且命中工具意图词）
     └─ tcm_disease_lookup / western_drug_lookup / lab_reference_lookup（只读 DB）
```

---

## 3. Qdrant 集合与 schema

### 3.1 `tcm_diseases`（中医病证）

| payload 字段 | 说明 |
|---|---|
| `type` | `disease` / `syndrome` / `relation` |
| `name` | 疾病名 / 证型名 / `source_type:source_name`（关系文档） |
| `content` | 可检索文本（≤1200 字） |
| `source` | 数据来源（`tcm-kg-v2` / `syndromes` / `self-built` 等） |
| `category` | 分类（疾病/证型） |
| `pattern_count` | 疾病文档的常见证型数 |

文档示例：

```
疾病：消渴；分类：内科；常见证型：肺热津伤、胃热炽盛；常见症状：多饮、多食、多尿；
常用方：消渴方、玉女煎；常用中药：天花粉、麦冬；简介：以多饮多食多尿为主症；别名：消瘅
```

```
证型：肺热津伤；分类：脏腑辨证；主要症状：口渴多饮、口干舌燥；治则：清热润肺、生津止渴；
常用方：消渴方；简介：消渴上消证
```

### 3.2 `western_medical`（西医知识）

| payload.type | name | content 示例 |
|---|---|---|
| `icd10` | 编码（如 `E11`） | `ICD-10：E11 2型糖尿病；英文名：Type 2 diabetes；分类：内分泌；章节：IV` |
| `drug_label` | 药品名/通用名 | `药品：metformin；通用名：…；适应症：type 2 diabetes…；禁忌：renal impairment…；警告：lactic acidosis…` |
| `lab` | 检验项目 | `检验项目：肌酐；项目代码：CREA；分类：肾功；参考范围：44–106 μmol/L；标本：血清` |

- 向量：bge-m3（1024 维，Cosine），与 `tcm_classics` 一致；
- point id：`uuid5(namespace, "collection|type|name")`，**幂等**；重复执行只覆盖同一点；
- payload 索引：`type`、`name`（keyword，便于过滤）。

---

## 4. 构建 / 增量重建

脚本：`backend/scripts/import_medical_vectors.py`（容器内运行，可直连 `postgres:5432`、`qdrant:6333`）。

```bash
# 1) 部署脚本
docker cp zhongyi-agentic/backend/scripts/import_medical_vectors.py zhongyi-backend:/tmp/

# 2) 全量重建（先删两个集合再建；消耗 embedding 额度）
docker exec zhongyi-backend /app/.venv/bin/python /tmp/import_medical_vectors.py \
  --pg-dsn postgresql://zhongyi:zhongyi_2026@postgres:5432/zhongyi_db \
  --only all --rebuild

# 3) 只导中医病证 / 只导西医（前置任务分批完成时）
docker exec zhongyi-backend /app/.venv/bin/python /tmp/import_medical_vectors.py \
  --pg-dsn ... --only tcm --limit 500
docker exec zhongyi-backend /app/.venv/bin/python /tmp/import_medical_vectors.py \
  --pg-dsn ... --only western

# 4) 只看会生成多少文档（不写 Qdrant）
docker exec zhongyi-backend /app/.venv/bin/python /tmp/import_medical_vectors.py \
  --pg-dsn ... --dry-run

# 5) 增量补数据（跳过已存在 point，不重复 embedding；前置任务陆续完成时用）
docker exec zhongyi-backend /app/.venv/bin/python /tmp/import_medical_vectors.py \
  --pg-dsn ... --only western --skip-existing

# 6) 导入后自测检索
docker exec zhongyi-backend /app/.venv/bin/python /tmp/import_medical_vectors.py \
  --pg-dsn ... --only all --query "消渴有哪些证型"
```

参数：`--only all|tcm|western|drugs`、`--limit N`（每张源表上限）、`--batch-size`、`--concurrency`、
`--rebuild`、`--skip-existing`、`--dry-run`、`--query/--top-k`；表不存在/列为空会打印 `[skip]` 并继续。
（`--only drugs` 只补 openFDA 药品说明书，避免重复 embedding 已入库的 ICD/检验文本。）

> 增量场景：前置导入任务重复执行是幂等的（按 name/code），本脚本再跑一次即覆盖同点；
> 换 embedding 模型需 `--rebuild`，并建议清 Redis 检索缓存：
> `docker exec zhongyi-redis redis-cli EVAL "local ks=redis.call('keys','tcm:rag:*'); if #ks>0 then return redis.call('del',unpack(ks)) end return 0" 0`

---

## 5. 检索 API（knowledge_service）

```python
items = await knowledge_service.search_medical_terms(
    "消渴有哪些证型",
    collections=["tcm_diseases", "western_medical"],  # None=默认两个集合；[] 表示空
    top_n=5,
)
# [{
#   "collection": "tcm_diseases", "type": "disease", "name": "消渴",
#   "content": "疾病：消渴；常见证型：…", "source": "tcm-kg-v2",
#   "score": 0.82, "rerank_score": 0.95, "cached": False,
# }, ...]
```

- 环境变量：`QDRANT_TCM_DISEASES_COLLECTION`、`QDRANT_WESTERN_MEDICAL_COLLECTION`、
  `QDRANT_MEDICAL_COLLECTIONS`（逗号分隔默认集合）、`RAG_MEDICAL_TIMEOUT`（handler 侧整体预算）；
- 复用既有 embedding 缓存（7d）与 rerank 配置（`RAG_RERANK` 等）；
- 任一步失败只记 debug 并返回空/向量序，**不抛异常**。

---

## 6. 对话接入（general handler）

```python
targets = _medical_retrieval_targets(query)     # 疾病/证型 -> tcm_diseases；药品/检验 -> western_medical
if targets:
    items, status = await _retrieve_medical(query, targets)   # wait_for(RAG_MEDICAL_TIMEOUT)
    if status == "ok":
        for collection in targets:
            hits = [i for i in items if i["collection"] == collection]
            steps.append("医学病证库检索: 命中 N 条（来源: Qdrant tcm_diseases）" 或
                         "西医知识检索: 命中 N 条（来源: Qdrant western_medical）" 或
                         "...: 未命中（降级为通用回答）")
        system_prompt += "【医学结构化知识…】" + 格式化条目
```

- 意图词（节选）：疾病/病证/病名/证型/证候/辨证/主症，药品/药物/西药/说明书/适应症/副作用/
  不良反应/相互作用/剂量，检验/化验/参考值/参考范围/正常范围/肌酐/血糖/…；
- **按类型过滤**：命中药品/检验/ICD 意图时，`search_medical_terms` 会给 `western_medical`
  加 Qdrant payload 过滤（`type in [drug_label] / [lab] / [icd10]`），避免上万条 ICD 文本
  淹没药品/检验结果；按类型过滤后候选很少（≤6）时直接按向量分返回（不做 rerank），
  阈值放宽为 `RAG_MEDICAL_MIN_SCORE_TYPED`（默认 0.35），未过滤时用 `RAG_MEDICAL_MIN_SCORE`
  （默认 0.55）；
- 上下文里明确声明来源类型与限制：药品说明书为英文原文摘要、检验参考范围因实验室而异，
  **仅供阅读参考，不构成诊疗/用药建议**；
- 同时命中工具意图时，先注入检索上下文，再走 tool-calling（工具可进一步查结构化数据）；
- 空结果 / 超时 / 异常：steps 标注降级，system prompt 里提示"知识库未命中，请如实说明"，
  普通回答继续。

---

## 7. 工具（medical_tools.py）

| 工具 | 输入 | 数据源 | 返回 |
|---|---|---|---|
| `tcm_disease_lookup` | `name` | `diseases` + `syndromes` + `medical_relations`（只读） | `diseases[{patterns,symptoms,prescriptions,herbs}]` / `syndromes[{...}]` |
| `western_drug_lookup` | `name` | `drug_labels`（只读） | `items[{indications,contraindications,warnings,interactions,dosage}]` |
| `lab_reference_lookup` | `item` | `lab_reference_ranges`（只读） | `items[{ref_text,ref_low,ref_high,unit,specimen,...}]` |

- 三者均加入 `MEDICAL_TOOLS`，与既有 4 个工具一起绑定到 tool-calling；
- **中文名 → 库内标准名兜底**：tcm-kg-v2 节点为英文（如 `Wasting-thirst`），openFDA 药品为
  英文名（如 `metformin`）。工具在 PG 直接 ILIKE 未命中时，会先用对应 Qdrant 集合做向量检索
  （绕过 rerank，按 `type` 过滤取最高向量分的实体名），再用该标准名回查 PG 关系；
  例：`消渴` → `Wasting-thirst` → 返回其常见证型/症状/中药；
- 只读 SELECT，不写库；异常/表不存在 → `{"ok": false, "error": "...尚未导入..."}`，不抛错；
- 未命中 → `{"ok": true, "found": false, "count": 0, "hint": ...}`；
- 结果带 `disclaimer`；工具执行前后通过 `on_step` 实时 SSE 展示（见 `docs/tool-streaming.md`）。

---

## 8. 降级矩阵

| 故障点 | 行为 |
|---|---|
| 前置表不存在/为空（task-50/51 未完成） | import 脚本 `[skip]`；工具返回 `ok=false` 说明未导入；对话检索未命中 → steps 降级 |
| Qdrant 集合不存在（404） | `search_medical_terms` 该集合返回空，另一集合结果照常使用 |
| embedding 未配置/失败/超时 | 返回 `[]`，steps「医学知识检索: 超时/失败（已降级为通用回答）」 |
| rerank 失败 | 回落向量分顺序 |
| 药品/检验意图但集合内无该类文档 | payload.type 过滤后候选为空 → steps「未命中（降级为通用回答）」，工具返回 `found=false` |
| 医学检索超时（`RAG_MEDICAL_TIMEOUT` 默认 6.5s） | `asyncio.wait_for` 取消，steps 降级，普通回答继续 |
| 工具 DB 异常 | 结构化错误 ToolMessage，tool-calling 继续 |
| 前端未升级 | 沿用既有 steps / 自定义步骤事件协议，无前端改动 |

---

## 9. 测试

```bash
docker cp zhongyi-agentic/backend/tests/test_medical_retrieval.py zhongyi-backend:/app/tests/
docker cp zhongyi-agentic/backend/tests/test_medical_tools.py zhongyi-backend:/app/tests/
docker exec zhongyi-backend sh -c \
  'cd /app && /app/.venv/bin/python -m unittest tests.test_medical_retrieval tests.test_medical_tools -v'
```

- `test_medical_retrieval.py`：导入脚本纯函数（point id 幂等、疾病/证型/关系/ICD/药品/检验
  文档构建、集合汇总）、`search_medical_terms`（双集合合并+rerank、单集合 404、embedding 失败、
  rerank 失败回落、低分过滤、payload.type 过滤与放宽容差、去重、空 collections）、
  handler 注入（疾病/药品/检验/双意图/空结果/异常/非医学问题跳过）、新工具注册；
- `test_medical_tools.py` 扩展：三个新工具的成功/未命中/表缺失错误路径、中文→英文名向量兜底。

实测：`Ran 59 tests ... OK`（两文件合计）。全量 `discover` 中本轮仅剩其他任务
（task-49 古籍脚本 / task-51 西医 API）在共享容器中尚未部署完成的既有失败，与本改动无关。

---

## 10. 局限与后续

1. **中文名 / 英文库的映射**：tcm-kg-v2 节点为英文（`Wasting-thirst` 等），openFDA 药品为
   英文名（`metformin`）。检索侧依赖 bge-m3/bge-reranker 的多语言语义（中文 query 可命中
   英文文档）；工具侧有「向量 TopK → 标准名 → PG 关系」兜底。但若向量集合未就绪，
   中文名直接 ILIKE 可能未命中，工具会返回 `found=false` 并如实说明。
2. **说明书为原文摘要**：截断到 600/400 字符，长说明书信息有损；用药问题必须提示遵医嘱。
3. **检验参考范围非实验室标准**：自建通用参考值，性别/年龄/方法学差异未完全覆盖；
   仅作阅读参考，最终以就诊医院报告为准。
4. **病证知识来自文献抽取**：task-50 的 KG 是论文数据集，非诊疗指南；证型/方药仅供学习参考。
5. **向量集合全量重建成本**：全量 upsert 会消耗 embedding 额度；首次构建建议 `--limit`
   验证后全量，后续仅增量（幂等覆盖）或 `--only` 单集合重建。
6. **未接 API 路由**：本次只做检索/工具/对话接入；task-51 的 ICD/药品/检验 REST API 由前置
   任务提供（knowledge_controller），本任务不重复实现。

---

## 11. 实测证据（用户账号，非流式 /api/v1/chat/generate）

前置数据（task-50/51 并行导入）陆续生效后，三条目标问题均实测通过：

**数据规模（实测）**：diseases 196 / syndromes 602 / medical_relations 23735；
icd10_codes 9870 / lab_reference_ranges 128 / drug_labels 5（openFDA 窄查询验证样本，
task-51 全量 openFDA 导入后按 `--only drugs --skip-existing` 增量补齐）；
Qdrant：`tcm_diseases` 3468 点、`western_medical` 10000 点（9870 ICD + 128 检验 + 药品）。

**问：** `消渴有哪些证型`

```
steps（节选）:
  古籍向量检索: 命中 5 条（来源: Qdrant 向量检索；重排: bge-reranker-v2-m3（命中 5））
  医学病证库检索: 命中 5 条（来源: Qdrant tcm_diseases）
  工具 Agent 回答完成
回答（节选）:
  消渴常见证型包括：肝肾阴虚、肾阴亏虚、阴虚、津液亏耗、气虚兼津液亏耗、虚热证…
  这些是知识库中归纳的证型名称；具体辨证还要结合口渴、多饮、多尿等表现及舌脉，由医生判断。
```

**问：** `二甲双胍说明书禁忌`

```
steps（节选）:
  西医知识检索: 命中 2 条（来源: Qdrant western_medical）
  工具调用: western_drug_lookup(二甲双胍) -> 1 条
  工具 Agent 回答完成
回答（节选）:
  说明书禁忌包括：严重肾功能不全（eGFR<30）、代谢性酸中毒（含糖尿病酮症酸中毒）、
  对复方/二甲双胍/西格列汀严重过敏史；该资料为复方制剂说明书，仅供阅读参考，请以手中说明书和医生意见为准。
```

**问：** `肌酐正常范围是多少`

```
steps（节选）:
  西医知识检索: 命中 5 条（来源: Qdrant western_medical）
  工具 Agent 回答完成
回答（节选）:
  男性 57–111 μmol/L；女性 41–81 μmol/L（血清肌酐，来源类型：检验参考）；
  不同实验室和检测方法可能略有差异，请以化验单为准。
```

**工具直连实测（中文→英文标准名兜底）**

```
tcm_disease_lookup("消渴") -> ok=true found=true
  name: Wasting-thirst
  patterns: ["Wasting-thirst (liver–kidney yin deficiency)", "Wasting-thirst (fluid depletion)", ...]
  symptoms: ["Excessive drinking (wasting-thirst)", "Thirst (wasting-thirst)", "Polyuria (wasting-thirst)"]

western_drug_lookup("二甲双胍") -> ok=true found=true（向量兜底到 METFORMIN HYDROCHLORIDE）
lab_reference_lookup("肌酐") -> ok=true found=true（男/女/尿肌酐 3 条）
```

> 说明：`western_medical` 的 ICD 文档量很大（9870），因此药品/检验意图会按 `payload.type`
> 过滤后再检索（见 §6），避免 ICD 文本淹没药品/检验结果。

# 西医知识检索（task-66）

> 用户口径「云医 = 中医 + 西医」，本任务补齐**西医知识向量集合 + 科普及药品/相互作用工具**：
> HealthTopic → `western_topics`；DrugProduct / DrugInteraction / 西医疾病 → `western_medical` 增量。
> 改动仅限 import 脚本 / `knowledge_service` / `medical_tools` / general handler / tests / docs；
> 不改 `tcm_service`、前端、compose。

---

## 1. 集合与文档 schema

### 1.1 `western_topics`（HealthTopic：MedlinePlus / WHO）

| payload | 说明 |
|---|---|
| `type` | `health_topic` |
| `name` | `title` |
| `content` | `健康主题：标题；分类：…；类型：condition/factsheet；摘要：…；内容：…；来源：medlineplus/who` |
| `category` / `topic_type` / `url` / `language` | 结构化字段 |

### 1.2 `western_medical`（增量，按 payload.type 区分）

| type | 来源表 | 文档内容 |
|---|---|---|
| `drug_product` | `drug_products` | `西药产品：品牌/通用名；剂型/规格/途径/厂商/NDC/上市状态` |
| `drug_interaction` | `drug_interactions` | `药物相互作用：drug_a + drug_b；严重程度；描述；机制；处理建议` |
| `western_disease` | `diseases(source=western-dataset)` + `medical_relations(INDICATES)` | `西医疾病：名称；分类/别名；简介；常见症状（INDICATES 聚合）` |
| 既有 `icd10` / `drug_label` / `lab` | task-51/65 | 不变，按 type 过滤共存 |

- 向量：bge-m3 1024 维 Cosine；point id `uuid5(NS, "collection|type|name")` **幂等**；
- 增量写入不覆盖既有 ICD/说明书/检验 point（type+name 不同）；
- 前置 task-63/64/65 未完成时，脚本打印 `[skip]` 并继续。

---

## 2. 构建 / 增量

脚本：`backend/scripts/import_western_vectors.py`（复用 `import_medical_vectors.py` 的
embedding / Qdrant upsert / `--skip-existing`）。

```bash
docker cp backend/scripts/import_medical_vectors.py zhongyi-backend:/app/scripts/
docker cp backend/scripts/import_western_vectors.py zhongyi-backend:/app/scripts/

# 全量（前置数据就绪后）
docker exec -e PYTHONPATH=/app -w /app zhongyi-backend /app/.venv/bin/python \
  scripts/import_western_vectors.py \
  --pg-dsn postgresql://zhongyi:zhongyi_2026@postgres:5432/zhongyi_db --only all

# 单类 / 增量 / 预览
... --only topics --skip-existing
... --only drugs --skip-existing
... --only interactions --skip-existing
... --only diseases --skip-existing
... --only all --dry-run
```

参数：`--only all|topics|drugs|interactions|diseases`、`--limit`、`--disease-source`
（默认 `western-dataset`）、`--batch-size`、`--concurrency`、`--rebuild`、`--skip-existing`、
`--dry-run`。

---

## 3. 检索与对话接入

`knowledge_service.search_medical_terms` 直接支持 `western_topics` 集合（新增常量
`WESTERN_TOPICS_COLLECTION`，集合名 env `QDRANT_WESTERN_TOPICS_COLLECTION`）；
`western_medical` 通过 `types_by_collection` 按 `payload.type` 过滤。

general handler 意图门控（task-66 新增）：

| 意图词（节选） | 集合 | type 过滤 | steps 标签 |
|---|---|---|---|
| 科普 / 健康知识 / 是什么病 / 什么是 / 病因 / 怎么预防 | `western_topics` | — | `西医科普检索: 命中 N 条（来源: Qdrant western_topics）` |
| 西药 / 产品 / 剂型 / 厂家 / 规格 / NDC | `western_medical` | `drug_product` | `西药产品检索: 命中 N 条（来源: Qdrant western_medical）` |
| 相互作用 / 能不能一起吃 / 同服 / 合用 / 联合用药 | `western_medical` | `drug_interaction` | `药物相互作用检索: 命中 N 条` |
| 西医 / 西医病名 / 有哪些症状 / 可能是什么病 / 鉴别诊断 | `western_medical` | `western_disease` | `西医疾病检索: 命中 N 条` |

- 与既有 task-52/56 意图可叠加（如「高血压科普和阿托伐他汀产品」同时检索
  `western_topics` + `western_medical`，并分别按 type 过滤）；
- 上下文按「西医科普检索 / 西药产品检索 / 药物相互作用检索 / 西医疾病检索 / 西医知识检索」
  分节注入 system prompt，附免责声明（科普非诊疗标准、相互作用请咨询医生/药师）；
- 未命中/超时/异常均按原降级策略输出 steps 并继续普通回答。

---

## 4. 工具（medical_tools.py，只读）

| 工具 | 输入 | 数据源 | 返回 |
|---|---|---|---|
| `health_topic_lookup` | `query` | `health_topics` | `items[{title, category, topic_type, summary, url, source}]` |
| `western_disease_lookup` | `name` | `diseases(source=western-dataset)` + 症状关系 | `items[{name, category, aliases, symptoms, description}]` |
| `drug_product_lookup` | `name` | `drug_products` | `items[{brand_name, generic_name, ndc, dosage_form, strength, route, manufacturer, marketing_status}]` |
| `drug_interaction_check` | `drugs[]`（≥2） | `drug_interactions` | `items[{drug_a, drug_b, severity, description, mechanism, management}]` |

- 只读，不写库；表不存在/DB 异常 → `{"ok": false, "error": "...尚未导入..."}`；
- 未命中 → `{"ok": true, "found": false, "count": 0, "hint": ...}`；
- `health_topic_lookup` / `western_disease_lookup` / `drug_product_lookup` 支持
  「中文 → 向量集合标准名 → PG」兜底（如 高血压 → High Blood Pressure、阿托伐他汀 → atorvastatin）；
- `drug_interaction_check` 先按两两精确方向匹配（a-b / b-a），无结果时返回单药相关相互作用；
- 四者加入 `MEDICAL_TOOLS`（共 14 个工具）与 handler 工具意图词。

---

## 5. 降级矩阵

| 故障点 | 行为 |
|---|---|
| 前置表尚未导入（空表/缺表） | import 脚本 `[skip]`；检索未命中 → steps 降级；工具返回 `ok=false` 说明未导入 |
| `western_topics` 集合不存在（404） | 该集合返回空，其余集合照常 |
| embedding/rerank 失败/超时 | 返回 `[]` 或回退向量分；steps 降级，普通回答继续 |
| 医学检索超时 | `RAG_MEDICAL_TIMEOUT` 取消并降级 |
| Redis 缓存异常 | `med:rag:*` 缓存降级为无缓存（见 `docs/performance-optimization.md`） |
| 工具 DB 异常 | 结构化错误 ToolMessage，tool-calling 继续 |

---

## 6. 测试

```bash
docker cp backend/tests/test_western_retrieval.py zhongyi-backend:/app/tests/
docker exec zhongyi-backend sh -c \
  'cd /app && /app/.venv/bin/python -m unittest tests.test_western_retrieval -v'
```

`test_western_retrieval.py`（30 条）：科普/产品/相互作用/西医疾病文档构建、症状聚合
（INDICATES 方向兼容）、point id 幂等、`search_medical_terms` 支持 `western_topics`、
handler 五类意图门控与 steps/上下文注入、空结果/异常/非西医问题降级、四个工具
注册 + 成功/未命中/表缺失/中文向量兜底。

---

## 7. 实测（2026-11-20，容器内真实数据）

### 7.1 数据规模与集合

| 数据 | 行数 | Qdrant 集合/type |
|---|---|---|
| health_topics（MedlinePlus/WHO） | 2,274 | `western_topics` → **2,175 点**（同名主题 uuid5 合并） |
| drug_products（openFDA NDC） | 23,733 | `western_medical` → `drug_product` |
| drug_interactions | 8,744 | `western_medical` → `drug_interaction` |
| western diseases（source=western-dataset） | 170 | `western_medical` → `western_disease` |
| 合计 `western_medical` | — | **33,582 点**（含既有 ICD/说明书/检验） |

### 7.2 四问实测（直接调用 general handler，真实检索/工具/LLM）

> 说明：当前共享容器的**路由/安全检查中间件**会把含病名/药名的请求分流到
> `tcm-diagnose`/`tcm-wellness` 或做「超范围拦截」，因此这里直接调用生产代码
> `respond_to_general_query`（与 `/chat/generate` 的 tcm-chat 分支同一函数）验证
> 检索注入 + steps + 工具链路。

**问：** `高血压是什么病`

```
steps:
  西医知识检索: 命中 3 条（来源: Qdrant western_medical）
  西医科普检索: 命中 2 条（来源: Qdrant western_topics）
  一般性回答生成完成
回答（节选）: 高血压是血液对血管壁压力持续偏高的状态…会增加心脏病、中风、肾脏损害风险…
```

**问：** `感冒有哪些症状`

```
steps:
  古籍向量检索: 命中 5 条（来源: Qdrant 向量检索）
  医学病证库检索: 命中 4 条（来源: Qdrant tcm_diseases）
  西医疾病检索: 命中 1 条（来源: Qdrant western_medical）
  一般性回答生成完成
回答（节选）: 常见症状头痛/怕风/鼻塞/喷嚏/清涕/咳嗽…；西医流感还可有发热/寒战/全身酸痛…
```

**问：** `阿托伐他汀产品有哪些`

```
steps:
  西药产品检索: 命中 5 条（来源: Qdrant western_medical）
  工具调用: drug_product_lookup(atorvastatin) -> 5 条
  工具 Agent 回答完成
回答（节选）: 表格列出 Atorvastatin Calcium 片剂 40mg（Lupin / Bryant Ranch Prepack…）、NDC 等
```

**问：** `二甲双胍和华法林能不能一起吃`

```
steps:
  药物相互作用检索: 命中 5 条（来源: Qdrant western_medical）
  工具调用: drug_interaction_check(["二甲双胍", "华法林"]) -> 5 条
  工具调用: western_drug_lookup(二甲双胍) -> 1 条 / 华法林 -> 0 条
  工具调用: drug_interaction_check(["metformin", "warfarin"]) -> 5 条
  工具 Agent 回答完成
回答（节选）: 公开标签库未检索到二者「直接」相互作用记录；华法林治疗窗窄，合用需监测 INR…
```

### 7.3 工具直连结果

```
health_topic_lookup("高血压")        -> found=true，命中 High Blood Pressure（含 Pregnancy 变体）
western_disease_lookup("感冒")      -> found=true，命中 influenza / Common Cold（中文别名匹配）
drug_product_lookup("阿托伐他汀")   -> found=true，命中阿托伐他汀产品（向量→英文名→目录）
drug_interaction_check(["二甲双胍","华法林"]) -> found=true, pair_matched=false（无直接配对，
    返回相关相互作用摘要 + 提示，不臆造可直接同服）
```

---

## 8. 局限

1. **英文数据源**：MedlinePlus/WHO 科普、openFDA NDC/标签、疾病-症状数据集均为英文；
   中文提问依赖 bge-m3 跨语言语义 + 向量标准名兜底，召回率受数据覆盖影响；
2. **科普非诊疗标准**：MedlinePlus/WHO 为大众科普与事实清单，不能替代临床指南/医生诊断；
3. **疾病-症状数据集为教学用途**：疾病与症状多为共现关系，不是临床鉴别诊断依据；
4. **openFDA 数据为美国市场**：产品目录/标签以美国 NDC 为主，中国上市情况可能不同；
5. **相互作用覆盖有限**：仅来自已导入的药品标签文本抽取，未命中不代表绝对安全，
   实际用药必须咨询医生/药师；
6. **增量成本**：全量重新向量化需数分钟（外部 embedding），日常用 `--skip-existing` 增量。

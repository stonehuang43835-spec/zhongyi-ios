# 中医病-证-症-方药知识图谱扩展（TCM KG v2）

> 对应 task-50：导入 Zenodo 20061549「A Semantic Knowledge Graph Linking Diseases, Patterns, Symptoms, and Herbs for TCM」
> （CC-BY 4.0，Version 2.0，教材/文献抽取），建立「病-证-症-关联中药」底座，并提供检索 API 与辨证注入。
> **仅作辨证参考，不构成诊断或处方。**

---

## 1. 数据源（Zenodo 20061549）

| 文件 | 规模 | 字段 |
|---|---|---|
| `node-v2-eng260502.csv`（345KB） | 6,931 节点 | `ID, ENGLISHNAME, LABEL`（标签：Disease name 190 / Pattern name 446 / Symptom name 994 / Chinese herb name 483 / effect 3403 / Etiology 41 / 各类子标签） |
| `edge-v2-eng260502.csv`（486KB） | 16,708 关系 | `LID, source_id, target_id, TYPE`（has_effect 7,912 / manifests_as 3,541 / treated_by 3,045 / includes 1,667 / transforms_to 543） |
| `READMEv2.0.txt` | — | 语义、统计、局限、引用 |

文件实际编码混合（GB18030 主体 + UTF-8 片段），导入器做双解码 + CJK 计数择优，避免 GB18030 双字节被误判为合法 UTF-8。

下载 URL 形如 `https://zenodo.org/api/records/20061549/files/node-v2-eng260502.csv/content`；导入脚本支持自动下载或本地文件。

---

## 2. 映射与派生（`scripts/import_tcm_kg_v2.py` + `service/tcm_kg_service.py`）

### 节点映射

| LABEL | 目标 |
|---|---|
| `Disease name` / `Disease (disease)` | `diseases` |
| `Disease (pattern)`（带证型的病名，作为病→证目标） | `syndromes` |
| `Pattern name` / `Pattern (pattern)` / `Pattern (disease)` | `syndromes`（category=`TCM-KG`） |
| `Symptom *` | `symptoms` |
| `Chinese herb name` | 不入 herbs 表（避免英文占位污染中文药材库）；写关系目标 + Neo4j `:Herb {placeholder}` |
| `effect` / `Etiology` | 写关系目标 + Neo4j `:Effect` / `:Etiology` |
| 方剂类（本数据集无） | 若出现则 `Prescription`（兼容） |

### 关系

全部原始关系写入 `medical_relations`（`source_dataset="tcm-kg-v2"`，`relation` 规范化为大写，`meta.raw_types` 保留原始谓词），并派生：

| 派生关系 | 来源 | 含义 |
|---|---|---|
| `HAS_PATTERN` | disease←includes/transforms_to→syndrome | 病 -> 常见证型 |
| `HAS_SYMPTOM` | manifests_as（病/证→症状） | 病/证 -> 常见症状 |
| `USES_HERB` | 证/病 `TREATED_BY` 功效 ← `has_effect` 中药 | 病/证 -> 关联中药（功效路径推导） |
| `TREATS` | 上述反向（药 -> 病） | 中药 -> 治疗疾病 |
| `HAS_EFFECT` / `MANIFESTS_AS` / `TREATED_BY` / `INCLUDES` / `TRANSFORMS_TO` | 原始关系 | 保留原始语义 |

**幂等**：PG 按 `(source_type,source_name,relation,target_type,target_name)` 去重（同 dataset）；Neo4j 全部 `MERGE`（含 Disease/Syndrome/Symptom/Herb/Effect/Etiology 唯一约束），重复执行 0 新增。

### 真实导入统计（2026-11-20，容器内）

```
PG: diseases_inserted=192, syndromes_inserted=597, symptoms_inserted=2151, relations_inserted=23682
relations_by_type: HAS_EFFECT 7838, MANIFESTS_AS 3525, HAS_SYMPTOM 3519,
                   TREATED_BY 3011, USES_HERB 2766, INCLUDES 1663, TREATS 667,
                   TRANSFORMS_TO 543, HAS_PATTERN 150
Neo4j: nodes=6764, relationships=23682 (MERGE 幂等)
耗时: 12.71s；重复导入: inserted=0 / skipped=23682 / Neo4j created=0
```

用法（容器内，不重建镜像）：

```bash
docker cp tests/fixtures/devices/...   # （示例）
docker cp zhongyi-agentic/backend/scripts/import_tcm_kg_v2.py zhongyi-backend:/app/scripts/
docker cp /path/node-v2-eng260502.csv zhongyi-backend:/tmp/tcm_kg_v2/
docker cp /path/edge-v2-eng260502.csv zhongyi-backend:/tmp/tcm_kg_v2/
docker exec -w /app zhongyi-backend /app/.venv/bin/python scripts/import_tcm_kg_v2.py \
  --node-file /tmp/tcm_kg_v2/node-v2-eng260502.csv \
  --edge-file /tmp/tcm_kg_v2/edge-v2-eng260502.csv
# 可选：--dry-run / --skip-neo4j / --limit N / --download（自动下载）
```

---

## 3. API（统一信封，只读，无需登录）

| 方法 | 路径 | 说明 |
|---|---|---|
| GET | `/api/v1/knowledge/diseases/search?q=&limit=` | 疾病检索（英文名子串 + 中文常见别名） |
| GET | `/api/v1/knowledge/diseases/{name}` | 疾病详情：常见证型/症状/关联中药/功效/原始关系 |
| GET | `/api/v1/knowledge/syndromes/{name}` | 证型详情：症状/关联中药/相关疾病 |
| GET | `/api/v1/knowledge/relations?source_type=&source_name=&limit=` | 关系查询（可按源过滤） |
| GET | `/api/v1/knowledge/differential?disease={name}` | 鉴别参考：疾病→常见证型（按症状数排序）→症状→关联中药，含免责声明 |

示例（`Wasting-thirst` 消渴）：

```json
GET /api/v1/knowledge/differential?disease=Wasting-thirst
{
  "disease": {"name": "Wasting-thirst", "category": "TCM-KG", "source": "tcm-kg-v2"},
  "common_patterns": [
    {"name": "Wasting-thirst (liver–kidney yin deficiency)", "symptoms": [], "herbs": ["Lycium fruit"]},
    {"name": "Wasting-thirst (kidney yin deficiency)", "symptoms": [], "herbs": ["Prepared Rehmannia root"]}
  ],
  "symptoms": ["Excessive drinking (wasting-thirst)", "Thirst (wasting-thirst)", "Polyuria (wasting-thirst)"],
  "herbs": ["Chinese yam rhizome", "Kudzu root", "Trichosanthes root", "Ophiopogon japonicus root", "Pig marrow"],
  "summary": "常见证型：…\n常见症状：…\n关联中药（经功效推导，非处方）：…",
  "disclaimer": "本知识来自中医教材/文献抽取（…），仅作辨证参考，不构成诊断或处方…"
}
```

找不到时返回统一信封 `Code=NotFound`（HTTP 200，项目约定）。

---

## 4. 辨证集成

- 问诊文本命中疾病名时（英文名子串 / 中文别名如 消渴→Wasting-thirst、高血压→Hypertension），
  `tcm_service._attach_disease_knowledge` 拉取「病-证-症-关联中药」摘要并入 `user_profile.disease_context`；
- `_prepare_profile` 将其拼入 `profile_context`（SystemMessage + 诊断子图 user_profile）并追加 steps：
  `已加载疾病知识：Wasting-thirst（常见证型 6 个）`；
- 同一会话缓存（30 分钟），追问/恢复时即使本轮文本不含病名也保留疾病知识；
- 诊断子图【个性化依据】追加 `结合疾病知识：Wasting-thirst（常见证型 6 个）（tcm-kg-v2 文献抽取，非诊疗标准）`；
- 未命中/异常不注入、不阻塞对话。

实测（records_demo）：

- 养生问诊「我体检说血糖偏高，有消渴，平时饮食起居怎么养生调理？」→ steps 含
  `已加载疾病知识：Wasting-thirst（常见证型 6 个）`，回答 1060 字；
- 辨证链路（首轮带病名+舌象 → 追问补答）→ done steps 同时含舌象与疾病知识，回答【个性化依据】含
  `结合疾病知识：Wasting-thirst（常见证型 6 个）`。

---

## 5. 测试

```bash
docker cp tests/test_tcm_kg_v2.py zhongyi-backend:/app/tests/
docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_tcm_kg_v2 -v
```

`test_tcm_kg_v2.py` **35 项**：

- CSV：node/edge 解析、GB18030 双解码、空文件；
- 节点分类（Disease/Pattern/Symptom/Herb/Effect/Etiology/处方/未知）；
- 计划：节点分类、原始关系规范化、HAS_PATTERN/HAS_SYMPTOM/USES_HERB/TREATS 派生、统计、未知边跳过、plan_hash、Neo4j 行；
- DB 服务：dataset_stats、疾病搜索/详情（证型/症状/中药）、证型详情、关系查询、鉴别、疾病上下文、**导入幂等**（PG 二次 0 新增）；
- API：search/detail/relations/differential/syndrome/NotFound 信封；
- 辨证注入：`_prepare_profile` steps/context、profile_section/个性化依据、中文别名；
- 真实数据：6,931 节点/16,708 边计划、Neo4j 中 `tcm-kg-v2` 节点 >1000。

---

## 6. 规模与局限

- 数据集为**教材/文献抽取**（英文命名），病名多为古籍病证分类（如 Wasting-thirst 消渴、Bi syndrome 痹证），
  并非现代 ICD 病名全集；`Disease→Pattern` 关系仅覆盖 70 个病（HAS_PATTERN 150 条），部分病只有功效/中药关联。
- 中药关联由「病/证 → 功效 ← 中药」路径**推导**，不代表处方或剂量；数据集不含方剂节点，故无「方剂」实体。
- 症状标签含上下文（如 "Thirst (wasting-thirst)"），API 原样返回，前端可做清洗。
- 中文命中依赖 `DISEASE_ALIASES` 常见别名表（可按需扩展）；英文名按子串匹配（长度 ≥5，过滤泛化词）。
- Neo4j 与 PG 双写：Neo4j 不可用时导入仍写 PG 并在统计中标注 `neo4j.available=false`。
- 知识仅供辨证参考，**不构成诊疗标准**；处方/剂量必须以执业中医师面诊为准。

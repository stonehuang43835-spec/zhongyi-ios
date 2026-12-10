# 西医知识②：疾病-症状数据集 + ICD-10-CM 补全 + 鉴别 API/对话（task-64）

> 云医 = 中医 + 西医。本任务补齐**西医疾病-症状知识**与 **ICD-10-CM 编码**，并提供检索/症状鉴别 API
> 与对话注入（与中医辨证并存、标注来源）。
> **数据为公开教学/研究数据集，仅健康科普与就诊方向参考，不构成临床诊断。**

---

## 1. 数据源

| 数据 | 来源（GitHub） | 内容 | 许可 |
|---|---|---|---|
| 疾病-症状（0/1 矩阵） | `zzak00/Disease-Symptom-Prediction-Chatbot/Medical_dataset/`：Training.csv（4,920 行）、Testing.csv（41 行）、NEWTRAIN.csv（5,053 行，519 列） | 症状列 0/1 + `prognosis` 疾病标签 | 上游仓库（教学/研究用途） |
| 疾病-症状（文本） | `SayamAlt/Symptoms-Disease-Text-Classification/Symptom2Disease.csv`（1,200 行） | 自然语言症状描述 + `label` 疾病 | 上游仓库 |
| ICD-10-CM 2025-04 | `stabgan/ICD-10-CM-code-April-2025-CSV-FILE-ENHANCED/icd10cm_data.csv` | 74,260 条有效诊断编码（code, description，含父类目上下文） | MIT（代码）/ CDC ICD-10-CM（编码内容） |

导入脚本：`backend/scripts/import_western_diseases.py`（支持自动下载；`--source all|disease-symptom|icd10cm`、`--limit`、`--dry-run`）。

---

## 2. Schema 映射

| 目标表 | 映射 |
|---|---|
| `diseases` | 疾病标签（如 `Fungal infection`）→ `source="western-dataset"`、`category="western"`、`description="常见症状：…"`、`aliases={dataset:[...], zh:[真菌感染]}` |
| `symptoms` | 症状列/文本抽取出症状（如 `Itching`）→ `category="western-dataset"`、英文名 |
| `medical_relations` | `symptom -INDICATES-> disease`，`weight = 该疾病行中阳性比例`（0-1）；文本数据来源权重 0.6（`source_dataset="western-dataset-text"`）；同 (症状,疾病) 去重保留最大权重 |
| `icd10_codes` | `code` 大写，`name_en/name_cn` 取 "Specific long description"，`category` 取父类目 "A00 - Cholera"，`chapter`=首字母，`source="icd10cm"` |
| `data_sources` | 登记两个数据集（dataset=disease-symptom / icd，含 URL、许可、行数、batch=task-64） |

**幂等**：diseases 按 name、symptoms 按 name、relations 按五元组、icd 按 code 去重；重复导入 `inserted=0`。

**规模（2026-11-20 实测）**：

```
疾病-症状：binary_rows=10,014（Training 4,920 + Testing 41 + NEWTRAIN 5,053）；text_rows=1,200
导入：diseases_inserted=170、symptoms_inserted=466、relations_inserted=2,291
ICD-10-CM：parsed=74,260、icd_inserted=74,260（耗时 ~44s）
重新导入：diseases=0 / symptoms=0 / relations=0(skipped 2,291) / icd=0(skipped 74,260)
```

> 173 个疾病标签中有 3 个与既有中医 KG 病名（如 Hypertension）同名，导入时跳过（不覆盖已有记录）。

---

## 3. API（统一信封，只读）

| 方法 | 路径 | 说明 |
|---|---|---|
| GET | `/api/v1/knowledge/western/diseases/search?q=&limit=` | 西医疾病检索（英文名子串 + 常见中文别名） |
| GET | `/api/v1/knowledge/western/diseases/{name}` | 疾病详情：症状（按权重降序，含来源）、ICD 编码（名称近似，含关键词回退）、相关药物（按说明书 indications 匹配） |
| GET | `/api/v1/knowledge/western/differential?symptoms=a,b,c&limit=` | 症状集合 → 可能疾病 topN：matched_count / coverage / score / confidence（较高/中等/较低）+ 免责声明 |

示例：

```bash
curl "http://localhost:7640/api/v1/knowledge/western/diseases/search?q=Fungal&limit=3"
curl "http://localhost:7640/api/v1/knowledge/western/diseases/Fungal%20infection"
curl "http://localhost:7640/api/v1/knowledge/western/differential?symptoms=itching,skin_rash,high_fever&limit=5"
curl "http://localhost:7640/api/v1/knowledge/western/differential?symptoms=发热,咳嗽,头痛&limit=5"
```

`itching,skin_rash,high_fever` 实测 top3：`Chicken pox（3/3，score 2.85，较高）`、`Dengue（3/3，2.5）`、`Jaundice（2/3，1.9）`；
中文 `发热,咳嗽,头痛` 通过别名展开为 `high fever/mild fever/cough/headache` 后命中同一批疾病。

鉴别算法（`build_differential`）：
1. 症状名归一化（下划线/空白/大小写）+ 中文别名展开；
2. 从 `INDICATES` 关系收集候选疾病；
3. `matched_count`=命中的查询症状数，`score`=命中关系权重之和，`coverage`=matched/查询症状数；
4. 按 `(-matched_count, -score, disease)` 排序取 topN；`confidence` 依据命中数。

---

## 4. 对话/辨证集成

- `tcm_service._attach_disease_knowledge` 新增 `collect_western` 任务，与中医疾病知识、相似医案 **并发**（task-58 的 gather 内）；
- 命中西医**病名**（英文名/中文别名，如 真菌感染→Fungal infection）或**症状集合**（≥2 个中文/英文症状）时：
  - 把「西医疾病-症状鉴别摘要」拼入 `profile_context`（SystemMessage + 诊断子图 user_profile）；
  - steps 追加：
    `已加载西医疾病知识：Fungal infection（常见症状 6 个）`
    或 `已加载西医症状鉴别：Chicken pox 等 3 个可能方向（匹配症状 4 个）`；
  - 同会话缓存（30 分钟），追问/恢复仍保留；与中医辨证并存，prompt 中明确标注"教学数据、不替代诊断"；
- 未命中/异常不注入、不阻塞对话；query hash 缓存（task-58）同样覆盖西医结果。

实测（records_demo）：

- 「我皮肤瘙痒、起皮疹、有点发热，平时怎么护理比较好？」→ steps 含
  `已加载西医症状鉴别：Chicken pox 等 3 个可能方向（匹配症状 4 个）`，回答 700+ 字；
- 「我真菌感染了，平时怎么护理和养生调理？」→ steps 含
  `已加载西医疾病知识：Fungal infection（常见症状 6 个）`。

---

## 5. 测试

```bash
docker cp tests/test_western_diseases.py zhongyi-backend:/app/tests/
docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_western_diseases -v
```

`test_western_diseases.py` **26 项**：

- 解析：名称归一化/脏列名、0/1 矩阵展开、聚合权重、文本症状抽取、关系去重（最大权重/来源合并）、ICD 父类目解析、limit；
- 算法：`build_differential` 排序/覆盖率/空输入；中文别名展开；
- DB：搜索/详情（症状权重降序）/英文与中文鉴别/导入幂等；
- API：search/detail/differential（英文+中文）/NotFound 信封；
- 对话注入：疾病命中/症状鉴别/空输入/`_prepare_profile` steps 与 western 字段。

---

## 6. 局限

- 教学/研究数据集（173 个疾病、517 个症状），**不是完整西医疾病谱**，更不是临床鉴别诊断标准；
- 症状-疾病权重为数据集共现比例，存在采样偏差；NEWTRAIN 症状列稀疏，权重仅作排序参考；
- 中文命中依赖 `WESTERN_DISEASE_ALIASES` / `WESTERN_SYMPTOM_ALIASES` 常用词表（可扩展）；
- ICD-10-CM 名称匹配为近似检索（全名 ILIKE → 关键词回退），**不做编码推荐**；`name_cn` 为英文回退；
- 相关药物来自 DrugLabel 说明书 indications 模糊匹配，仅提示方向，不构成用药建议；
- 未改前端/compose；容器部署通过 docker cp + restart，最终镜像需重建。

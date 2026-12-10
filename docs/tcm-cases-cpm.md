# 医案库（TCMCPD）与中成药（CPM）导入与 API

> 目标：把结构化中医医案（12,900 就诊）与中成药说明书样本引入系统，提供只读检索 API，并把「相似医案」注入辨证上下文与 steps。
> 脚本：`backend/scripts/import_tcm_cases.py`、`backend/scripts/import_cpm_medicines.py`
> 服务/API：`backend/app/src/service/tcm_case_service.py` + `backend/app/src/controller/knowledge_controller.py`

---

## 1. 结论速览（实测统计）

| 项目 | 数值 |
|---|---|
| TCMCPD 用户 | **4,895** |
| TCMCPD 就诊（医案） | **12,900**（全部写入 `medical_records`，`case_source='TCMCPD v1.0'`） |
| TCMCPD 证型 | **233**（写入 `syndromes`，该表总量 843） |
| TCMCPD 症状 | **1,487**（写入 `symptoms`，该表总量 3,638） |
| TCMCPD 中药实体 | **703**（作为关系 target 名称使用） |
| visit→syndrome / symptom / herb 关系 | 源 11,879 / 60,689 / 63,192 → 去重后写入 `medical_relations` **131,445** 条（`source_dataset='TCMCPD'`） |
| CPM 中成药 | **10** 条（`cpm_medicines`，示例库；完整库需申请） |
| data_sources | 新增 2 条：TCMCPD（cases，low，record_count=12,900）、RAG-CPMF（cpm，low，record_count=10） |

验证 SQL：

```sql
SELECT count(*) FROM medical_records WHERE case_source='TCMCPD v1.0';       -- 12900
SELECT count(*) FROM medical_relations WHERE source_dataset='TCMCPD';      -- 131445
SELECT count(*) FROM symptoms;                                             -- 3638
SELECT count(*) FROM syndromes;                                            -- 843
SELECT count(*) FROM cpm_medicines;                                        -- 10
```

---

## 2. 数据源与许可

### 2.1 TCMCPD（医案，重点）

- 来源：Zenodo record **20929034**，`TCMCPD_dataset_v1.0.zip`（11,736,576 B）。
  - 下载：`https://zenodo.org/api/records/20929034/files/TCMCPD_dataset_v1.0.zip/content`
  - DOI：`10.5281/zenodo.20929034`
- 许可：**CC-BY-4.0**（可再分发/商用，需署名并引用论文与 DOI）。
- 数据内容：结构化实体表 + 关系表 + Neo4j 图文件：
  - `entities/`：visits(12,900)、patients(4,895)、syndrome(233)、symptom(1,487)、herb(703)、ingredients、target；
  - `relationships/`：patient_visit、visit_syndrome、visit_symptom、visit_herb（含剂量/单位）、herb_ingredient、ingredient_target；
  - `graph/`：neo4j_nodes/edges（本次未导入 Neo4j，可选后续）。
- **版权提示（数据集 README 明确说明）**：原始医案全文来自已出版书籍的部分**不再分发**；本数据集为结构化/标准化后的实体与关系；`visits.content` 含本地源导出的临床医案文本，公开再发布前需自行复核版权。
- `patients.patient_information` 字段存在编码转换瑕疵（如“王某，女，2岁半”部分乱码），用户 ID 仍可关联，已把原始文本存入 `medical_records.tags.patient_raw`。

### 2.2 CPM（中成药样本）

- 来源：Gitee [`tcmdoc/cpm`](https://gitee.com/tcmdoc/cpm) 的 `data.7z`（约 10KB）。
- 许可：仓库 **Apache-2.0**；**完整 CPM 数据库需向作者申请**（README：邮箱 cmizcy@163.com / yiyuan.ac.cn / datahub-org-cn）。
- 实际内容：`data.7z` 内是 **`example.xlsx`**（不是 README 所称 SQLite），单 sheet `Sheet1`，17 列 × 10 条示例中成药（清肺排毒颗粒、化湿败毒颗粒、宣肺败毒颗粒等），字段与 README 的 15 个字段一致：
  Approval number / Pharmaceutical name / Dosage form / Specification / Marketing authorization holder / Manufacturer / National drug code / Prescription / Indications(ethnic) / Indications / Dose / Side effects / Contraindications / Description / Precautions / Pharmacologic action。

---

## 3. 导入方式（幂等 / 可重跑）

### 3.1 医案（TCMCPD）

```powershell
# 1) 解压（宿主机）：TCMCPD_dataset_v1.0.zip -> _scratch/tcmcpd/TCMCPD_dataset_v1.0
# 2) 脚本/数据拷进 worker 容器（后端容器可能被其它任务重启，worker 更稳）
docker cp backend/scripts/import_tcm_cases.py zhongyi-worker:/tmp/
docker exec zhongyi-worker mkdir -p /tmp/tcmcpd/TCMCPD_dataset_v1.0/{entities,relationships}
docker cp .../entities/visits.csv zhongyi-worker:/tmp/tcmcpd/TCMCPD_dataset_v1.0/entities/
#   patients/syndrome/symptom/herb + relationships/visit_*.csv 同理
# 3) 执行（--dry-run 只解析统计；--limit N 小样本；--skip-relations 只导 records）
docker exec zhongyi-worker /app/.venv/bin/python -u /tmp/import_tcm_cases.py \
  --data-dir /tmp/tcmcpd/TCMCPD_dataset_v1.0 \
  --pg-dsn postgresql://zhongyi:zhongyi_2026@postgres:5432/zhongyi_db
```

字段映射（`visit -> medical_records`）：

| medical_records 列 | 来源/规则 |
|---|---|
| `case_title` | `TCMCPD-<visitid>`（幂等键） |
| `patient_age` / `patient_gender` | 从 `patients.patient_information` 解析（女→female、男→male；`2岁半`→2；`8个月`→0） |
| `chief_complaint` | 正文中「主诉：…」优先，否则首句（≤200 字） |
| `present_illness` | `visits.content` 全文 |
| `symptoms` | visit_symptom 关联的症状名数组（JSON：`{"items": [...], "count": n}`） |
| `tongue_pulse` | `visits.tongue` + `visits.pulse` |
| `syndrome_diagnosis` | visit_syndrome 关联证型（`、` 连接，≤100 字） |
| `treatment_principle` | `visits.treatment` |
| `prescription` | `visits.prescription` → `处方` → 由 visit_herb 剂量拼装 |
| `case_source` | `TCMCPD v1.0` |
| `tags` | dataset/DOI/license/visit_id/patient_id/证型/药味数等（JSON） |
| 其余（医生/医院/疗程/结局） | 源无，NULL |

`medical_relations`：`visit --has_syndrome--> syndrome`、`visit --has_symptom--> symptom`、`visit --prescribed_herb--> herb`（meta 保留 herb_id/dosage/unit）。

幂等：`case_title` 去重（records）；关系按 `(source_type, source_name, relation, target_type, target_name)` 去重；重跑实测 `inserted_records=0 / inserted_relations=0`，总数保持 12,900 / 131,445。

### 3.2 中成药（CPM）

容器 venv **没有 py7zr / openpyxl / pip**，因此采用「宿主机解压与转换 + 容器导入」：

```powershell
# 宿主机（bundled python 带 openpyxl；py7zr 用 `py -3 -m pip install py7zr`）
py -3 -c "import py7zr; py7zr.SevenZipFile('data.7z').extractall('_scratch/cpm_extract')"
python.exe convert_cpm_xlsx.py   # example.xlsx -> cpm_medicines.json（100% 映射 raw 全字段）
docker cp _scratch/cpm_medicines.json zhongyi-worker:/tmp/
docker cp backend/scripts/import_cpm_medicines.py zhongyi-worker:/tmp/
docker exec zhongyi-worker /app/.venv/bin/python -u /tmp/import_cpm_medicines.py \
  --json /tmp/cpm_medicines.json \
  --pg-dsn postgresql://zhongyi:zhongyi_2026@postgres:5432/zhongyi_db
```

脚本同时支持 `--archive data.7z`（py7zr）与 `--xlsx`（openpyxl）；依赖缺失时会提示改用 `--json`。
幂等键：`(approval_number, name)`；重跑实测 `新增 0 / 更新 10`。

---

## 4. API（统一信封 + 免责声明）

| 接口 | 说明 |
|---|---|
| `GET /api/v1/knowledge/cases/search?q=&syndrome=&limit=` | 按主诉/现病史/证型/方药模糊检索医案 |
| `GET /api/v1/knowledge/cases/similar?query=&limit=` | 按症状/证型检索相似医案（辨证参考） |
| `GET /api/v1/knowledge/cases/{case_id}` | 医案详情（证型/症状/方药/舌脉/出处），非法 UUID→400，缺失→404 |
| `GET /api/v1/knowledge/cpm/search?q=&limit=` | 中成药检索（药名/处方/功能主治/批准文号） |
| `GET /api/v1/knowledge/cpm/{name}` | 中成药详情（精确名优先） |

实测示例：

```bash
GET /api/v1/knowledge/cases/search?q=发热&limit=2
→ Data.items[0] = {case_title: "TCMCPD-Visit000001", syndrome_diagnosis: "阴虚火旺、热病伤阴",
                    chief_complaint: "...", prescription: "青蒿5.0g, 白薇5.0g, ..."}

GET /api/v1/knowledge/cases/similar?query=发热 咳嗽&limit=3
→ count=3（精血不足、肝风夹痰 / 燥咳、气阴亏虚 / 阴虚火旺、热病伤阴）

GET /api/v1/knowledge/cases/{id}
→ Data = {id, case_title, syndrome_diagnosis, symptoms: ["便秘","腹胀","纳呆"], prescription, disclaimer}

GET /api/v1/knowledge/cpm/search?q=颗粒 → count=10
GET /api/v1/knowledge/cpm/清肺排毒颗粒 → {name, approval_number, category:"颗粒剂", dosage, contraindications, ...}
```

所有响应 `Data.disclaimer` 或 `Data` 内说明：**仅供检索/教学/研究参考，不构成诊疗建议，处方须执业中医师辨证开具**。

---

## 5. 辨证集成（相似医案注入 prompt/steps）

链路（`backend/app/src/agent/service` / `diagnose`）：

1. `TCMAgentService._attach_disease_knowledge()` 在疾病知识之后调用
   `tcm_case_service.similar_cases_context(message, limit=3)`，写入 `user_profile.similar_cases_context` 与 `similar_cases_meta`（失败仅告警，不阻塞对话）；
2. `diagnose/utils/profile_context.py`：
   - `has_profile_data()` 纳入相似医案；
   - `build_profile_section()` 把「【相似医案参考…】证型/主诉/方药/出处」拼入辨证 prompt；
   - `build_profile_steps()` 追加 **“已加载相似医案 3 例（TCMCPD 医案库）”**；
   - `build_personalized_evidence()` 增加“参考相似医案”依据。

容器内实测：

```
count 3
step  已加载相似医案 3 例（TCMCPD 医案库）
context 【相似医案参考（TCMCPD/本系统医案库，仅研究参考，非诊疗标准）】
        1) 证型：精血不足、肝风夹痰；主诉：…；方药：女贞子25.0g…
steps_text: 辨证子代理: 已读取个人档案/画像（…；已加载相似医案 3 例（TCMCPD 医案库））
```

---

## 6. 测试

`backend/tests/test_tcm_cases.py`（34 个用例，容器内全绿）：

```powershell
docker cp backend/tests/test_tcm_cases.py zhongyi-backend:/app/tests/
docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_tcm_cases -v
# Ran 34 tests ... OK
```

覆盖：用户信息解析（女/男/婴儿/空）、主诉抽取与兜底、就诊→medical_records 映射
（性别/年龄/证型截断/症状去重/tags/license/方药回退）、关系三元组构造与缺名跳过、
症状/证型行构造、mini 数据集端到端统计、CPM 行映射/去重/JSON 读取、
服务纯函数（symptoms 解析/查询词拆分）、API 冒烟（search/similar/detail/invalid-uuid/cpm）。

---

## 7. 已知限制与后续

1. **TCMCPD 医案文本质量**：部分 `chief_complaint` 会从“6月27日”这类复诊日期句开头（正文本身以日期开头的复诊记录），可加“跳过日期句”规则优化。
2. **原始医案版权**：数据集声明“原始书籍全文不再分发、`content` 字段公开前需复核版权”；本系统内部使用可，对外发布/商用前请自行与出版方确认。
3. **CPM 完整库需申请**：当前仅 10 条示例；申请到完整库后，把导出整理成同结构 JSON/CSV 即可复用 `import_cpm_medicines.py` 幂等导入。
4. **未做的关联**：TCMCPD 的 ingredients/target 药理关联、Neo4j 图节点/关系未导入（数据包内 `graph/*.csv` 可直接用 Neo4j import，后续可选）。
5. **辨证链路**：相似医案注入依赖向量/关键词检索；目前未建医案向量集合（可按需把 `medical_records` 摘要向量化到 Qdrant 独立集合）。
6. **数据源登记**：`data_sources` 新增两条（TCMCPD、RAG-CPMF），均 low 风险；完整库授权状态需在数据源清单中单独跟踪。

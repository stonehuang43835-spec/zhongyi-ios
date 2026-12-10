# Knowledge / data inventory

- generated_at: 2026-11-21 12:06:06 +08:00
- sources: PostgreSQL `zhongyi_db` / Neo4j (`neo4j`) / Qdrant `http://localhost:7645` / API `http://localhost:7640`
- note: tables that do not exist yet are reported as `N/A`; imports may still be running.

## 1. PostgreSQL counts

| table | rows | note |
|---|---|---|
| classic_texts | 200191 | distinct books=696 |
| herbs | 614 | herbs |
| prescriptions | 1855 | prescriptions |
| syndromes | 898 | syndromes |
| symptoms | 4104 | symptoms |
| diseases | 472 | diseases |
| medical_relations | 158250 | medical relations |
| icd10_codes | 84130 | ICD-10 codes |
| drug_labels | 3047 | drug labels |
| lab_reference_ranges | 128 | lab reference ranges |
| cpm_medicines | 10 | Chinese patent medicines (CPM) |
| guideline_docs | 12 | WHO / clinical guideline docs |
| medical_records | 12900 | TCM case records (TCM case records) |
| tongue_image_samples | 13839 | tongue image samples; datasets=7; storage=2.1G	/app/uploads/tongue_datasets |
| health_topics | 2277 | western consumer health topics (MedlinePlus / WHO) |
| drug_products | 23733 | western drug products (openFDA NDC) |
| drug_interactions | 8744 | drug-drug interactions |
| diseases (western) | 213 | diseases with source=western-dataset |
| icd10_codes (ICD-10-CM) | 74260 | ICD-10-CM codes via source=icd10cm |
| clinical_consents | 143 | informed consent records |
| clinical_audit_events | 1939 | audit hash-chain events |
| clinical_escalations | 1034 | human escalation tickets |
| clinical_consultations | 14 | SOAP consultation records |
| clinical_questionnaires | 28 | PHQ-9 / GAD-7 results |
| clinical_rule_reviews | 2 | clinical rule pharmacist review records |
| clinical_privacy_requests | 6 | privacy export / delete requests |
| knowledge_harvest_runs | 13 | daily knowledge harvest runs |
| knowledge_staging | 42 | harvested items awaiting review / applied |
| knowledge_harvest_cursors | 5 | per-source incremental cursors |

### 1.1 classic_texts by book (top 15)

| book | rows |
|---|---|
| 普济方 | 6414 |
| 奇效良方 | 5427 |
| 古今医统大全 | 4316 |
| 验方新编 | 3438 |
| 本草纲目 | 3318 |
| 圣济总录 | 3255 |
| 太平圣惠方 | 3114 |
| 冯氏锦囊秘录 | 2944 |
| 医宗金鉴 | 2853 |
| 证类本草 | 2226 |
| 疡医大全 | 2041 |
| 景岳全书 | 1960 |
| 备急千金要方 | 1915 |
| 医学纲目 | 1869 |
| 千金翼方 | 1824 |

- distinct books: 696
- new books vs baseline (the 6 baseline books): 普济方, 奇效良方, 古今医统大全, 验方新编, 本草纲目, 圣济总录, 太平圣惠方, 冯氏锦囊秘录, 医宗金鉴, 证类本草, 疡医大全, 景岳全书, 备急千金要方, 医学纲目, 千金翼方

### 1.2 medical_relations distribution

| relation | rows |
|---|---|
| prescribed_herb | 62026 |
| has_symptom | 57764 |
| has_syndrome | 11655 |
| HAS_EFFECT | 7841 |
| MANIFESTS_AS | 3593 |
| HAS_SYMPTOM | 3587 |
| TREATED_BY | 3079 |
| USES_HERB | 2902 |
| INDICATES | 2377 |
| INCLUDES | 1730 |
| TREATS | 801 |
| TRANSFORMS_TO | 611 |
| HAS_PATTERN | 284 |

### 1.3 health_topics distribution (Western consumer health)

| source | topics |
|---|---|
| medlineplus | 2033 |
| who | 241 |
| WHO-harvest | 3 |

| category | topics |
|---|---|
| WHO fact sheet | 244 |
| Infections | 96 |
| Infecciones | 96 |
| Sangre, corazón y circulación | 76 |
| Blood, Heart and Circulation | 76 |
| Bones, Joints and Muscles | 72 |
| Huesos, articulaciones y músculos | 72 |
| Niños y adolescentes | 72 |
| Children and Teenagers | 72 |
| Digestive System | 69 |
| Sistema digestivo | 69 |
| Cánceres | 66 |
| Cerebro y nervios | 66 |
| Cancers | 66 |
| Brain and Nerves | 66 |
| Mujeres | 51 |
| Women | 51 |
| Personas mayores | 35 |
| Older Adults | 35 |
| Piel, cabello y uñas | 33 |

### 1.5 knowledge_staging by source

| source | items |
|---|---|
| openfda_drug_labels | 30 |
| natcm_policies | 5 |
| who_fact_sheets | 5 |
| clinicaltrials_gov | 1 |
| pubmed_recent | 1 |

### 1.6 knowledge_staging P4 status / conflict / SLA

| status | items |
|---|---|
| applied | 19 |
| duplicate | 11 |
| approved | 5 |
| rejected | 4 |
| rolled_back | 2 |
| failed | 1 |

| conflict_status | items |
|---|---|
| none | 42 |

- overdue pending (SLA breached): 0
- duplicate items: 11

### 1.4 tongue_image_samples by dataset

| dataset | images |
|---|---|
| tmc-tongue | 6719 |
| tonguebench | 2694 |
| tcm-ladder | 2000 |
| tongueproject | 928 |
| tcm-vision-benchmark | 768 |
| tongue-images-384 | 463 |
| tcm-tongue-nosplit | 267 |

- distinct label combinations: 5061
- image storage size: 2.1G	/app/uploads/tongue_datasets

## 2. Neo4j graph

### 2.1 nodes by label

| label | nodes |
|---|---|
| ClassicText | 5034 |
| Effect | 3306 |
| Symptom | 2151 |
| Prescription | 1855 |
| Herb | 1111 |
| Syndrome | 597 |
| Disease | 192 |
| Etiology | 41 |

### 2.2 relationships by type

| type | relationships |
|---|---|
| CONTAINS | 8518 |
| HAS_EFFECT | 7838 |
| MANIFESTS_AS | 3525 |
| HAS_SYMPTOM | 3519 |
| MENTIONS | 3347 |
| TREATED_BY | 3011 |
| USES_HERB | 2766 |
| INCLUDES | 1663 |
| TREATS | 667 |
| TRANSFORMS_TO | 543 |
| HAS_PATTERN | 150 |
| INCOMPATIBLE_WITH | 144 |
| FROM_CLASSIC | 14 |

## 3. Qdrant collections

| collection | points |
|---|---|
| tcm_classics | 43190 |
| western_medical | 33582 |
| tcm_diseases | 3468 |
| western_guidelines | 12 |
| western_topics | 2175 |
| cpm | 10 |
| tcm_cases | 12900 |

## 4. data_sources registry

| name | dataset | license | risk | records |
|---|---|---|---|---|
| 2015 年版《中国药典》（本草字段） | herbs | 受版权保护（国家药典委员会），未获授权 | high | 581 |
| APIYI bge-m3 向量（Qdrant tcm_classics） | vectors | APIYI 服务协议 / BAAI bge-m3（MIT）待法务复核 | low | 5034 |
| HF FreedomIntelligence/TCM-Vision-Benchmark (tongue + images) | tongue | Apache-2.0 | low | 768 |
| HF Jiahao123/TCM-tongue-nosplit | tongue | 未标注（以数据集卡为准，导入仅用于内部评测） | low | 267 |
| HF TongueProjectTCM/color-classification-opensource | tongue | MIT | low | 928 |
| HF e1010101/tongue-images-384 | tongue | 未标注（以数据集卡为准，导入仅用于内部评测） | low | 463 |
| HF timzzyus/TCM-Ladder (visual, tongue subset) | tongue | CC-BY-4.0 | low | 2000 |
| ICD-10-CM April 2025 Enhanced CSV | icd | MIT（代码）/ CDC ICD-10-CM（编码内容） | medium | 74260 |
| Lab Reference Ranges (self-built) | labs | 项目自建（通用成人参考值，源自公开临床常识整理） | low | 128 |
| LingYi 中医知识库（代码/清洗规则） | knowledge | Apache-2.0（代码与清洗规则） | low | 2469 |
| MedlinePlus 健康主题（NIH/NLM） | topics | Public Domain（NIH/NLM 美国联邦政府作品） | low | 2033 |
| RAG-CPMF 中成药样本（data.7z 示例库） | cpm | Apache-2.0（示例数据随仓库提供）；完整库需申请授权 | low | 10 |
| TCM-Ancient-Books 古本扩容（700 部） | classics | 仓库未提供 LICENSE 文件（默认保留所有权利）；整理文本许可待核，不可直接商用 | high | 195157 |
| TCMCPD 中医医案库 v1.0（12,900 就诊） | cases | CC-BY-4.0 | low | 12900 |
| TMC-Tongue 舌象病理论文数据集（Dryad CC0） | tongue | CC0-1.0（Dryad dataset license，可自由使用） | low | 6719 |
| TongueBench 舌象数据集（Zenodo 20701289） | tongue | 见 Zenodo 记录（学术公开数据，CC 系列；引用论文） | low | 2694 |
| WHO Fact sheets（疾病事实清单） | topics | WHO 版权（CC BY-NC-SA 3.0 IGO，需署名、非商业）；商用需授权 | medium | 241 |
| WHO ICD-10 2019 + chaseliu/ICD-10-CN | icd10 | WHO ICD-10 分类（公版分类体系，展示用途）；ICD-10-CN 仓库 MIT | low | 9870 |
| WHO IRIS Guidelines (DSpace 7) | guidelines | WHO 公开出版物（CC BY-NC-SA 3.0 IGO 等，详见各文档版权页） | medium | 12 |
| Western Disease-Symptom Dataset (zzak00 + SayamAlt) | disease-symptom | Teaching/research datasets (see upstream repositories) | medium | 11214 |
| jobkoko/tcm-database（方剂数据） | formulas | 无 LICENSE 文件（默认保留所有权利，未授权再分发/商用） | high | 1833 |
| openFDA Drug Label (drug/label) | drugs | openFDA 公开数据（U.S. FDA，公共领域；使用需遵守 openFDA API Terms） | low | 3031 |
| openFDA Drug Label Interactions (extracted) | drugs | openFDA 公开数据（U.S. FDA 公共领域） | medium | 8744 |
| openFDA NDC Directory | drugs | openFDA 公开数据（U.S. FDA，公共领域；遵守 openFDA API Terms） | low | 23733 |
| 公版古籍文本（LingYi 清洗版） | classics | Public Domain（古籍原文）；ctext.org 整理成果再分发条款待核 | low | 5034 |
| 自建 ICD-10 常用编码映射 | icd | ICD-10 编码体系由 WHO 公开发布；本映射为本项目自建 | low | 127 |

## 5. Coverage matrix (cloud medical = TCM + Western)
### 5.1 TCM system (TCM)

| domain | current | reference target | status |
|---|---|---|---|
| TCM classics (books / rows) | 696 books / 200191 rows | >=8 books / >=6000 rows | OK (>= target) |
| herbs | 614 | >=614 | OK (>= target) |
| prescriptions | 1855 | >=1855 | OK (>= target) |
| syndromes | 898 | >=100 | OK (>= target) |
| symptoms | 4104 | >=200 | OK (>= target) |
| disease / syndrome relations | 158250 | >=500 | OK (>= target) |
| medical cases (TCM case records) | 12900 | >=100 | OK (>= target) |
| CPM medicines (Chinese patent medicine) | 10 | >=10 | OK (>= target) |
| tongue image datasets (TongueBench/TMC-Tongue/TongueProject/TCM-Vision/Ladder) | 13839 images / 7 datasets / 5061 label sets | >=8000 images / >=2 datasets | OK (>= target) |

### 5.2 Western system (Western)

| domain | current | reference target | status |
|---|---|---|---|
| ICD-10 codes (WHO mapping) | 9870 | >=5000 | OK (>= target) |
| ICD-10-CM codes (US clinical) | 74260 | >=5000 | OK (>= target) |
| western diseases (disease-symptom dataset) | 213 | >=100 | OK (>= target) |
| health topics (MedlinePlus / WHO) | 2277 | >=800 | OK (>= target) |
| drug labels (openFDA labels) | 3047 | >=1000 | OK (>= target) |
| drug products (openFDA NDC) | 23733 | >=20000 | OK (>= target) |
| drug interactions | 8744 | >=500 | OK (>= target) |
| lab reference ranges | 128 | >=100 | OK (>= target) |
| WHO clinical guidelines | 12 | >=10 | OK (>= target) |

### 5.3 Fusion capabilities (combined)

| domain | current | reference target | status |
|---|---|---|---|
| dual-system retrieval (TCM + Western Qdrant collections) | TCM: tcm_classics/tcm_cases/tcm_diseases/cpm; Western: western_medical/western_guidelines/western_topics | both families present | see section 3 |
| fused Q&A (TCM syndrome + Western topic/disease/drug in one turn) | verified by knowledge-expansion-verify.ps1 | PASS | see docs/knowledge-expansion-report.md |
| drug-drug interaction check (Western-Western) | 8744 interaction rows + check API | >=500 + API | OK (>= target) |
| TCM herb vs Western drug cross-interaction | not modelled | future | GAP |

- Western textbooks / full clinical guidelines / imaging / pathology reports are NOT covered (this round adds structured ICD / drug-label / lab-range data only).
- Drug labels are English openFDA originals (not a Chinese pharmacopoeia); interactions and individualised dosing still require human review.
- Lab reference ranges are self-built general references, not laboratory standards; hospital/instrument ranges may differ.
- Ethnic minority medicine, rare diseases, paediatric/pregnancy-specific dosing and TCM school-specific theories are not systematically covered.
- Real patient privacy/de-identification flows and medical compliance are out of scope here (see docs/UPSTREAM-LICENSE-STATUS.md).
- Chinese local clinical guidelines / textbooks / formularies are NOT covered; Western topics are English MedlinePlus/WHO consumer content, not Chinese clinical standards.
- Imaging, pathology and raw laboratory signals are not included; lab ranges are general references only.
- Western drug interactions are derived from openFDA label text (text-mined, English); reference-only, require pharmacist review. Cross-system TCM-herb vs Western-drug interactions are not modelled.
- Western disease-symptom dataset is teaching-oriented; differential output is not a clinical diagnosis.
- Tongue image labels come from dataset annotations; image-level models are research-grade and not clinical diagnostics.

## 7. Knowledge stats API cross-check

```json
{
    "herbs":  614,
    "prescriptions":  1855,
    "classics":  200191,
    "available":  true
}
```

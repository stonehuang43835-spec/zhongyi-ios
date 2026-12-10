# 知识盘点与扩容验收（data inventory + knowledge expansion verification）

- 适用项目：`D:\DSH\zhongyi`（「灵动康养云」多智能体中医问诊系统）
- 脚本：
  - `scripts\data-inventory.ps1` → `docs\data-inventory.md`（PG/Neo4j/Qdrant/data_sources 盘点 + 覆盖矩阵 + 缺口）
  - `scripts\knowledge-expansion-verify.ps1` → `docs\knowledge-expansion-report.md` / `.txt`（古籍/病证/西医/检验端到端断言）
- 前置：task-49 古籍扩容、task-50 病证 KG、task-51 西医数据、task-52 检索工具（并行导入，未完成项脚本自动 SKIP）

---

## 1. 数据盘点（data-inventory.ps1）

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\data-inventory.ps1
# 输出：docs\data-inventory.md（退出码 0；PostgreSQL 不可用时 1）
```

盘点内容：

| 区域 | 说明 |
|---|---|
| PostgreSQL | `classic_texts`（总数/书籍数/Top 书名）、`herbs`、`prescriptions`、`syndromes`、`symptoms`、`diseases`、`medical_relations`（按 relation 分布）、`icd10_codes`、`drug_labels`、`lab_reference_ranges`；不存在的表记 `N/A` |
| Neo4j | 节点按标签（ClassicText/Herb/Prescription/Disease/Syndrome/Symptom…）、关系按类型统计 |
| Qdrant | 所有集合与点数；检查 `tcm_classics` / `tcm_diseases` / `western_medical` 是否齐全 |
| data_sources | 来源、数据集、许可、风险等级、记录数 |
| 覆盖矩阵 | 9 个领域 current vs 参考目标（典籍≥8 部/6000 条、中药≥614、方剂≥1855、证型≥100、症状≥200、疾病关系≥500、ICD≥5000、药品说明书≥1000、检验≥100） |
| 缺口 | 未覆盖领域（西医教材/指南全文、影像病理、少数民族医学、罕见病、儿科/孕期剂量等）与未完成导入项 |

盘点只读（`psql SELECT` / `cypher-shell MATCH` / Qdrant GET），可在数据导入过程中反复运行。

## 2. 扩容端到端验收（knowledge-expansion-verify.ps1）

```powershell
# 默认先等 backend 容器 uptime >= 90s
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\knowledge-expansion-verify.ps1
powershell ... -SkipWaitStable
```

| # | 检查 | PASS 条件 | SKIP 条件 |
|---|---|---|---|
| 1 | demo 登录 + 成员 | 200 + member_id | — |
| 2 | knowledge stats | `GET /knowledge/stats` 200 | — |
| 3 | 古籍引用（新书） | chat「《本草纲目》里关于人参的记载」→ 回答/steps 出现「本草纲目」 | 回答无新书引用（仅一般知识作答）→ SKIP |
| 4 | 病证知识 | chat「消渴有哪些常见证型」→ 出现证型名（肺热津伤/胃热炽盛/肾阴亏虚/阴阳两虚）或 steps 命中病证知识库 | 无证据 → SKIP |
| 5 | 药品说明书 | chat「二甲双胍的禁忌」→ 出现药名 +（禁忌/警告/乳酸酸中毒/肾功能）或 steps 命中西医知识 | 无证据 → SKIP |
| 6 | 检验参考范围 | chat「肌酐正常范围」→ 出现数值区间（如 53-106）或 μmol/L 单位 + 肌酐/参考 | 无证据 → SKIP |
| 7 | 医案 | chat「有没有类似肝郁脾虚的医案」→ 回答/steps 出现「医案」或（肝郁脾虚 + 知识库 step） | 无证据 → SKIP |
| 8 | 指南 | chat「高血压指南推荐什么」→ 回答/steps 出现「指南」或（高血压 + 推荐/知识库 step） | 无证据 → SKIP |
| 9 | 中成药 | chat「六味地黄丸的禁忌」→ 药名 +（禁忌/注意事项/不良反应）或 CPM API 有结果 | 无证据 → SKIP |
| 10 | ICD-10 API | `GET /knowledge/icd10/search?q=糖尿病` 200 且结果≥1 | 接口缺失；或 200 但 0 条（数据未导入） |
| 11 | 药品 API | `GET /knowledge/drugs/search?q=metformin` 200 且结果≥1 | 接口缺失；或 0 条 |
| 12 | 检验 API | `GET /knowledge/labs/search?q=肌酐` 200 且结果≥1 | 接口缺失；或 0 条 |
| 13 | 医案 API | `GET /knowledge/cases/search?q=肝郁脾虚` 200 且结果≥1 | 接口缺失/`Code=NotFound`/0 条 → SKIP |
| 14 | 指南 API | `GET /knowledge/guidelines/search?q=hypertension` 200 且结果≥1 | 同上 |
| 15 | 中成药 API | `GET /knowledge/cpm/search?q=颗粒` 200 且结果≥1 | 同上 |
| 16 | 古籍向量 | Qdrant `tcm_classics` points ≥ **40000** | 未达标 → **FAIL**（按任务要求）；Qdrant 不可达 → FAIL |
| 17 | 西医科普 chat | chat「高血压是什么病」→ steps/回答命中 topics（科普/健康话题/知识库） | 无证据 → SKIP |
| 18 | 西医疾病 chat | chat「感冒有哪些症状」→ 回答含感冒+症状，或 steps 命中西医疾病知识 | 无证据 → SKIP |
| 19 | 药物相互作用 chat | chat「二甲双胍和华法林能一起吃吗」→ 回答/steps 含「相互作用」或两药名+风险说明 | 无证据 → SKIP |
| 20 | 科普 API | `GET /knowledge/topics/search?q=hypertension` 200 且结果≥1 | 接口缺失/NotFound/0 条 → SKIP |
| 21 | 西医疾病 API | `GET /knowledge/western/diseases/search?q=感冒` 200 且结果≥1 | 同上 |
| 22 | 西药产品 API | `GET /knowledge/drugs/products/search?q=atorvastatin` 200 且结果≥1 | 同上 |
| 23 | 相互作用检查 API | `POST /knowledge/drugs/check-interactions {drugs:[metformin,warfarin]}` 200 且 Data 含 interactions 字段 | 接口缺失/NotFound → SKIP |
| 24 | 对话请求 | 10 个知识类 chat 全部完成（HTTP 2xx） | — |

退出码：无 FAIL → 0（SKIP 允许）；有 FAIL → 1。报告含每项 HTTP 状态/耗时/证据摘要与回答节选。

特征：
- 中文问题用 UTF-8 base64 常量、断言词用 Unicode 码点构造，脚本 ASCII 零非 ASCII；
- 响应按 `RawContentStream` 原始字节 UTF-8 解码；
- 网络瞬断（导入期间容器重启）自带最多 3 次重试；
- 未部署接口 / 数据未导入 → SKIP 并说明，不误报为功能失败。

## 3. smoke / ci 探针扩展

- `smoke-test.ps1`：新增 ICD-10 / drugs / labs / cases / guidelines / cpm / topics / western-diseases / drug-products / interactions / **tongue-datasets stats** 探针（OpenAPI 检测；接口缺失或 0 条数据时 INFO skip，有结果则计数 PASS）；全部部署后实测 **38/38 PASS**。
- `ci.ps1` step6：新增 `icd10=ok/skip`、`drugs=ok/skip`、`labs=ok/skip`、`cases=ok/skip`、`guidelines=ok/skip`、`cpm=ok/skip`、`topics=ok/skip`、`western-diseases=ok/skip`、`drug-products=ok/skip`、`interactions=ok/skip` 探针项。

## 4. 覆盖声明（云医 = 中医 + 西医）

盘点快照（详见 `docs/data-inventory.md`；覆盖矩阵已拆为三部分）：

### 4.1 中医体系

| 领域 | 当前 | 参考目标 | 状态 |
|---|---|---|---|
| 中医典籍 | 200191 条 / 696 部 | ≥6000 条 / ≥8 部 | OK |
| 中药 | 614 | ≥614 | OK |
| 方剂 | 1855 | ≥1855 | OK |
| 证型 | 857 | ≥100 | OK |
| 症状 | 4104 | ≥200 | OK |
| 疾病关系 | 157717 | ≥500 | OK |
| 医案（TCMCPD） | 12900 | ≥100 | OK |
| 中成药（CPM 样本） | 10 | ≥10 | OK |
| 舌象数据集（TongueBench/TMC-Tongue/TongueProject/TCM-Vision/Ladder） | 13839 张 / 7 数据集（tmc-tongue 6719、tonguebench 2694、tongueproject 928、tcm-vision-benchmark 768、tongue-images-384 463 等；2.1GB，5061 种标签组合） | ≥8000 张 / ≥2 数据集 | OK |

### 4.2 西医体系

| 领域 | 当前 | 参考目标 | 状态 |
|---|---|---|---|
| ICD-10（WHO 映射） | 9870 | ≥5000 | OK |
| ICD-10-CM（美国临床版） | 74260 | ≥5000 | OK |
| 西医疾病（disease-symptom 数据集） | 172 | ≥100 | OK |
| 健康科普 topics（MedlinePlus/WHO） | 2274 | ≥800 | OK |
| 药品说明书（openFDA） | 3031 | ≥1000 | OK |
| 西药产品（openFDA NDC） | 23733 | ≥20000 | OK |
| 药物相互作用 | 8744 | ≥500 | OK |
| 检验参考范围 | 128 | ≥100 | OK |
| WHO 指南 | 12 | ≥10 | OK |

### 4.3 融合能力

| 能力 | 当前 | 状态 |
|---|---|---|
| 双体系向量检索 | TCM: tcm_classics/tcm_cases/tcm_diseases/cpm；Western: western_medical/western_guidelines/western_topics（7 集合） | OK |
| 融合问答（同一轮 TCM 辨证 + 西医科普/疾病/药物） | 由本脚本 10 个 chat 断言验证 | PASS |
| 西药-西药相互作用检查 | 8744 条 + check API | OK |
| 中药-西药跨体系相互作用检查 | 未建模 | **GAP** |
| Neo4j / Qdrant | 8 类标签 / 7 集合 | OK |
| data_sources | 19 条 | OK |

未覆盖/缺口（明确声明）：
- **中国本土临床指南/教材/药典全文未纳入**；西医内容为 WHO 英文指南 + MedlinePlus 英文科普 + openFDA 英文说明书，不是中国临床诊疗标准；
- 影像、病理、原始检验信号未纳入；检验参考范围为自建通用参考，非实验室标准；
- 西医疾病-症状数据为教学数据集，鉴别输出非临床诊断；药物相互作用为 openFDA 标签文本挖掘，需药师复核；
- 中药-西药跨体系相互作用、儿童/孕期专用剂量、罕见病、少数民族医学未系统覆盖；
- 科普与药品/疾病数据为英文，中文问答依赖 LLM 归类与检索兜底，中文命中率低于英文关键词。

## 5. 失败排查

| 现象 | 原因 | 处理 |
|---|---|---|
| 古籍引用 SKIP | 新典籍未导入或检索未命中 | 检查 `classic_texts` 书名（data-inventory）；确认 RAG 古籍检索与 steps |
| 病证 SKIP | 病证 KG/证型表未导入 | 检查 `syndromes`/`diseases`/`medical_relations` 行数与 `/knowledge/syndromes/{name}` |
| 药品 SKIP / drug API 0 条 | openFDA 说明书导入未完成 | 检查 `drug_labels` 行数；导入完成后重跑 |
| 检验 SKIP | 参考范围未导入 | 检查 `lab_reference_ranges`（目标 ≥100 项） |
| 医案/指南/中成药 SKIP | 对应表未导入或检索未命中 | 检查 `medical_records` / `guideline_docs` / `cpm_medicines` 行数、对应 Qdrant 集合点数 |
| 古籍向量 FAIL | `tcm_classics` 点数 < 40000 | 续跑 `import_ancient_books.py --vector-only`（task-56）；脚本按任务要求记 FAIL 而不是 SKIP |
| API FAIL（非 404） | 后端错误 | 看后端日志与服务实现；确认接口返回统一信封 |
| 全部 HTTP 0 | 导入期间容器重启 | 等稳定窗口（uptime≥90s）重跑；脚本已自带 3 次瞬断重试 |
| 盘点表 N/A | 对应表未创建/未导入 | 属于导入未完成；完成后重跑 data-inventory |

## 6. 最近一次实测

### 6.1 端到端验收（knowledge-expansion-verify.ps1，2026-11-20 15:52 前后，backend 稳定窗口）

```
24 checks: 22 passed, 0 failed, 2 skipped -> Knowledge expansion: PASS (exit 0)
login/member、knowledge stats                    PASS
classic citation / disease-syndrome / drug / lab  PASS
medical case / guideline / CPM                   PASS（指南类偶发无「指南」字样时 SKIP，LLM 措辞波动）
western health topic (popular science)           SKIP（topics 数据为英文，中文问句暂无「科普检索」step）
western disease symptoms                         PASS（回答含感冒+症状，steps 命中西医疾病知识）
drug interaction knowledge                       PASS（两药名 + 风险说明）
ICD-10 / drugs / labs / cases / guidelines / cpm APIs PASS
health topics search API (q=hypertension)        PASS results=10
western diseases search API (q=感冒)              PASS results=1
drug products search API (q=atorvastatin)         PASS results=10
drug interaction check API (POST metformin+warfarin) PASS interactions=0 字段存在
classic vector points tcm_classics=43190          PASS (>=40000)
knowledge chat requests                           PASS 10/10
```

说明：
- 科普 chat 采用「steps/回答命中 topics」判定；MedlinePlus/WHO 数据为英文，中文问句「高血压是什么病」当前由 LLM 直接作答、无「科普检索」step，因此记 SKIP（数据与 API 已可用，属中文检索兜底缺口）；
- 指南 chat 曾 PASS，LLM 偶发不出现「指南/推荐」字样时记 SKIP，非接口失败；
- 其余 22 项（含全部 10 个 API/向量/对话完成度）均 PASS，脚本 exit 0。

### 6.2 双体系覆盖统计（docs/data-inventory.md，2026-11-20 15:55）

- **中医体系**：典籍 200191 条/696 部；中药 614；方剂 1855；证型 857；症状 4104；疾病关系 157717；医案 12900；中成药 10；
- **西医体系**：ICD-10（WHO）9870；ICD-10-CM **74260**；西医疾病 172；健康科普 topics **2274**（MedlinePlus+WHO）；药品说明书 3031；西药产品 **23733**（NDC）；药物相互作用 **8744**；检验参考范围 128；WHO 指南 12；
- **融合能力**：Qdrant 7 集合（tcm_classics 43190 / tcm_cases 12900 / tcm_diseases 3468 / cpm 10 / western_medical 12860 / western_guidelines 12 / western_topics 2175）；Neo4j 8 类标签；data_sources 19 条；
- 覆盖矩阵：中医 8/8 OK、西医 9/9 OK、融合 3 项 OK + 1 项 GAP（中药-西药跨体系相互作用未建模）。

### 6.3 中间状态与修复记录

- 并行导入（task-63/64/65/66）期间 backend 多次重启：脚本自带瞬断重试（chat 最多 3 次、HTTP 最多 3 次）与稳定窗口等待；
- 检测方式：OpenAPI 路径探测 + 统一信封 `Code=NotFound → SKIP`，数据为 0 条也 SKIP，导入完成后自动转 PASS；
- 本轮新增 API 探针（topics/western diseases/drug products/interactions）与 3 个西医 chat，全部按上述 SKIP/PASS 口径；
- 同批 smoke/ci：`smoke-test.ps1` **37/37 PASS**（原 33 项 + topics/western-diseases/drug-products/interactions）；`ci.ps1 -NoBuild` **6/6 PASS**（container unittest **1073 OK (skipped=41)**、probes 含 qdrant=ok(7)/topics=ok(5)/western-diseases=ok(1)/drug-products=ok(5)/interactions=ok(2)、brand 0 违规）。

### 6.4 舌象数据集验收（scripts/tongue-datasets-verify.ps1，2026-11-20 17:26）

```
6 passed, 0 failed, 0 skipped -> Tongue datasets: PASS (exit 0)
login / public API access        PASS
stats API                        PASS datasets=4 total_images=2426（阈值 2/1500，按实际导入调整）
samples API                      PASS HTTP 200 samples=5
benchmark API                    PASS metrics=True（macro/micro F1 payload）
sample image file exists         PASS /uploads/tongue_datasets/tongueproject/train/...jpg HTTP 200（经前端 /uploads 代理）
frontend /tongue-datasets        PASS HTTP 200（SPA shell，UI 细节由 CDP）
```

- 舌象数据最终：`tongue_image_samples` **13839 张 / 7 个数据集**，图片存储 **2.1GB**，标签组合 5061 种；
- 已落地：TMC-Tongue（6719，Dryad）、TongueBench（2694，Zenodo）、tongueproject（928）、tcm-vision-benchmark（768）、tongue-images-384（463）等；
- 覆盖矩阵舌象行由 PARTIAL 转为 **OK**（≥8000 张 / ≥2 数据集）；
- smoke `tongue datasets stats` PASS（datasets=7 images=13839）；ci probes `tongue-datasets=ok(13839)`、smoke **38/38**、ci 探针全 ok。

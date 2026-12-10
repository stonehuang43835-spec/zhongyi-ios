# 临床工具 + FHIR 互操作（Clinical Tools & FHIR Interop）

> 状态：已实现、已单测、已实测。Lead 已完成路由注册（`controller/__init__.py` L14、
> `app_config.py` L10/L144）并重建 backend，**真实服务 `:7640` 验收 curl 全部通过**（见 §9）。
> 外部适配器（G 舌象 CV / H FHIR 外推）已补完，见 §5.5（外推）、§6（舌象 CV）。

## 1. 交付内容

| 文件 | 说明 |
| --- | --- |
| `backend/app/src/clinical/calculators.py` | 8 个确定性临床计算器（纯标准库） |
| `backend/app/src/clinical/icd10.py` | ICD-10 检索模块（内置数据、可审计） |
| `backend/app/src/clinical/data/icd10_common.json` | 127 条常见症状/病名 → ICD-10 编码 + 中文名 + 别名 |
| `backend/app/src/clinical/fhir.py` | 手写 HL7 FHIR R4 资源（Patient/Observation/Condition/Bundle/CapabilityStatement） |
| `backend/app/src/clinical/fhir_client.py` | FHIR 外推客户端（httpx，searchset→transaction，HAPI/Medplum 推送） |
| `backend/app/src/agent/tcm_image_analyzer.py`（改） | 舌象 CV 适配器：`TONGUE_CV_URL` 优先，失败/未配置降级多模态 LLM |
| `backend/app/src/controller/clinical_controller.py` | HTTP 端点（计算器/ICD-10/FHIR 读取/FHIR 外推） |
| `backend/tests/test_clinical_tools.py` | 61 个 unittest（含 FHIR 推送 mock 测试） |
| `backend/tests/test_tongue_cv.py` | 15 个 unittest（舌象 CV：成功映射/超时降级/未配置走 LLM） |
| `docs/clinical-tools.md` | 本文档 |

约束遵守：未改 frontend / docker-compose / DB schema / 业务既有逻辑（仅小幅修改
`tcm_image_analyzer.py` 与 `clinical_controller.py`，均在任务范围内），
未改 `app_config.py` 与 `controller/__init__.py`（Lead 注册）。

---

## 2. 免责声明（强制）

> 本模块所有计算器、ICD-10 映射与 FHIR 导出结果**仅用于医学教育、科研与临床辅助参考，
> 不构成诊断或治疗建议**。评分与公式不能替代完整病史、查体与临床判断，具体诊疗须由
> 具备资质的医务人员结合用户实际情况决定；不同指南版本、人群与检测方法可能导致阈值差异。
> ICD-10 编码应由专业编码员按当地规范确定；FHIR 数据用于生产前须补充鉴权、审计与去标识化，
> 并满足所在地区医疗数据合规要求。

免责声明在代码中是**结构化字段**，不只是文档文字：

- 计算器：每个清单项与每次结果都有 `disclaimer`；
- ICD-10：`dataset_info()["disclaimer"]`；
- FHIR：所有资源 `meta.tag` 带 `research-use-only` 标签（display 为免责声明），
  Observation/Condition 另有 `note`，CapabilityStatement 有 `copyright`。

---

## 3. 临床计算器

### 3.1 清单

| name | 中文名 | 公式 | 单位 | 分级/解释 |
| --- | --- | --- | --- | --- |
| `bmi` | 体质指数 | `weight(kg)/height(m)²` | kg/m² | 中国成人标准：<18.5 偏瘦；18.5–23.9 正常；24–27.9 超重；≥28 肥胖（并附 WHO 分类对照） |
| `bsa` | 体表面积（Mosteller） | `sqrt(height_cm × weight_kg / 3600)` | m² | 成人常见 1.5–2.0 m² |
| `egfr_ckd_epi_2021` | eGFR（CKD-EPI 2021 去种族） | `142 × min(Scr/κ,1)^α × max(Scr/κ,1)^−1.200 × 0.9938^Age × (女?1.012:1)`，κ=0.7(女)/0.9(男)，α=−0.241(女)/−0.302(男) | mL/min/1.73m² | KDIGO G1–G5 |
| `cha2ds2_vasc` | CHA₂DS₂-VASc | CHF 1+高血压 1+年龄≥75 2+糖尿病 1+卒中/TIA 2+血管病 1+年龄65–74 1+女性 1 | 分（0–9） | 年卒中风险参考值 + 抗凝建议倾向 |
| `has_bled` | HAS-BLED | 高血压 1+肾异常 1+肝异常 1+卒中 1+出血史 1+INR不稳 1+年龄>65 1+药物 1+酒精 1 | 分（0–9） | ≤2 低-中危；≥3 高危（需纠正可控因素，不因高分停抗凝） |
| `curb_65` | CURB-65 | 意识障碍 1+尿素>7mmol/L 1+呼吸≥30 1+低血压 1+年龄≥65 1 | 分（0–5） | 0–1 低危门诊；2 中危；3–5 高危住院/评估 ICU |
| `qsofa` | qSOFA | 呼吸≥22 1+意识改变 1+收缩压≤100 1 | 分（0–3） | ≥2：疑似感染不良结局高风险，按 Sepsis-3 评估 |
| `child_pugh` | Child-Pugh | 胆红素+白蛋白+INR+腹水+肝性脑病 各 1–3 分 | 分（5–15） | A 5–6；B 7–9；C 10–15（附 1/2 年生存率参考） |

公式来源均为公版指南/文献算法（WHO/中国指南、Mosteller 1987、CKD-EPI 2021、
ESC AF 指南、HAS-BLED 2010、BTS CAP 2003、Sepsis-3 2016、Child-Pugh 1964/1973），
代码内 `source` 字段逐项注明。

### 3.2 单位约定

| 参数 | 单位 | 说明 |
| --- | --- | --- |
| `weight_kg` | kg | 1–500 |
| `height_cm` | cm | 30–300 |
| `age` | 岁 | 18–120（eGFR 仅成人公式） |
| `scr_mg_dl` / `creatinine_umol_l` | mg/dL / µmol/L | 二选一；µmol/L ÷88.4 → mg/dL |
| `bilirubin_umol_l` / `bilirubin_mg_dl` | µmol/L / mg/dL | 二选一；mg/dL ×17.1 |
| `albumin_g_l` / `albumin_g_dl` | g/L / g/dL | 二选一；g/dL ×10 |
| `urea_mmol_l` / `bun_mg_dl` | mmol/L / mg/dL | 二选一；BUN ÷2.8 → mmol/L |
| `inr` | 比值 | 0.5–20 |
| `respiratory_rate` | 次/分 | |
| `systolic_bp` / `diastolic_bp` | mmHg | |
| 布尔参数 | true/false | 兼容 `1/0`、`是/否`、`有/无`、`阳性/阴性` |
| `sex` | male/female | 兼容 `男/女/M/F/男性/女性` |

### 3.3 统一返回结构

```python
{
  "calculator": "bmi", "title": "体质指数（BMI）", "category": "体格",
  "value": 22.86, "score": None, "max_score": None,
  "unit": "kg/m²", "display": "22.86 kg/m²",
  "interpretation": {"level": "正常", "text": "...", "reference": "..."},
  "details": {...},              # 计算中间量（可审计）
  "recommendation": "...",
  "inputs": {...},               # 实际采用的规范化入参
  "formula": "...", "source": "...", "warnings": [...],
  "disclaimer": "..."
}
```

评分类计算器把数值放在 `score`（`value` 为 `null`），连续值计算器放在 `value`。
入参非法抛 `CalculatorError`（含 `field`/`code`），控制器返回 **HTTP 400** + 统一信封。

### 3.4 接口示例

```http
GET /api/v1/clinical/calculators
```

```json
{"RequestId":"...","Code":"Success","Message":"共 8 个临床计算器","Success":true,
 "Data":{"count":8,"calculators":[{"name":"bmi","title":"体质指数（BMI）","inputs":[...],
 "formula":"BMI = weight(kg) / height(m)²","source":"...","disclaimer":"..."}, ...],
 "disclaimer":"..."}}
```

```http
POST /api/v1/clinical/calculators/bmi
Content-Type: application/json

{"weight_kg": 70, "height_cm": 175}
```

```json
{"Code":"Success","Data":{"value":22.86,"unit":"kg/m²",
 "interpretation":{"level":"正常","text":"体重指数在 18.5–23.9 的正常范围内。"},
 "formula":"BMI = weight(kg) / height(m)²","disclaimer":"...","details":{"height_m":1.75,...}}}
```

非法入参：

```json
HTTP/1.1 400 Bad Request
{"Code":"BadRequest","Message":"缺少必填参数 height_cm（身高）","Success":false,
 "Details":{"errors":[{"code":"invalid_input","field":"height_cm","message":"..."}],
 "available":["bmi","bsa","..."]}}
```

计算器名称支持别名：`BMI`、`体质指数`、`CHA2DS2-VASc`、`curb-65`、`egfr`、`肝硬变分级` 等。

---

## 4. ICD-10 常见病名/症状映射

### 4.1 数据来源与许可

- ICD-10 编码体系由 **WHO 发布**（公版分类），本数据集由本项目**自行整理** 127 条常见
  症状/病名 → 编码 + 中文名 + 英文名 + 别名 + 分类 + 章节。
- 不包含 **SNOMED CT、CPT、UMLS** 等需要授权的内容。
- 编码以 WHO ICD-10（2019）三字符类目为主，部分常见病使用四字符亚目；不同国家/地区
  的临床修订版（如 ICD-10-CM）可能更细，本表用于检索/展示/互操作映射的起点。

### 4.2 检索规则

- 匹配优先级：编码精确 > 中文名精确 > 别名精确 > 英文名精确 > 编码前缀 >
  名称/别名包含 > 英文包含；
- 返回条目附带 `matched_on`（本次命中方式），便于前端提示"按别名命中"；
- `q` 为空返回全量；`limit` 1–100。

### 4.3 接口示例

```http
GET /api/v1/clinical/icd10?q=发热
```

```json
{"Code":"Success","Data":{"query":"发热","count":1,
 "results":[{"code":"R50.9","name_zh":"发热","name_en":"Fever, unspecified",
   "aliases":["发烧","低热","高热","体温升高"],"category":"症状",
   "chapter":"XVIII 症状、体征和临床与实验室异常所见","matched_on":"name_zh"}],
 "dataset":{"dataset":"zhongyi-icd10-common","version":"1.0.0","count":127,"license":"..."}}}
```

别名 `q=发烧` → 同样命中 `R50.9`（`matched_on=alias`）；`q=I10` → `高血压`。

---

## 5. FHIR R4 互操作

### 5.1 设计

- **手写资源，不引入 FHIR SDK**（HAPI/Medplum 均不内置），便于审计与离线部署；
- 从 `async_db_manager` **只读**查询，不新增表/不改 schema；
- 所有资源返回前做必填字段与 `reference` 校验（`validate_resource`），失败抛
  `FHIRValidationError`；端点错误返回标准 `OperationOutcome`；
- FHIR 端点返回 `application/fhir+json` **原始资源**（不使用项目统一信封，便于外部
  FHIR 客户端直接消费）；临床工具端点保留项目信封。

### 5.2 资源映射表

| FHIR 资源 | 数据来源 | 字段映射 |
| --- | --- | --- |
| `Patient` | `patients` | `id`→`Patient.id`；`account_id`/`username`→`identifier`（自定义 system）；`real_name`/`username`→`name[0].text`；`gender`→`gender`（male/female/other/unknown）；`birth_date`→`birthDate`；`phone`→`telecom[phone]`；`avatar_url`→`photo[0].url`；`base_profile`→自定义 extension；`updated_at`→`meta.lastUpdated` |
| `Observation` | `tongue_analysis` | `id`→`Observation.id`；`user_id`（accounts.id）经调用方解析为 **`Patient/<patients.id>`**（subject）；`created_at`→`effectiveDateTime`/`issued`；`syndrome_suggestion`（或 `analysis_result.analysis`）→`valueString`；`color_analysis`/`tongue_shape`/`coating_color`/`coating_thickness`/`coating_moisture`→`component[]`；`confidence_score`→`component[置信度].valueQuantity`；`status=final`、`category=exam` |
| `Condition` | `medical_cases`（优先）或舌象证型建议 | `syndrome_type`/`chief_complaint`→`code.text`；若能匹配内置 ICD-10 则补 `code.coding`（system=`http://hl7.org/fhir/sid/icd-10`）；`created_at`→`recordedDate`；`clinicalStatus=active`、`verificationStatus=provisional`、`category=encounter-diagnosis` |
| `Bundle` | 上述资源汇总 | `type=searchset`，`entry[].fullUrl=<base>/<Type>/<id>`，`entry[].search.mode=match` |
| `CapabilityStatement` | 静态声明 | `fhirVersion=4.0.1`、`format=["json"]`、`rest.resource` 声明 Patient/Observation/Condition |

自定义编码系统（外部系统需要 ConceptMap/展示文本适配）：

```text
http://zhongyi.local/fhir/CodeSystem/tcm-observation   中医舌象/辨证
http://zhongyi.local/fhir/StructureDefinition/base-profile  用户基础画像
urn:zhongyi:account-id / urn:zhongyi:username          用户标识
http://zhongyi.local/fhir/CodeSystem/disclaimer         免责声明标签
```

### 5.3 接口与实测输出（容器内 curl）

```http
GET /api/v1/interop/fhir/metadata
→ Content-Type: application/fhir+json
resourceType = CapabilityStatement | fhirVersion = 4.0.1 | kind = instance | format = ['json']
resources = ['Patient', 'Observation', 'Condition']

GET /api/v1/interop/fhir/Patient/7524b16d-8827-4e8c-bb98-d1da54509946
→ HTTP 200  resourceType = Patient | id = 7524b16d-... | gender = unknown | name = [{'use':'official','text':'stonehuang'}]

GET /api/v1/interop/fhir/Bundle?patient_id=7524b16d-...&_count=10
→ HTTP 200  resourceType = Bundle | type = searchset | total = 1 | entry types = ['Patient']
  first fullUrl = http://127.0.0.1:7801/api/v1/interop/fhir/Patient/7524b16d-...

GET /api/v1/interop/fhir/Patient/not-a-uuid
→ HTTP 404  resourceType = OperationOutcome | issue = not-found
```

> 当前库中该用户无舌象/医案数据，故 Bundle 只含 Patient；有数据时自动追加
> Observation/Condition。`/Bundle`（不带 patient_id）返回用户列表 Bundle。

### 5.4 安全提示

FHIR 端点含用户维度数据。当前按项目只读接口惯例**未加鉴权**（与
`/api/v1/knowledge/*` 一致），仅适合内网/演示。生产必须补充：

- 鉴权：SMART on FHIR / OAuth2（`client_credentials` 或授权码）、mTLS；
- 审计：FHIR `AuditEvent` 或等价访问日志（谁、何时、读了哪个 Patient）；
- 去标识化：对外共享前移除/掩码 `name`、`telecom`、`birthDate`、地址等 PHI；
- 最小暴露：按需关闭 `Patient` 检索或限定 `_count`。

### 5.5 FHIR 外推（推送至 HAPI FHIR / Medplum）

除只读导出外，另提供**推送**端点，把用户 Bundle 推到外部 FHIR 服务器：

```http
POST /api/v1/interop/fhir/push
Authorization: Bearer <patient/admin token>
Content-Type: application/json

{"patient_id": "<patients.id>", "server_url": "http://localhost:8080/fhir"}
```

- `server_url` 省略时读取环境变量 `HAPI_FHIR_URL`（次选 `FHIR_SERVER_URL`）；
- **鉴权/权限**：需要用户 token（复用 `AuthContextMiddleware` 上下文），且只能推送
  自己账户下的用户（`patients.account_id` 必须匹配当前账户；`admin/super_admin` 例外）；
- **未配置服务器地址** → `400`（明确提示传 `server_url` 或设置 `HAPI_FHIR_URL`）；
- **上游超时**（默认 15s）→ `504`；**上游 4xx/5xx / 网络错误** → `502`（含原因）；
- 自动把本系统的 `searchset` Bundle 转换为 `transaction` Bundle（补
  `entry.request = {method: "PUT", url: "<Type>/<id>"}`），外部服务器据此 upsert 资源。

相关代码：

| 位置 | 说明 |
| --- | --- |
| `clinical/fhir_client.py::resolve_server_url` | 显式参数 > `HAPI_FHIR_URL` > `FHIR_SERVER_URL` |
| `fhir_client.py::build_bundle_endpoint` | `{base}/Bundle`，可用 `FHIR_PUSH_PATH` 覆盖（空串=直接 POST base） |
| `fhir_client.py::to_transaction_bundle` | searchset → transaction（补 `entry.request`） |
| `fhir_client.py::push_bundle_to_server` | httpx POST `application/fhir+json`，返回 status/location |
| `clinical_controller.py::fhir_push` | 鉴权/权限/Bundle 生成/错误映射（400/401/403/404/502/504） |

环境变量：

| 变量 | 默认 | 说明 |
| --- | --- | --- |
| `HAPI_FHIR_URL` | 空 | 默认外部 FHIR 服务器地址（如 `http://hapi-fhir:8080/fhir`） |
| `FHIR_SERVER_URL` | 空 | 次选默认地址（兼容其他命名） |
| `FHIR_PUSH_PATH` | `/Bundle` | 推送路径；设为空串则 POST 到 base URL |
| `FHIR_PUSH_TIMEOUT` | `15` | 推送超时秒数 |

调用示例：

```bash
# 1) 先取用户/管理员 token（管理员示例）
curl -s -X POST http://localhost:7640/api/v1/admin/login \
  -H "Content-Type: application/json" \
  -d '{"username":"admin@qq.com","password":"admin@qq.com"}'

# 2) 推送到外部 HAPI FHIR（server_url 也可省略，改用 HAPI_FHIR_URL）
curl -s -X POST http://localhost:7640/api/v1/interop/fhir/push \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"patient_id":"<patients.id>","server_url":"http://localhost:8080/fhir"}'
```

成功响应（项目统一信封）：

```json
{"Code":"Success","Success":true,"Data":{
  "patient_id":"<id>","server_url":"http://localhost:8080/fhir",
  "endpoint":"http://localhost:8080/fhir/Bundle","status_code":200,
  "location":"http://localhost:8080/fhir/Patient/<id>/_history/1",
  "bundle_type":"transaction","total":3,
  "upstream_resource_type":"Bundle"}}
```

---

## 6. 舌象 CV 适配器（`TONGUE_CV_URL`，外部独立服务）

### 6.1 能力状态与行为

- **状态：可用（可选启用）**。配置了 `TONGUE_CV_URL` 时优先调用外部舌象 CV 服务；
  未配置、超时（默认 8s）、HTTP 5xx、返回体非法/为空时**自动降级**现有
  `VISION_SERVICE`/`VISION_MODEL` 多模态 LLM 视觉分析，**不向上抛错**；
- 降级时日志为 `WARNING`（含 `fallback` 语义）：`外部舌象 CV 服务不可用（...），自动降级多模态 LLM 视觉分析`；
- 未配置时日志为 `DEBUG`，直接走 LLM（不发起任何 HTTP 请求）；
- 成功时日志为 `INFO`（舌色/舌形/苔色/苔质）。

### 6.2 配置

| 环境变量 | 默认 | 说明 |
| --- | --- | --- |
| `TONGUE_CV_URL` | 空 | 外部服务根地址，如 `http://tongue-cv:8081`；为空 = 不使用 CV |
| `TONGUE_CV_PATH` | `/analyze` | 分析路径，最终请求 `{TONGUE_CV_URL}{TONGUE_CV_PATH}` |
| `TONGUE_CV_TIMEOUT` | `8` | 请求超时秒数 |
| `TONGUE_CV_HEALTH_PATH` | `/health` | `check_cv_health()` 探测路径（可选） |

请求/响应契约（适配器侧）：

```http
POST {TONGUE_CV_URL}{TONGUE_CV_PATH}
Content-Type: application/json

{"image_url": "https://.../tongue.jpg", "additional_info": "可选：症状描述"}
```

响应 JSON 支持以下**任意等价字段**（蛇形/驼峰/中文皆可，也支持 `data`/`result` 包装层）：

| 统一字段 | 可用键名 |
| --- | --- |
| tongue_color | `tongue_color` / `tongueColor` / `tongue` / `舌色` / `舌质` |
| tongue_shape | `tongue_shape` / `tongueShape` / `shape` / `舌形` / `舌体` |
| coating_color | `coating_color` / `coatingColor` / `coating_colour` / `苔色` |
| coating_texture | `coating_texture` / `coatingTexture` / `coating` / `苔质` / `苔色质地` |
| （合并） | 无 `coating_texture` 时用 `coating_thickness`（苔厚薄）+ `coating_moisture`（苔润燥）合并 |
| analysis | `analysis` / `description` / `summary` / `report` / `分析` / `舌象描述` |
| syndrome_hints | `syndrome_hints` / `syndromeHints` / `syndromes` / `症型`…（list 或分隔字符串） |

健康检查（代码层）：`TongueAnalyzer().check_cv_health()` 返回
`{"configured","reachable","url","status_code","error"}`；配置快照：`cv_info()`。

### 6.3 部署 TongueDiagnosis 独立服务（外部部署，不内置）

TongueDiagnosis 是一个开源的舌诊 CV/Web 项目，建议**独立容器/进程部署**，
本仓库仅通过 HTTP 调用，不内嵌其代码：

```bash
# 1) 外部部署（示例，需按上游 README 准备模型权重/依赖；不是本仓库的一部分）
git clone https://github.com/TonguePicture-SKaRD/TongueDiagnosis.git
cd TongueDiagnosis
# 2) 按上游 README 启动（Docker 或 Python 直跑），假设服务暴露在 http://127.0.0.1:8081
# 3) 本系统配置（backend 环境变量，compose 由部署方自行加在外部 override，不改本仓库 compose）
TONGUE_CV_URL=http://tongue-cv:8081
TONGUE_CV_PATH=/analyze
TONGUE_CV_TIMEOUT=8
```

注意：

- 上游服务的实际路由/返回字段可能与本适配器契约不同——优先在其前面加一层极薄的
  **sidecar/nginx 路径与字段适配**，或直接实现上述 `POST /analyze` 契约的小服务；
  **不要直接修改本仓库去内嵌上游代码**。
- 若外部服务不可用，本系统自动降级 LLM，舌诊功能不受阻断。

### 6.4 AGPL-3.0 许可注意事项（重要）

`TonguePicture-SKaRD/TongueDiagnosis` 采用 **GNU AGPL-3.0**
（已在仓库 `LICENSE` 中确认，见 <https://github.com/TonguePicture-SKaRD/TongueDiagnosis>）。
使用/部署时注意：

1. **不改则用**：以未修改的独立服务运行，通过网络调用通常不传染本仓库代码；
   但保留其版权与许可声明、随附 AGPL 文本；
2. **修改需开源**：AGPL §13 要求：若你修改该程序并让用户通过网络与之交互，
   必须向这些网络用户提供对应源码（Corresponding Source）的获取方式；
3. **不要复制代码进本仓库**：把 AGPL 代码嵌入/改编进 `zhongyi-agentic` 会使
   该部分及与其结合的代码受 AGPL 约束，与当前仓库许可策略不符——保持
   **进程/容器边界 + HTTP 接口**是最稳妥做法；
4. **分发场景**：若随产品分发该镜像，需同时提供其源码（含你的修改）与许可文本；
   若仅内部部署，仍建议对外提供源码链接以满足 §13 的合规预期；
5. 本文件不构成法律意见，商用前请法务复核。

---

## 7. 如何对接外部 FHIR 系统（外部部署，不内置）

本系统只提供**只读 FHIR 导出**；OpenEMR / OpenMRS / Medplum / HAPI FHIR
均作为**外部系统单独部署**，不在本仓库内置。常见三种集成模式：

1. **Pull（外部系统定时拉取）**：外部 FHIR 客户端（或中间服务）调用本系统
   `/api/v1/interop/fhir/Bundle?patient_id=...`，把返回的资源按其映射规则导入。
2. **Mediation（中间适配层）**：编写同步脚本，把本系统 Bundle（searchset）转换为
   目标系统的操作（例如把 Patient 的 `identifier` 映射到目标系统 MR 号），
   遇到自定义 TCM 编码时通过 ConceptMap/display 兼容。
3. **Push（导出后写到外部 FHIR）**：把资源合并为 FHIR `transaction` Bundle 后
   POST 到外部 FHIR 服务器（本系统的 `searchset` Bundle 需由脚本改写
   `type=transaction` 并补 `entry.request`）。

### 7.1 HAPI FHIR（本地/私有部署）联调步骤

```bash
# 1) 外部独立部署 HAPI FHIR（示例，不是本仓库的一部分；首次拉镜像较慢）
docker run -d --name hapi-fhir -p 8080:8080 hapiproject/hapi:latest
# 等待就绪（返回 CapabilityStatement 即 ready）
curl -s http://localhost:8080/fhir/metadata | head -c 120

# 2) 确认本系统能导出该用户 Bundle
curl -s "http://localhost:7640/api/v1/interop/fhir/Bundle?patient_id=<patients.id>" -o bundle.json

# 3) 方式 A：用本系统推送端点（推荐；自动转 transaction Bundle）
#    先取 token（管理员示例，用户 token 亦可）
TOKEN=$(curl -s -X POST http://localhost:7640/api/v1/admin/login \
  -H "Content-Type: application/json" \
  -d '{"username":"admin@qq.com","password":"admin@qq.com"}' \
  | python -c "import sys,json;print(json.load(sys.stdin)['Data']['access_token'])")

curl -s -X POST http://localhost:7640/api/v1/interop/fhir/push \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d '{"patient_id":"<patients.id>","server_url":"http://localhost:8080/fhir"}'
# -> {"Code":"Success","Data":{"endpoint":"http://localhost:8080/fhir/Bundle","status_code":200,...}}

# 4) 方式 B：外部系统主动拉取（Pull）
curl -s "http://localhost:7640/api/v1/interop/fhir/Bundle?patient_id=<patients.id>" \
  -H "Accept: application/fhir+json" -o bundle.json
# 把 searchset 转 transaction 后 POST 到 HAPI（本仓库 fhir_client.to_transaction_bundle 可复用）
curl -s -X POST "http://localhost:8080/fhir/Bundle" \
  -H "Content-Type: application/fhir+json" --data-binary @transaction-bundle.json

# 5) 在 HAPI 侧验证资源已写入
curl -s "http://localhost:8080/fhir/Patient/<patients.id>"
curl -s "http://localhost:8080/fhir/Observation?subject=Patient/<patients.id>"
```

排障：

- `push` 返回 400：未配置服务器地址（传 `server_url` 或设 `HAPI_FHIR_URL`）；
- `push` 返回 502：HAPI 未就绪/端口不通/上游 4xx-5xx（响应的 `Details.errors[0]` 有原因）；
- `push` 返回 504：HAPI 超时（默认 15s，可用 `FHIR_PUSH_TIMEOUT` 调大）；
- HAPI 拒绝 `meta.tag`/自定义 code system：在 HAPI 注册 CodeSystem，或改用标准
  词表映射；自定义 `tcm-observation` 编码建议同时保留 `text`/`display`。

### 7.2 Medplum（托管 FHIR）

1. 在 Medplum 创建 Project，获取 Client ID/Secret（OAuth2）；
2. 用 `client_credentials` 换 token，把本系统 Bundle 转成 `transaction` Bundle 后：
   ```bash
   curl -s -X POST "https://api.medplum.com/fhir/R4/" \
     -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/fhir+json" \
     --data-binary @transaction-bundle.json
   ```
3. 也可以让本系统直接推：`POST /api/v1/interop/fhir/push` 传
   `server_url="https://api.medplum.com/fhir/R4"`（需把 Medplum token 用于外部服务器时，
   先确认本系统 `push` 不带外部鉴权头——当前仅支持公开/内网 FHIR 服务器，Medplum 需在
   前置代理补 `Authorization`，或使用方式 B 由外部脚本携带 token 推送）；
4. 需要注意 Medplum 对 `meta.tag`、自定义 extension 的接受度；可维护一份
   ConceptMap（本系统 code → Medplum 标准码）。

> 说明：本系统 `push` 端点**不转发调用方 token 给外部服务器**（避免凭据扩散）；
> 需要外部鉴权的托管服务，请使用方式 B（外部脚本携带各自凭据）或在前置网关注入。

### 7.3 OpenEMR（自带 FHIR API）

- 部署：标准 OpenEMR Docker 栈（外部独立部署）；管理后台启用 **FHIR API**；
- 接口：`/apis/default/fhir`（R4），需 OAuth2（系统级 client 或用户授权）；
- 对接方式：用 OpenEMR 的 FHIR client 拉取本系统 Patient/Observation/Condition，
  或写同步脚本把本系统资源映射为 OpenEMR 的 `Patient`、`Observation`（舌象写入
  自定义 observation code）、`Condition`（西医诊断需自行映射 ICD-10 到 OpenEMR 的
  code type）；
- 中医舌象在 OpenEMR 中无标准字段，建议使用 Observation + 自定义 code system，
  并在 display 中保留中文描述。

### 7.4 OpenMRS（FHIR2 模块）

- 部署：OpenMRS 3.x + `fhir2` 模块（外部独立部署）；
- 接口：`/ws/fhir2/R4`，Basic Auth 或 OAuth2；
- 对接方式：把本系统 Patient（identifier）先映射为 OpenMRS Patient（MRN/identifier
  type），再导入 Observation/Condition；
- 注意 OpenMRS 强依赖其数据模型（Person/Patient/Encounter/Obs），Condition 需
  associated encounter 时由同步脚本补齐。

### 7.5 通用对接检查清单

- [ ] 用户主索引（MRN）映射：本系统 `patients.id`/`account_id` ↔ 目标系统 identifier；
- [ ] 术语映射：ICD-10（WHO vs ICD-10-CM）、自定义 TCM code system、单位（UCUM）；
- [ ] 时区与时间精度：本系统 naive datetime 原样导出（无时区后缀），对接前统一时区；
- [ ] 幂等：以 `资源类型 + id` 作为 upsert 键，避免重复导入；
- [ ] 隐私：对外导出前去标识化、加审计、最小权限。

---

## 8. 注册到应用（已由 Lead 完成）

> 当前源码已注册（Lead 统一完成，未由本任务修改现有文件）：
> `controller/__init__.py:14` `from .clinical_controller import router as clinical_router`；
> `app_config.py:10` 导入、`app_config.py:144` `app.include_router(clinical_router)`。
> 以下代码仅作参考/复查用。

```python
# 1) backend/app/src/controller/__init__.py
from .clinical_controller import router as clinical_router

__all__ += ["clinical_router"]
```

```python
# 2) backend/app/src/common/config/app_config.py
from app.src.controller import (
    account_router, model_config_router, chat_router, conversation_router,
    tongue_analysis_router, knowledge_router, clinical_router,   # ← 新增
)

def register_routers(app: FastAPI) -> None:
    app.include_router(account_router)
    ...
    app.include_router(knowledge_router)
    app.include_router(clinical_router)      # ← 新增：路径已含 /api/v1/clinical 与 /api/v1/interop
```

> `clinical_controller.router` 内已写全路径（`/api/v1/clinical/...`、`/api/v1/interop/fhir/...`），
> 注册时不需要再加 `prefix`。

---

## 9. 验证记录

### 9.1 单元测试（容器内实测）

```bash
docker cp backend/app/src/clinical zhongyi-backend:/app/app/src/
docker cp backend/app/src/agent/tcm_image_analyzer.py zhongyi-backend:/app/app/src/agent/
docker cp backend/app/src/controller/clinical_controller.py zhongyi-backend:/app/app/src/controller/
docker cp backend/tests zhongyi-backend:/app/tests/

docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_clinical_tools tests.test_tongue_cv -v
# Ran 76 tests ... OK   （test_clinical_tools 61 + test_tongue_cv 15）
```

覆盖：8 个计算器 × 2 组已知值 + 边界/异常；ICD-10 精确/别名/编码/模糊；FHIR 资源
构造与必填校验（假数据不连库）；FHIR 推送客户端（httpx mock：成功/超时/上游 5xx/无配置/
路径覆盖/事务转换）；push 端点（401/403/404/400/502/504/成功）；舌象 CV（成功映射、
自定义路径与超时、超时/5xx/非法 JSON/空结果降级、未配置不发起 HTTP、health 探测）。
免责声明字段。

### 9.2 真实服务 curl 验收（`:7640`）

```text
GET  /api/v1/clinical/calculators                     -> HTTP 200 Code=Success count=8
POST /api/v1/clinical/calculators/bmi                 -> HTTP 200 value=22.86 kg/m² 正常
POST /api/v1/clinical/calculators/bmi（缺 height_cm）  -> HTTP 400 BadRequest field=height_cm
GET  /api/v1/clinical/icd10?q=发热                     -> HTTP 200 R50.9 发热 (matched_on=name_zh)
GET  /api/v1/clinical/icd10?q=发烧（别名）              -> HTTP 200 R50.9 发热 (matched_on=alias)
GET  /api/v1/interop/fhir/metadata                    -> HTTP 200 application/fhir+json
                                                         CapabilityStatement 4.0.1
                                                         resources=[Patient, Observation, Condition]
GET  /api/v1/interop/fhir/Patient/<id>                -> HTTP 200 Patient id=<id>
GET  /api/v1/interop/fhir/Bundle?patient_id=<id>&_count=10
                                                      -> HTTP 200 Bundle searchset total=1
GET  /api/v1/interop/fhir/Patient/not-a-uuid          -> HTTP 404 OperationOutcome not-found
```

关键响应片段：

```json
// POST /api/v1/clinical/calculators/bmi
{"Code":"Success","Data":{"value":22.86,"unit":"kg/m²",
 "interpretation":{"level":"正常","text":"体重指数在 18.5–23.9 的正常范围内。"},
 "formula":"BMI = weight(kg) / height(m)²","disclaimer":"本计算器仅用于医学教育..."}}

// GET /api/v1/clinical/icd10?q=发烧
{"Code":"Success","Data":{"query":"发烧","results":[
 {"code":"R50.9","name_zh":"发热","matched_on":"alias"}]}}

// GET /api/v1/interop/fhir/metadata
{"resourceType":"CapabilityStatement","fhirVersion":"4.0.1","kind":"instance",
 "format":["json"],"rest":[{"mode":"server","resource":[
  {"type":"Patient"},{"type":"Observation"},{"type":"Condition"}]}]}
```

> 注册前曾用容器内临时实例（仅注入路由、不改源码，端口 7801）完成同一组 curl 验证；
> Lead 重建后已改用真实服务 `:7640` 验收，临时实例与端口均已清理。

#### 9.2.1 FHIR 外推 push 实测（`:7640`，容器内 mock FHIR 服务作为外部服务器）

```text
POST /api/v1/interop/fhir/push（无 token）              -> HTTP 401 Unauthorized
POST .../push（有 token，无 server_url/env）             -> HTTP 400 BadRequest
   Message: 未配置外部 FHIR 服务器地址：请在 body 传 server_url，或设置环境变量 HAPI_FHIR_URL
POST .../push（server_url=http://127.0.0.1:7900/fhir）  -> HTTP 200 Success
   Data: {"patient_id":"7524b16d-...","endpoint":"http://127.0.0.1:7900/fhir/Bundle",
          "status_code":200,"location":"http://127.0.0.1:7900/fhir/Patient/p1/_history/1",
          "bundle_type":"transaction","total":1,"upstream_resource_type":"Bundle"}
POST .../push（server_url=http://127.0.0.1:7901/fhir 无人监听）-> HTTP 502 BadGateway
   errors: [{"code":"fhir_push_failed","message":"推送 FHIR Bundle 网络错误: All connection attempts failed",
             "endpoint":"http://127.0.0.1:7901/fhir/Bundle"}]
```

mock 外部服务器收到的请求（证明转换正确）：

```text
MOCK_FHIR POST path=/fhir/Bundle type=transaction entries=1
  methods=[('PUT', 'Patient/7524b16d-8827-4e8c-bb98-d1da54509946')]
```

#### 9.2.2 舌象 CV 适配器实测（容器内 mock CV 服务）

```text
POST http://127.0.0.1:7900/analyze  (TONGUE_CV_URL 配置后优先调用)
  -> 映射结果: {"tongue_color":"淡红","tongue_shape":"胖大","coating_color":"白",
               "coating_texture":"薄、润","analysis":"mock CV：舌淡红，舌体胖大，苔薄白润",
               "syndrome_hints":["气虚","湿盛"]}   # 未调用 LLM
GET  http://127.0.0.1:7900/health
  -> {"configured": true, "reachable": true, "status_code": 200}
CV 指向不可达地址（127.0.0.1:7901）
  -> WARNING 外部舌象 CV 服务不可用（ConnectError: All connection attempts failed），自动降级多模态 LLM 视觉分析
  -> 返回 LLM 结果（fallback_ok=True，未向上抛错）
```

> 验证后 mock 服务已停止、端口 7900 已释放、容器内临时文件已清理；
> `:7640` 主服务 `/health` 仍 200。

### 9.3 生效与回滚

- 生效：路由已由 Lead 注册并重建（2026-11-19）。本次外部适配器（G/H）通过
  `docker cp` + `docker restart zhongyi-backend` 在运行容器内验证通过（2026-11-20），
  正式生效仍需 Lead 最终重建 backend 镜像（把 `tcm_image_analyzer.py`、
  `clinical_controller.py`、`clinical/fhir_client.py` 一并打进镜像）；
- 回滚：删除 `clinical/` 目录、`clinical_controller.py`、`test_clinical_tools.py`、
  `test_tongue_cv.py` 与本文件，还原 `agent/tcm_image_analyzer.py` 的 CV 适配改动，
  移除 §8 两处注册代码，重建 backend；
- 无数据库迁移、无 Docker/Compose 变更、无前端变更。

---

## 10. 限制与后续

1. eGFR 仅成人肌酐公式（CKD-EPI 2021 去种族），不适用于儿童、妊娠、急性肾损伤、
   极端肌肉量；未提供 cystatin C 联合公式。
2. 评分阈值采用主流指南版本；本地指南差异需在部署时确认（代码内 `reference` 已注明）。
3. ICD-10 为自建 127 条常见映射，不是完整编码库；不能用于病案首页/医保结算。
4. FHIR 导出为只读且**未含 Encounter/MedicationRequest/DiagnosticReport**；
   舌象/辨证使用自定义 code system，外部系统需要映射或保留 display 文本。
5. FHIR 端点未鉴权（与知识库接口一致）；生产必须加强鉴权与审计（见 §5.4）。
6. 计算器与 FHIR 均为确定性逻辑，不调用 LLM，适合做 Agent 的可审计工具后端；
   若接入 Agent 工具调用，建议对"评分结果"仍要求医生复核并保留免责声明。
7. FHIR `push` 端点**不把调用方的 token 转发给外部服务器**（避免凭据扩散）；需要
   外部鉴权的托管服务（如 Medplum）请用"外部脚本携带凭据拉取/推送"或在前置网关注入；
   当前 push 也未做外部服务器白名单/SSRF 防护，生产必须限制 `server_url` 目标（内网白名单）。
8. 舌象 CV 依赖外部独立服务（AGPL-3.0 的 TongueDiagnosis 等），上游路由/字段可能不同，
   需 sidecar 适配；未配置时默认走 LLM，功能不阻断。AGPL 合规注意见 §6.4。

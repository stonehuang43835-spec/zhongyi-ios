# 临床预防保健 + LOINC/FHIR 互操作（task-77）

> 目标：给「云医」补上**预防保健建议**（疫苗/筛查/体检/生活方式）与**术语/FHIR 互操作**能力：
> 内置中国儿童 NIP 程序与成人疫苗/筛查规则（可解释、带来源），内置 ≥60 个常见检验 LOINC 映射，
> 支持 FHIR R4 Observation Bundle 的 **dry_run 预览导入**。
>
> 约束：纯内置规则（不联网、不新增依赖）；pydantic 模型；统一信封；不改 Lead 文件/前端/compose；
> `docker cp + unittest` 验证，不重启 backend。

---

## 1. 模块与接口

| 文件 | 内容 |
|---|---|
| `backend/app/src/clinical/preventive.py` | 疫苗/筛查/体检/生活方式规则引擎（pydantic 输出、输入归一化、来源、免责声明） |
| `backend/app/src/clinical/interop.py` | LOINC 内置子集（75 条）搜索/映射；FHIR R4 Observation Bundle 解析与 dry_run 预览/写库降级 |
| `backend/app/src/controller/preventive_interop_controller.py` | FastAPI `router`（`/api/v1/clinical`），统一信封 |
| `backend/tests/test_preventive_interop.py` | 57 条测试（规则边界/LOINC/FHIR/独立 FastAPI include） |

API：

| 方法 | 路径 | 说明 |
|---|---|---|
| GET | `/api/v1/clinical/preventive/recommendations?age=&sex=&risk_factors=` | 全部建议（疫苗+筛查+体检+生活方式） |
| GET | `/api/v1/clinical/preventive/vaccines?age=&sex=&risk_factors=` | 疫苗建议 |
| GET | `/api/v1/clinical/preventive/screenings?age=&sex=&risk_factors=` | 筛查建议 |
| GET | `/api/v1/clinical/preventive/lifestyle?age=&sex=&risk_factors=` | 生活方式建议 |
| GET | `/api/v1/clinical/interop/loinc?q=&limit=` | LOINC 子集搜索 + 子集统计 |
| GET | `/api/v1/clinical/interop/loinc/{code}` | 按代码查询 |
| POST | `/api/v1/clinical/interop/fhir/import?dry_run=true\|false` | 导入 FHIR Bundle（body 为 Bundle JSON） |

响应信封（与项目一致）：`{"RequestId","Code","Message","HostId","Data","Success"}`。
只读公开；`dry_run=false` 写库需要登录（未登录返回 `Success=false` 的 401 语义信封）。

---

## 2. 预防保健规则口径

### 2.1 输入归一化

- `sex`：`male/female/other`，兼容 `男/女/男性/女性`；
- `risk_factors`：逗号分隔，中文/英文别名归一化（`吸烟→smoking`、`高血压→hypertension`、
  `糖尿病→diabetes`、`肥胖/超重→obesity`、`家族史→family_history`、`乙肝→hepatitis_b`、
  `妊娠→pregnancy`、`免疫抑制→immunosuppression`、`绝经→menopause` 等，未知项保留原文）；
- `age`：0-120，非法/越界 → 400 信封（规则层抛 `ValueError`）。

### 2.2 儿童疫苗（中国国家免疫规划 NIP）

| 月龄 | 疫苗 |
|---|---|
| 出生时 | 乙肝第1剂、卡介苗 |
| 1 月 | 乙肝第2剂 |
| 2 月 | 脊灰灭活第1剂 |
| 3 月 | 脊灰第2剂、百白破第1剂 |
| 4 月 | 脊灰第3剂、百白破第2剂 |
| 5 月 | 百白破第3剂 |
| 6 月 | 乙肝第3剂、流脑A第1剂 |
| 8 月 | 麻腮风第1剂、乙脑减毒第1剂 |
| 9 月 | 流脑A第2剂 |
| 18 月 | 百白破第4剂、麻腮风第2剂、甲肝减毒第1剂 |
| 2 岁 | 乙脑减毒第2剂 |
| 3 岁 | 流脑A第3剂 |
| 4 岁 | 脊灰第4剂 |
| 6 岁 | 白破第1剂、流脑A+C第1剂 |

- 已过月龄：`level=consider` 并提示「核对接种证、咨询补种」；
- 最近未到月龄：输出 `next_due`（如 2 岁儿童 → `36月龄`）；
- ≥7 岁不再输出儿童程序（转成人建议）。

### 2.3 成人疫苗（按年龄/性别/风险）

| 疫苗 | 触发条件 | 级别 |
|---|---|---|
| 流感疫苗 | 所有成人；≥60 或慢病/妊娠/免疫抑制 → recommended，每年 | recommended/consider |
| 肺炎链球菌疫苗 | ≥65；19-64 岁有慢病/吸烟/免疫抑制等 | recommended（高危）/consider |
| 带状疱疹疫苗（重组） | ≥50 岁，2 剂 | recommended |
| HPV 疫苗 | 9-45 岁女性（≤26 recommended，>26 consider）；9-26 岁男性 consider | recommended/consider |
| 乙肝疫苗 | 高危因素（性生活活跃/乙肝丙肝/肝病/职业暴露/免疫抑制/透析） | recommended |
| 破伤风（含白喉） | ≥18 岁，每 10 年加强 | recommended/consider |

### 2.4 筛查

| 筛查 | 触发条件 | 频率 |
|---|---|---|
| 高血压 | ≥18 | 每年≥1 次；35+ 每年 |
| 糖尿病 | ≥40 或超重/家族史/高血压/血脂异常 | 每年 |
| 血脂 | ≥20（40+ 每年，20-39 每5年） | — |
| 超重/肥胖（BMI/腰围） | ≥18 | 每 1-2 年 |
| 宫颈癌（HPV+TCT） | 女性 25-65 | 每 3-5 年 |
| 乳腺癌（超声/钼靶） | 女性 ≥40 | 每 1-2 年 |
| 结直肠癌 | 45-75 | FIT 每年或肠镜 5-10 年 |
| 肺癌（LDCT） | 50-74 且吸烟/慢阻肺/家族史 | 每年 |
| 肝癌（AFP+超声） | 乙肝/丙肝/肝病 | 每 6 个月 |
| 骨质疏松（DXA） | 女性≥65、男性≥70、绝经后高危 | — |
| 抑郁（PHQ-2/9） | ≥18 | 每年或情绪低落≥2 周 |
| 慢性肾病（eGFR+尿白蛋白） | 糖尿病/高血压/肾病 | 每年 |

### 2.5 体检与生活方式

- 体检：基本测量、血常规、尿常规、肝功、肾功、血脂、血糖/HbA1c、心电图（40+）；
  40+ 腹部超声；50+/吸烟胸部影像；女性乳腺/妇科；男性 50+ PSA（discuss）；
  65+/绝经骨密度；糖尿病眼底/足部；肝病肝癌筛查；
- 生活方式：运动（每周 150min 中等强度 + 2 次抗阻）、饮食（蔬果/少盐<5g/少糖）、
  睡眠（7-9h）、体重管理；吸烟者戒烟、饮酒者限酒；≥60 岁防跌倒训练。

### 2.6 来源与免责声明

- 来源字段：`中国国家免疫规划（NIP）`、`中国高血压防治指南`、`中国2型糖尿病防治指南`、
  `中国血脂管理指南`、`中国抗癌协会/国家癌症中心筛查指南`、`中国原发性骨质疏松症诊疗指南`、
  `中国抑郁障碍防治指南`、`中国居民膳食指南/WHO`、`成人健康体检基本项目专家共识`；
- 每条建议都有 `level`（recommended/consider/discuss）、`when`、`why`、`source`；
- 整体 `disclaimer`：**不是个体化医疗建议，不能替代面诊/体检报告解读/接种禁忌评估**。

---

## 3. 样例输出

### 3.1 40 岁女性（无特殊风险）

`sample_advice_40_female()` → counts `{vaccine: 3, screening: 7, checkup: 11, lifestyle: 4}`：

- 疫苗：流感（consider）、HPV（consider，9-45 岁女性）、破伤风（recommended）；
- 筛查：高血压、糖尿病（40+）、血脂（40+）、超重/肥胖、宫颈癌（25-65）、
  乳腺癌（40+）、抑郁（consider）；
- 体检 11 项（含乳腺超声、妇科 TCT/HPV、腹部超声等）；
- 生活方式 4 项（运动/饮食/睡眠/体重）。

### 3.2 65 岁男性（高血压 + 吸烟）

`sample_advice_65_male()` → counts `{vaccine: 4, screening: 8, checkup: 11, lifestyle: 6}`：

- 疫苗：流感（recommended）、肺炎链球菌（recommended）、带状疱疹（recommended）、破伤风；
- 筛查：高血压、糖尿病、血脂、肥胖、结直肠癌（45-75）、**肺癌（50-74 + 吸烟）**、
  抑郁、慢性肾病（高血压）；
- 体检 11 项（含胸部影像、前列腺 PSA discuss；骨密度不满足男性 70+ 条件不输出）；
- 生活方式：运动/饮食/睡眠/**戒烟**/体重/防跌倒（6 项）。

---

## 4. LOINC 内置映射（75 条，离线）

- 模块：`app/src/clinical/interop.py`；`LOINC_MAP`（75 条）、`search_loinc(q, limit)`、
  `map_lab_name(name)`、`get_loinc(code)`、`loinc_stats()`；
- 映射优先精确中文名/简称，再最短包含匹配；避免 `K`/`Hb` 这类短名误匹配英文单词；
- API：`GET /api/v1/clinical/interop/loinc?q=肌酐` 返回条目 + 子集统计。

| LOINC | 中文常用名 | 英文 display | 分类 | 单位 |
|---|---|---|---|---|
| 10839-9 | 肌钙蛋白I | Troponin I.cardiac | 心肌标志物 | ng/L |
| 13457-7 | 低密度脂蛋白胆固醇 | Cholesterol in LDL (calculated) | 血脂 | mmol/L |
| 13969-1 | 肌酸激酶同工酶 | Creatine kinase.MB | 心肌标志物 | ng/mL |
| 14743-9 | 末梢血糖 | Glucose in Capillary blood | 糖代谢 | mmol/L |
| 1742-6 | 谷丙转氨酶 | Alanine aminotransferase | 肝功能 | U/L |
| 1751-7 | 白蛋白 | Albumin | 肝功能 | g/L |
| 17856-6 | 糖化血红蛋白（HPLC） | Hemoglobin A1c by HPLC | 糖代谢 | % |
| 17861-6 | 总钙 | Calcium | 电解质 | mmol/L |
| 1798-8 | 淀粉酶 | Amylase | 消化酶 | U/L |
| 1920-8 | 谷草转氨酶 | Aspartate aminotransferase | 肝功能 | U/L |
| 1968-7 | 直接胆红素 | Bilirubin.direct | 肝功能 | umol/L |
| 1975-2 | 总胆红素 | Bilirubin.total | 肝功能 | umol/L |
| 1988-5 | C反应蛋白 | C reactive protein | 炎症 | mg/L |
| 1989-3 | 维生素E | Tocopherol (Vitamin E) | 维生素 | mg/L |
| 2075-0 | 氯 | Chloride | 电解质 | mmol/L |
| 2085-9 | 高密度脂蛋白胆固醇 | Cholesterol in HDL | 血脂 | mmol/L |
| 2089-1 | 低密度脂蛋白（直接法） | Cholesterol in LDL | 血脂 | mmol/L |
| 2093-3 | 总胆固醇 | Cholesterol | 血脂 | mmol/L |
| 2132-9 | 维生素B12 | Cobalamin (Vitamin B12) | 维生素 | pg/mL |
| 2157-6 | 肌酸激酶 | Creatine kinase | 心肌标志物 | U/L |
| 2160-0 | 肌酐 | Creatinine | 肾功能 | umol/L |
| 2276-4 | 铁蛋白 | Ferritin | 铁代谢 | ng/mL |
| 2324-2 | γ-谷氨酰转肽酶 | Gamma glutamyl transferase | 肝功能 | U/L |
| 2345-7 | 空腹血糖 | Glucose | 糖代谢 | mmol/L |
| 2498-4 | 血清铁 | Iron | 铁代谢 | umol/L |
| 2500-7 | 总铁结合力 | Iron binding capacity.total | 铁代谢 | umol/L |
| 2571-8 | 甘油三酯 | Triglyceride | 血脂 | mmol/L |
| 2601-3 | 镁 | Magnesium | 电解质 | mmol/L |
| 2777-1 | 无机磷 | Phosphate | 电解质 | mmol/L |
| 2823-3 | 钾 | Potassium | 电解质 | mmol/L |
| 2885-2 | 总蛋白 | Protein.total | 肝功能 | g/L |
| 2951-2 | 钠 | Sodium | 电解质 | mmol/L |
| 3016-3 | 促甲状腺激素 | Thyrotropin (TSH) | 甲状腺功能 | mIU/L |
| 3024-7 | 游离甲状腺素 | Thyroxine (T4) free | 甲状腺功能 | pmol/L |
| 3026-2 | 总甲状腺素 | Thyroxine (T4) | 甲状腺功能 | nmol/L |
| 30341-2 | 红细胞沉降率 | Erythrocyte sedimentation rate | 炎症 | mm/h |
| 3040-3 | 脂肪酶 | Lipase | 消化酶 | U/L |
| 3051-0 | 总三碘甲状腺原氨酸 | Triiodothyronine (T3) | 甲状腺功能 | nmol/L |
| 30522-7 | 超敏C反应蛋白 | C reactive protein (hs) | 炎症 | mg/L |
| 3053-6 | 游离三碘甲状腺原氨酸 | Triiodothyronine (T3) free | 甲状腺功能 | pmol/L |
| 3084-1 | 尿酸 | Urate | 肾功能 | umol/L |
| 3094-0 | 尿素氮 | Urea nitrogen | 肾功能 | mmol/L |
| 3173-2 | 活化部分凝血活酶时间 | aPTT | 凝血功能 | s |
| 3255-7 | 纤维蛋白原 | Fibrinogen | 凝血功能 | g/L |
| 33762-6 | N端脑钠肽前体 | NT-proBNP | 心肌标志物 | pg/mL |
| 33914-3 | 估算肾小球滤过率 | eGFR predicted | 肾功能 | mL/min/1.73m2 |
| 33959-8 | 降钙素原 | Procalcitonin | 炎症 | ng/mL |
| 4544-3 | 红细胞压积 | Hematocrit | 血常规 | % |
| 4548-4 | 糖化血红蛋白 | Hemoglobin A1c | 糖代谢 | % |
| 48065-7 | D-二聚体 | Fibrin D-dimer FEU | 凝血功能 | mg/L FEU |
| 5770-3 | 尿胆红素 | Bilirubin in Urine | 尿常规 | - |
| 5792-7 | 尿糖 | Glucose in Urine | 尿常规 | - |
| 5794-3 | 尿隐血 | Hemoglobin in Urine | 尿常规 | - |
| 5797-6 | 尿酮体 | Ketones in Urine | 尿常规 | - |
| 5799-2 | 尿白细胞 | Leukocyte esterase in Urine | 尿常规 | - |
| 5802-4 | 尿亚硝酸盐 | Nitrite in Urine | 尿常规 | - |
| 5803-2 | 尿酸碱度 | pH of Urine | 尿常规 | - |
| 5804-0 | 尿蛋白 | Protein in Urine | 尿常规 | - |
| 5808-9 | 尿沉渣红细胞 | RBC in Urine sediment | 尿常规 | /HP |
| 5811-5 | 尿比重 | Specific gravity of Urine | 尿常规 | - |
| 5821-4 | 尿沉渣白细胞 | WBC in Urine sediment | 尿常规 | /HP |
| 5902-2 | 凝血酶原时间 | Prothrombin time (PT) | 凝血功能 | s |
| 6301-6 | 国际标准化比值 | INR | 凝血功能 | - |
| 6598-7 | 肌钙蛋白T | Troponin T.cardiac | 心肌标志物 | ng/L |
| 6690-2 | 白细胞 | Leukocytes | 血常规 | 10^9/L |
| 6768-6 | 碱性磷酸酶 | Alkaline phosphatase | 肝功能 | U/L |
| 718-7 | 血红蛋白 | Hemoglobin | 血常规 | g/L |
| 736-9 | 淋巴细胞百分比 | Lymphocytes/100 Leukocytes | 血常规 | % |
| 770-8 | 中性粒细胞百分比 | Neutrophils/100 Leukocytes | 血常规 | % |
| 777-3 | 血小板 | Platelets | 血常规 | 10^9/L |
| 785-6 | 平均红细胞血红蛋白量 | Mean corpuscular hemoglobin | 血常规 | pg |
| 786-4 | 平均红细胞血红蛋白浓度 | Mean corpuscular hemoglobin concentration | 血常规 | g/L |
| 787-2 | 平均红细胞体积 | Mean corpuscular volume | 血常规 | fL |
| 788-0 | 红细胞分布宽度 | Erythrocyte distribution width | 血常规 | % |
| 789-8 | 红细胞 | Erythrocytes | 血常规 | 10^12/L |

---

## 5. FHIR R4 Observation Bundle 导入

### 5.1 支持的 Bundle

```json
{
  "resourceType": "Bundle",
  "type": "collection",
  "entry": [
    {"resource": {
      "resourceType": "Observation",
      "id": "obs-creatinine",
      "status": "final",
      "code": {"text": "肌酐", "coding": [
        {"system": "http://loinc.org", "code": "2160-0", "display": "Creatinine"}
      ]},
      "valueQuantity": {"value": 88.0, "unit": "umol/L"},
      "effectiveDateTime": "2026-11-01T08:00:00Z",
      "subject": {"reference": "Patient/123"}
    }}
  ]
}
```

### 5.2 解析规则

- 仅接受 `Bundle.entry[].resource.resourceType == "Observation"`，其他资源进 `rejected`；
- `code` 支持 `code.text` / `coding[].code`（LOINC system 或代码形如 `2160-0`）；
  无 LOINC 时按 `code.text` 用 `map_lab_name` 映射；
- 数值取 `valueQuantity.value`（或数值型 `valueString`），缺数值 → rejected；
- `effectiveDateTime` 支持 ISO8601（含 `Z`），非法时间 → rejected；
- 输出：`observations`（全部可解析）、`mapped`（成功映射 LOINC）、`rejected`（结构/数值错误）、
  `preview`（dry_run 下待写入指标：metric_type/value/unit/observed_at/loinc_code）、`warnings`；
- `dry_run=true`：不写库，仅预览；`dry_run=false`：尝试写入 `health_metrics` 表；
  若该表不存在/列不匹配/写库异常 → `persisted=false` + `persist_error` + warnings，
  **自动降级为预览**（当前共享环境没有 health_metrics 表，因此默认只会预览）。

### 5.3 安全

- `dry_run=false` 需要登录（Bearer token 由既有中间件写入请求上下文），未登录返回
  `Success=false` 的 401 语义信封；
- 导入只是数据搬运，不做临床解读；输出 `disclaimer`。

---

## 6. 测试

```bash
docker cp backend/app/src/clinical/preventive.py zhongyi-backend:/app/app/src/clinical/
docker cp backend/app/src/clinical/interop.py zhongyi-backend:/app/app/src/clinical/
docker cp backend/app/src/controller/preventive_interop_controller.py zhongyi-backend:/app/app/src/controller/
docker cp backend/tests/test_preventive_interop.py zhongyi-backend:/app/tests/
docker exec zhongyi-backend sh -c \
  'cd /app && /app/.venv/bin/python -m unittest tests.test_preventive_interop -v'
```

`test_preventive_interop.py` **57 条**：

- 输入归一化（性别/风险别名/去重/非法年龄）；
- 儿童 NIP 年龄边界（出生/2 岁/6 岁/7 岁停止）、成人疫苗（HPV/肺炎/带状疱疹/乙肝/破伤风）；
- 筛查性别/年龄/风险过滤（宫颈/乳腺/结直肠/肺癌/肝癌/骨质疏松/慢性肾病）；
- 体检性别差异、生活方式戒烟、汇总 counts/sources/disclaimer、40F/65M 样例；
- LOINC 子集 ≥60、代码/中文/英文搜索、映射、404；
- FHIR 合法/缺值/非 Observation/非 Bundle/空 entry/非法时间/未映射 LOINC；
- dry_run 不落库、无登录写库降级、写库路径 mock；
- 独立 FastAPI include 的接口信封（200/Success/Data）、422、404/401 语义。

实测：`Ran 57 tests ... OK`（容器内）。

---

## 7. 局限

1. **规则为人群级建议**：未纳入个人既往史、用药、妊娠计划、检验结果等，不能替代面诊；
2. **接种程序以国家/地方最新文件为准**：儿童 NIP 表按公开程序整理，具体以接种证/接种门诊为准；
3. **筛查建议受指南版本影响**：不同学会/年份对起筛年龄与间隔有差异，代码中给出的是常见口径；
4. **LOINC 为内置子集（75 条）**：不是完整 LOINC 术语库，未覆盖的代码会保留原始数据并告警；
5. **FHIR 仅支持 Observation Bundle**：不支持 DiagnosticReport/MedicationRequest 等资源；
   写库目标 `health_metrics` 表在当前环境不存在，非 dry_run 会降级为预览；
6. **中文检验名匹配为启发式**：同义词/缩写覆盖有限，机构报告建议按 LOINC 代码优先。

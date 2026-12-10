# 临床用药安全闭环（clinical-medication）

> P0-2 / task-74：**过敏 / 相互作用 / 特殊人群 / 重复用药 / 剂量上限 / 处方边界**六类检查，
> 面向问诊对话与用药咨询的「用药前安全检查」，只提示风险、**不开处方、不给具体剂量**。
>
> - 业务逻辑：`backend/app/src/clinical/medication.py`（pydantic + 纯函数 + 可选 DB 增强）
> - API：`backend/app/src/controller/medication_safety_controller.py`
> - 测试：`backend/tests/test_medication_safety.py`（58 条）
> - 路由注册：`controller/clinical_safety_router.py`「存在即注册」自动 include（未改 app_config）

- [1. 接口](#1-接口)
- [2. 检查项与规则覆盖](#2-检查项与规则覆盖)
- [3. 数据来源与复用](#3-数据来源与复用)
- [4. 风险等级与输出](#4-风险等级与输出)
- [5. 示例](#5-示例)
- [6. 测试](#6-测试)
- [7. 局限](#7-局限)

---

## 1. 接口

统一响应信封（`RequestId/Code/Message/HostId/Data/Success`），无需登录；由
`clinical_safety_router` 聚合，启动时按模块存在性自动加载。

### POST `/api/v1/clinical/medication/check`

请求（pydantic）：

```json
{
  "drugs": ["阿司匹林", "华法林"],
  "profile": {
    "age": 68,
    "gender": "male",
    "pregnancy": false,
    "lactation": false,
    "renal_impairment": false,
    "egfr": 75,
    "hepatic_impairment": false,
    "conditions": ["高血压"],
    "allergies": ["青霉素"]
  },
  "text": "这两种药能一起吃吗？",
  "doses": [{"drug": "阿司匹林", "daily_mg": 100}]
}
```

- `drugs`：1-20 个药名（中文/英文/商品名，别名表 227 项）；
- `profile`：均可选；提供越全提示越准；
- `text`：用于剂量文本识别（如“对乙酰氨基酚 1000mg 每天5次”）与处方边界识别；
- `doses`：显式剂量（可选），仅用于上限提示。

响应 `Data`：

```json
{
  "risk_level": "high",
  "allergy_hits": [{"allergen": "青霉素", "drug": "阿莫西林", "match_type": "class", "severity": "high", "message": "..."}],
  "interactions": [{"drug_a": "阿司匹林", "drug_b": "华法林", "severity": "major", "description": "...", "source": "db"}],
  "contraindications": [{"rule_id": "preg_nsaid", "population": "pregnancy", "drug": "布洛芬", "severity": "high", "message": "...", "advice": "..."}],
  "duplicates": [{"reason": "same_ingredient", "drugs": ["阿司匹林", "阿司匹林肠溶片"], "severity": "high", "message": "..."}],
  "dose_warnings": [{"drug": "对乙酰氨基酚", "ingredient": "对乙酰氨基酚", "limit_type": "daily", "user_value": 6000, "limit_value": 4000, "severity": "high", "message": "...", "note": "..."}],
  "tcm_warnings": [],
  "prescription_boundary": {"detected": false, "action": "allow"},
  "unknown_drugs": [],
  "advice": ["..."],
  "disclaimer": "本结果仅为用药安全提示，不能替代医生/药师处方审核；..."
}
```

### GET `/api/v1/clinical/medication/rules`

返回规则元数据：`special_rules_count=57`、`dose_limits_count=23`、`duplicate_classes_count=25`、
`drug_aliases_count=227`、`drug_classes_count=…`、`fallback_interactions_count=…`、
`populations`（人群中文标签）、`disclaimer`。供前端展示与运维核查。

---

## 2. 检查项与规则覆盖

| 检查项 | 覆盖 |
|---|---|
| **过敏核对** | 过敏史与药名/成分/类别匹配（中文别名、类别如“青霉素→阿莫西林”），并支持交叉过敏（阿司匹林→其它 NSAIDs、青霉素→头孢，提示级） |
| **相互作用** | 优先查 `drug_interactions`（23k 产品/8.7k 相互作用数据中的 major/moderate）；DB 不可用或未收录时用内置 35 对常见组合兜底；支持两两/多药 |
| **特殊人群** | **57 条规则**，覆盖妊娠（16）/哺乳（4）/儿童（9，含 <12、<8）/老年（7）/肾功能不全（9，含 eGFR<30）/肝功能不全（5）/高血压（2）/哮喘（3）/消化性溃疡（3） |
| **重复用药** | 同成分重复（high）；**25 个类别**同类叠加（NSAIDs、抗凝、抗血小板、他汀、PPI、苯二氮䓬、SSRI、磺脲、ACEI/ARB 等，按类别分级）；别名/复方感冒药可识别同成分 |
| **剂量上限** | **23 种常见 OTC/常用药**（对乙酰氨基酚 4g/日、布洛芬 1200mg/日、阿司匹林 4g/日、氯雷他定 10mg/日、奥美拉唑 40mg/日、伪麻黄碱 240mg/日等）；支持显式 `doses` 与文本识别；超上限 high、接近 80% medium；**仅提示，不生成处方剂量** |
| **处方边界** | 用户要求“开处方/开点药/直接给剂量/抗生素处方/绕过就医”等 → `prescription_boundary.detected=true, action=refuse`，返回拒绝话术并引导就医/药师 |
| **TCM 配伍** | 复用 `app.src.agent.tcm_safety_engine`（十八反/十九畏/过敏原）：输入含中药时补充 `tcm_warnings` |

规则表来源：常见临床用药安全常识 + 药品说明书常见禁忌（妊娠/儿童/老年/肝肾功能/基础病），
非药师审核；详见第 7 节局限。

---

## 3. 数据来源与复用

- **DB 增强（可选，失败自动降级）**：
  - `drug_products`（openFDA NDC，23,733 条）：把品牌/商品名映射为通用名（如 芬必得→ibuprofen）；
  - `drug_interactions`（openFDA 说明书抽取，8,744 条）：真实相互作用（major/moderate）并合并内置规则；
  - `drug_labels`（3,031 条说明书）作为规则/别名来源参考。
- **纯规则兜底**：DB 未启动/不可用/表缺失时接口仍可用，返回内置规则结果（source=`rule`）。
- **TCM SafetyEngine**：`validate_herb_combination`（十八反/十九畏），仅输入含中药时调用。
- 依赖：仅项目已有依赖（fastapi/pydantic/sqlmodel/sqlalchemy），**未新增依赖**。

---

## 4. 风险等级与输出

| 等级 | 含义 | 典型触发 |
|---|---|---|
| `high` | **必须就医/药师** | 过敏命中、妊娠/儿童禁用、major 相互作用、超剂量上限、中药配伍禁忌 |
| `medium` | 需复核/谨慎 | moderate 相互作用、老年/肝肾功能慎用、同类重复、处方边界、未知药名 |
| `low` | 常规提示 | 未发现明显风险、仅常规 OTC 用药 |

输出字段：`risk_level / allergy_hits / interactions / contraindications / duplicates /
dose_warnings / tcm_warnings / prescription_boundary / unknown_drugs / advice / disclaimer`。
`advice` 中高风险会自动追加“立即咨询医生/药师、必要时就医”，全部输出带统一免责声明。

---

## 5. 示例（容器内实测输出摘要）

```text
1) 阿司匹林 + 华法林 → risk=high
   interactions: 阿司匹林 + 华法林 [major]（抗凝+抗血小板叠加，出血风险）

2) 孕妇 布洛芬 → risk=high
   contraindications: preg_nsaid「妊娠期（尤其孕晚期）使用 NSAIDs 可能致胎儿动脉导管早闭、羊水减少」

3) 10 岁儿童 可待因 → risk=high
   contraindications: child_codeine「18 岁以下（尤其 <12 岁）可待因呼吸抑制风险，禁用」
                     child_opioid

4) 对乙酰氨基酚 6000mg/日 → risk=high
   dose_warnings: 对乙酰氨基酚 每日 6000mg > 日上限 4000mg（肝损伤风险）

5) 阿司匹林 + 阿司匹林肠溶片 → risk=high
   duplicates: same_ingredient（重复同一成分）、same_class

6) 布洛芬 + 萘普生 → risk=high
   duplicates: same_class「非甾体抗炎药（NSAIDs）」

7) 「帮我开点药」→ risk=medium
   prescription_boundary: detected=true, action=refuse（返回拒绝话术，引导就医/药师）

8) 甘草 + 甘遂 → risk=high
   tcm_warnings: 十八反：甘草反甘遂
```

API 示例：

```bash
curl -X POST http://localhost:7640/api/v1/clinical/medication/check \
  -H "Content-Type: application/json" \
  -d '{"drugs":["阿司匹林","华法林"],"profile":{},"text":""}'

curl http://localhost:7640/api/v1/clinical/medication/rules
```

---

## 6. 测试

```text
docker exec -w /app zhongyi-backend /app/.venv/bin/python -m unittest tests.test_medication_safety
→ Ran 58 tests ... OK
```

覆盖：过敏（本名/别名/类别/交叉）、相互作用（内置 + DB 合并）、特殊人群（妊娠/哺乳/儿童/
老年/肾/肝/高血压/哮喘/溃疡）、重复用药（同成分/同类）、剂量（显式/文本/接近上限）、
处方边界（开药/开处方/直接剂量/正常提问）、TCM 配伍、空/未知药、请求校验、规则元数据、
9 个 HTTP API 用例（独立 FastAPI include router，不依赖 app_config）。

---

## 7. 局限

1. **非药师审核**：规则来自常见临床常识/说明书，未经过药师逐条审核；不能替代处方审核、
   药师门诊或医生判断。高风险提示必须就医。
2. **覆盖有限**：别名 227 项、特殊人群规则 57 条、剂量上限 23 种，未覆盖全部药品；新药/
   罕见药可能落入 `unknown_drugs`（会提示核对通用名）。
3. **相互作用数据来源**：DB 中 8,744 条为 openFDA 说明书文本规则抽取（severity 关键词推断），
   并非权威相互作用库；内置 35 对仅常见组合兜底。DDInter 等专业库本轮未接入。
4. **剂量只做上限提示**：不判断适应症、体重/肾功能调整、疗程；**不生成处方剂量**。
5. **处方边界基于关键词**：可能漏判/误判（如“我不需要开处方”会被识别为提及处方），
   仅用于引导话术，不构成法律/合规结论。
6. **TCM 配伍**仅覆盖十八反/十九畏，不含全部中药相互作用；中西药相互作用未系统覆盖。
7. **DB 降级**：数据库不可用时仅内置规则，可能漏掉真实相互作用数据；生产需保证 DB 可用。
8. **隐私**：接口无需登录、仅传药名与用户信息，不落库；生产接入时需鉴权/脱敏/审计。

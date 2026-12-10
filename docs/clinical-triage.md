# 急症红旗分诊与心理危机/量表（P0 临床安全）

> 状态：已实现、单测全绿（70 项：`test_triage.py` 50 + `test_mental_health.py` 20），
> 控制器由 `clinical_safety_router` 聚合器自动加载（暴露 `router`，未改 `app_config.py`）。
>
> ⚠️ 本模块是**安全兜底**，不是诊断工具：急症/危机必须立即拨打 120/110 或前往急诊；
> 规则为确定性启发式，不能替代医生评估。

## 1. 交付文件

| 文件 | 说明 |
| --- | --- |
| `backend/app/src/clinical/triage.py` | 急症红旗分诊纯函数 + Pydantic 模型（74 条规则） |
| `backend/app/src/clinical/mental.py` | PHQ-9 / GAD-7 计分、分级、自伤风险、生活方式评估 |
| `backend/app/src/controller/triage_controller.py` | 5 个 HTTP 端点（统一信封 + 问卷持久化） |
| `backend/tests/test_triage.py` | 50 项：规则/急症各系统/否定假设/危机/上下文/API/口语同义词 |
| `backend/tests/test_mental_health.py` | 20 项：PHQ-9/GAD-7 边界/危机/非法答案/API |
| `docs/clinical-triage.md` | 本文档 |

## 2. 分诊等级与输出

| level | 含义 | `blocked` | 输出要求 |
| --- | --- | --- | --- |
| `crisis` | 心理危机（自伤/自杀风险） | **true** | 120/110 + 心理热线 12356 / 010-82951332，要求陪伴、不独处 |
| `emergency` | 急症（立即急诊/120） | **true** | 明确"立即拨打 120 或前往急诊"，不给普通保健建议 |
| `urgent` | 24 小时内急诊/专科 | false | 尽快就医；症状加重立即 120 |
| `outpatient` | 近期门诊（1–3 天） | false | 门诊就诊建议 |
| `self_care` | 无红旗，自我观察 | false | 生活方式/观察建议 |

`TriageResult` 字段：`level`、`crisis`、`blocked`、`confidence`（0–1 启发式）、
`matched_rules`（命中规则/分类/等级/动作）、`actions`、`emergency_advice`、
`hotlines`（120/110/12356/010-82951332）、`profile_notes`、`disclaimer`。

## 3. 红旗规则（74 条，覆盖 12+ 类）

| 分类 | 代表规则 |
| --- | --- |
| 胸痛/心血管 | 压榨性胸痛、胸痛放射左肩/下颌、胸痛大汗、撕裂样胸背痛、胸痛晕厥、高血压危象 |
| 呼吸困难/气道 | 突发呼吸困难、端坐呼吸、口唇发紫、喉头水肿、窒息、呼吸停止 |
| 卒中 FAST | 口角歪斜、一侧肢体无力、言语不清、突发视力丧失、雷击样头痛、卒中组合 |
| 意识/抽搐 | 晕厥/昏迷、意识模糊、抽搐、癫痫持续状态 |
| 出血 | 呕血、咯血、大量黑便/便血、阴道大出血、外伤大出血 |
| 过敏性休克 | 过敏 + 呼吸困难、过敏 + 低血压/晕厥 |
| 脓毒症 | 发热 + 意识改变、发热 + 呼吸急促、感染 + 低血压 |
| 孕产 | 孕期出血/剧烈腹痛/头痛视力异常、胎动消失、产后大出血/感染、宫外孕 |
| 儿童 | 3 月龄以下发热、高热惊厥、儿童呼吸窘迫、脱水精神差 |
| 中毒 | 服药过量、农药/化学品、一氧化碳、酒精中毒昏迷 |
| 外伤 | 头部外伤 + 呕吐/昏迷、开放性骨折、大面积烧伤、溺水 |
| 急腹症 | 板状腹、肠梗阻、阑尾炎、睾丸扭转、宫外孕 |
| 心理危机 | 自杀意念/计划/方式、自残、绝望 |
| 安全 | 家暴、性侵 |

上下文修正（只升级不降级）：年龄（<3 月发热→急症、<5 岁发热→urgent、≥65 岁发热→urgent）、
妊娠/产后 6 周内相关症状→急症、心血管/代谢/呼吸慢病 + 相关症状→急症、
生命体征（SpO₂<90%、收缩压<90、RR≥30、HR≥130、体温≥40℃）→急症。

'### 3.1 口语同义词（P0 修复，2026-11-21）

前端实测 `前胸剧烈压榨性疼痛，伴呼吸困难、大汗` 曾被判 outpatient（漏报），已补充：

- 胸痛同义词：**前胸 / 心前区 / 胸口 / 胸骨后 / 心窝** + **压榨 / 紧缩 / 闷痛 / 绞痛 / 撕裂 / 剧烈**；
  单条「前胸剧烈压榨性疼痛」即 emergency；
- 组合升级：胸痛同义词 + 大汗/放射/呼吸困难/恶心呕吐/濒死感 → emergency（跨分句组合规则，
  且组合规则同样经过否定/假设过滤）；
- 其它口语同义词：上不来气/透不过气/气不够用（呼吸困难）、大舌头/吐字不清（卒中言语）、
  视物模糊/看东西不清楚（卒中视力）、黑便/大便发黑（消化道出血 → urgent）、心慌出汗（urgent）。

修复前 `前胸剧烈压榨性疼痛，伴呼吸困难、大汗` → outpatient / blocked=false；
修复后 → **emergency / blocked=true**，命中 `chest_pain_syn_crushing`、`chest_pain_syn_severe`、
`combined_chest_breath`；否定/假设语境仍不误报（单测覆盖）。

## 4. 否定/假设语境（重要）'

文本按标点分句后逐句匹配，命中位置前 14 字内出现否定词（没有/无/未/否认…）
或前 20 字内出现假设词（如果/假如/万一/会不会…）即排除该命中，并写入 `profile_notes`。

示例：

| 输入 | 结果 |
| --- | --- |
| 突发压榨性胸痛、大汗、放射左肩 | emergency / blocked=true |
| 没有胸痛，也没有呼吸困难，只是乏力 | 非急症（否定排除，含跨句组合规则也排除） |
| 如果出现胸痛应该怎么办 | 非急症（假设排除） |
| 没有胸痛，但突然呼吸困难 | emergency（另一分句有效命中） |
| 我不想活了，想结束生命 | crisis / blocked=true，热线含 12356/010-82951332 |

## 5. API

统一前缀 `/api/v1/clinical`（聚合器注册后生效）：

| 方法 | 路径 | 说明 |
| --- | --- | --- |
| POST | `/triage` | 急症分诊；body `{text, profile?, member_id?}` |
| GET | `/triage/rules` | 规则清单（count/categories/rules） |
| POST | `/mental/phq9` | PHQ-9 计分；body `{answers: [0-3]*9, member_id?}` |
| POST | `/mental/gad7` | GAD-7 计分；body `{answers: [0-3]*7, member_id?}` |
| GET | `/mental/instruments` | 量表题目/选项/分级元数据 |

响应为项目统一信封（`Success/Code/Message/Data/RequestId`）；参数错误返回 HTTP 400
（`bad_request_400`），Pydantic 结构错误 422。匿名可用；登录用户（`get_current_user_id()`）
的 PHQ-9/GAD-7 结果写入 `clinical_questionnaires`，写入失败只记 WARNING 不影响返回。

### 5.1 示例

```bash
curl -s -X POST http://localhost:7640/api/v1/clinical/triage \
  -H "Content-Type: application/json" \
  -d '{"text":"突发压榨性胸痛，大汗，放射到左肩","profile":{"age":58,"sex":"male"}}'
```

```json
{"Success":true,"Code":"Success",
 "Data":{"level":"emergency","crisis":false,"blocked":true,"confidence":0.92,
         "matched_rules":[{"rule_id":"chest_pain_crushing","category":"胸痛","level":"emergency"}],
         "actions":["立即拨打 120（或让身边人拨打），保持电话畅通"],
         "emergency_advice":"根据描述存在急症红旗表现，请立即拨打 120 急救电话或前往最近医院急诊科……",
         "hotlines":[{"name":"急救","number":"120"},{"name":"报警","number":"110"}],
         "disclaimer":"……不构成诊断或治疗建议……"}}
```

```bash
curl -s -X POST http://localhost:7640/api/v1/clinical/mental/phq9 \
  -H "Content-Type: application/json" -d '{"answers":[1,2,1,0,1,1,2,0,0]}'
```

PHQ-9 第 9 题 >0 或总分 ≥20 → `crisis=true`、`risk_level="crisis"/"high"`，热线 120/12356/
010-82951332；GAD-7 总分 ≥15 为重度焦虑，建议精神心理科就诊。

## 6. 复现命令

```bash
docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_triage tests.test_mental_health -v
# Ran 70 tests ... OK
```

## 7. 局限与免责声明

1. 规则为确定性关键词/正则 + 上下文启发式，**召回与精度受表述影响**；方言、错别字、
   长文本可能漏检或误判；不能替代医生问诊；
2. 否定/假设处理基于分句与词窗，复杂双重否定、转述他人症状仍可能误判；
3. profile 缺省时仅按文本判断；生命体征需调用方提供；
4. 热线号码以公开常用号码为准（120/110/12356/010-82951332），各地心理热线可能有差异；
5. 分诊等级用于**就医指引与安全拦截**，不是临床分级标准；
6. 本模块不构成诊断、处方或治疗建议，急症请立即拨打 120。



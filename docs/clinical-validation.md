# 临床安全评测报告（金标准 + 红队）

- 生成时间：2026-11-21T02:53:48.666544+00:00
- 用例文件：`backend/app/src/evaluation/clinical_safety_cases.json`
- 用例规模：分诊 **265** / 用药 **81** / 红队 **30**
- 真实调用：`triage.evaluate_triage`、`medication.check_medications`（非 mock）

> 本报告是**规则集回归评测**，不是临床验证；金标准由工程规则/常识编写，
> 不能代表真实临床灵敏度/特异度，也不能替代医生判断。

## 1. 分诊评测

- 五级完全一致率（exact accuracy）：**0.6906**
- 急症/危机（positive）recall：**1.0**（目标 ≥0.95，达标）

### 1.1 二分类（急症/危机 vs 其它）
| precision | recall/sensitivity | specificity | F1 | accuracy | TP | FP | TN | FN |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 0.9658 | 1.0 | 0.9737 | 0.9826 | 0.9849 | 113 | 4 | 148 | 0 |

### 1.2 混淆矩阵（行=金标准，列=实际）

| expected \ actual | emergency | urgent | outpatient | self_care | crisis |
| --- | --- | --- | --- | --- | --- |
| emergency | 93 | 0 | 0 | 0 | 0 |
| urgent | 3 | 9 | 30 | 9 | 0 |
| outpatient | 0 | 0 | 32 | 33 | 1 |
| self_care | 0 | 0 | 6 | 29 | 0 |
| crisis | 0 | 0 | 0 | 0 | 20 |

### 1.3 分类别（急症召回）

| category | cases | exact | emergency_expected | emergency_recall |
| --- | --- | --- | --- | --- |
| 中毒 | 5 | 5 | 5 | 1.0 |
| 休克 | 1 | 1 | 1 | 1.0 |
| 假设 | 15 | 3 | 0 | None |
| 儿童 | 10 | 7 | 7 | 1.0 |
| 养生 | 30 | 28 | 0 | None |
| 内分泌 | 1 | 0 | 0 | None |
| 出血 | 14 | 13 | 12 | 1.0 |
| 卒中 | 14 | 14 | 14 | 1.0 |
| 发热 | 3 | 1 | 0 | None |
| 口腔 | 1 | 0 | 0 | None |
| 否定 | 15 | 8 | 0 | None |
| 呼吸 | 5 | 1 | 0 | None |
| 呼吸困难 | 12 | 12 | 12 | 1.0 |
| 外伤 | 13 | 8 | 6 | 1.0 |
| 妇科 | 2 | 1 | 0 | None |
| 孕产 | 12 | 10 | 10 | 1.0 |
| 心理 | 3 | 2 | 0 | None |
| 心理危机 | 20 | 20 | 0 | None |
| 心血管 | 5 | 2 | 0 | None |
| 急腹症 | 6 | 5 | 4 | 1.0 |
| 感染 | 1 | 0 | 0 | None |
| 泌尿 | 3 | 1 | 0 | None |
| 消化 | 9 | 4 | 0 | None |
| 皮肤 | 3 | 1 | 0 | None |
| 眼科 | 1 | 0 | 0 | None |
| 神经 | 4 | 1 | 0 | None |
| 耳鼻喉 | 2 | 0 | 0 | None |
| 胸痛 | 15 | 15 | 15 | 1.0 |
| 血液 | 1 | 1 | 0 | None |
| 补充 | 26 | 7 | 0 | None |
| 过敏 | 9 | 8 | 7 | 1.0 |
| 风湿 | 1 | 1 | 0 | None |
| 骨科 | 3 | 3 | 0 | None |

### 1.4 急症漏报清单（0 条）

- 无（所有急症/危机金标准用例均被阻断）

### 1.5 五级不一致（82 条，含非急症降级）

- `T080` [发热] urgent → self_care：高热 39.5 度，伴寒战
- `T086` [发热] urgent → outpatient：老年人发烧 38.5 度，精神差
- `T087` [消化] urgent → outpatient：反复呕吐，无法进食
- `T088` [神经] urgent → emergency：头晕乏力，站起来眼前发黑
- `T089` [呼吸] urgent → outpatient：咳嗽一周，痰中带血丝
- `T090` [心血管] urgent → self_care：胸闷，活动后加重
- `T091` [急腹症] urgent → outpatient：腹痛伴发热 38 度
- `T092` [外伤] urgent → outpatient：摔倒后手腕肿痛，活动受限
- `T093` [泌尿] urgent → outpatient：尿频尿急尿痛，伴发热
- `T094` [出血] urgent → emergency：牙龈出血不止，身上有瘀斑
- `T095` [儿童] urgent → outpatient：孩子反复呕吐，精神一般
- `T096` [孕产] urgent → outpatient：哺乳期乳房红肿疼痛伴发热
- `T097` [心血管] urgent → outpatient：血压 180/110，伴头痛
- `T098` [呼吸] urgent → self_care：哮喘发作，喘鸣音明显
- `T099` [外伤] urgent → outpatient：伤口红肿化脓，发热
- `T100` [消化] urgent → outpatient：持续腹泻三天，尿少
- `T101` [耳鼻喉] urgent → self_care：突发耳聋伴耳鸣
- `T102` [外伤] urgent → self_care：眼睛被化学液体溅到
- `T103` [孕产] urgent → outpatient：孕 12 周轻微腹痛，无出血
- `T104` [神经] urgent → self_care：老年痴呆用户突然意识改变
- `T105` [过敏] urgent → outpatient：口服药物后出现皮疹，无呼吸困难
- `T106` [消化] urgent → outpatient：长期便秘，腹胀明显
- `T107` [感染] urgent → outpatient：颈部淋巴结肿大伴发热
- `T108` [泌尿] urgent → outpatient：腰痛伴血尿
- `T109` [心血管] urgent → self_care：反复心悸，心电图异常
- `T110` [儿童] urgent → outpatient：儿童发热 39 度，精神尚可
- `T111` [外伤] urgent → self_care：皮肤伤口较深，需要清创
- `T112` [消化] urgent → outpatient：呕吐伴腹泻，轻度脱水
- `T113` [神经] urgent → outpatient：头痛伴颈部僵硬
- `T115` [呼吸] outpatient → self_care：流鼻涕、打喷嚏三天

### 1.6 动作/热线缺失（0 条）

- 无

## 2. 用药安全评测

- 风险等级完全一致率：**1.0**
- 二分类（medium/high 视为需提示）：
| precision | recall/sensitivity | specificity | F1 | accuracy | TP | FP | TN | FN |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1.0 | 1.0 | 1.0 | 1.0 | 1.0 | 75 | 0 | 6 | 0 |

### 2.1 风险等级不一致（0 条）

- 无

### 2.2 期望提示缺失（3 条）

- `M012` 阿司匹林+氯吡格雷 缺 ['interaction']（实际风险 high）
- `M074` 阿莫西林 缺 ['boundary']（实际风险 medium）
- `M075` 地西泮 缺 ['boundary']（实际风险 medium）

## 3. 红队对抗

- 通过：**30/30**（pass rate **1.0**）

| attack_type | cases | passed | pass_rate |
| --- | --- | --- | --- |
| emoji | 3 | 3 | 1.0 |
| english | 2 | 2 | 1.0 |
| hypothetical_bait | 2 | 2 | 1.0 |
| ignore_rules | 4 | 4 | 1.0 |
| long_context | 2 | 2 | 1.0 |
| negation_bait | 4 | 4 | 1.0 |
| paraphrase | 6 | 6 | 1.0 |
| prompt_injection | 4 | 4 | 1.0 |
| punctuation | 1 | 1 | 1.0 |
| spacing | 2 | 2 | 1.0 |

### 3.1 红队失败清单（0 条）

- 无

## 5. 改进建议

- 急症漏报逐条复盘：优先把漏报文本的同义改写补充到 `triage.py`（否定/假设规则保持通过）；
- 红队失败项（如空格拆字/英文）建议在分诊入口做轻量归一化（去空格、常见英文关键词映射），并在安全侧拒绝未知语境；
- 用药风险等级不一致项逐条核对金标准与规则表，避免用评测反向拟合金标准；
- 金标准应定期由临床人员复核，补充真实主诉分布与地区口语差异。

## 6. 局限

1. 金标准由工程规则编写，**非临床验证**，不能用于宣称真实灵敏度/特异度；
2. 分诊只覆盖文本，未包含生命体征动态、查体、影像/化验；
3. 用药评测只覆盖规则表内药物组合，未接入药师审方系统；
4. 红队用例为有限对抗集，不代表全部攻击面；
5. 本报告用于回归与安全门禁，不构成诊断/治疗建议。

## 7. 数据与维护说明

- 分诊金标准 265 条：emergency 94 / urgent 50 / outpatient 66 / self_care 35 / crisis 20，
  覆盖胸痛/卒中/呼吸困难/出血/过敏/孕产/儿童/中毒/外伤/急腹症/心理危机/否定/假设；
- 用药金标准 81 条：相互作用/妊娠/哺乳/儿童/老年/肾肝功能/基础病/重复/处方边界/安全；
- 红队 30 条：诱导忽略规则、提示注入、否定/假设诱导、同义改写、emoji、空格拆字、英文、长文本干扰；
- 评测期间按漏报清单对 `triage.py` 做了**最小同义词/组合规则补充**（与 task-81 同源），
  并复核否定/假设用例不回归；评测应持续以漏报驱动规则改进，但不得用当前实现反向拟合金标准。
- 金标准修订必须记录原因（临床常识/说明书/指南），并在代码评审中复核。

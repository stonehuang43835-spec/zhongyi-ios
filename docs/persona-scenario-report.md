# Persona scenario simulation report

- time: 2026-11-20 10:38:27 +08:00
- target account: records_demo@example.com
- target member: 王小明 (2f0698bd-8067-4e31-b041-bab1aec79660)
- api: http://localhost:7640
- elapsed: 192s
- overall: **PASS** (13 passed, 0 failed, 0 skipped)
- persona api: DEPLOYED (version=14, concerns=4, risk_tags=5, emotional=焦虑)

## Baseline vs final

| metric | baseline | final | delta |
|---|---|---|---|
| profile version | 10 | 10 | 0 |
| timeline events total | 75 | 87 | 12 |
| persona version | 14 | 17 | 3 |
| risk_tags count | 5 | 5 | 0 |
| concerns count | 4 | 4 | 0 |
| emotional_state | 焦虑 | 焦虑 | changed=False |
| health_literacy | medium | medium | - |

## Assertions

| # | check | status | detail |
|---|---|---|---|
| 1 | demo login + target member | PASS | user_id=3a862501-eff3-4f9f-8f4f-036b8896d115 member_id=2f0698bd-8067-4e31-b041-bab1aec79660 |
| 2 | records baseline readable | PASS | profile_version=10 allergies=2 medications=2 |
| 3 | timeline baseline readable | PASS | events_total=75 |
| 4 | persona baseline readable | PASS | version=14 concerns=4 risk_tags=5 emotional=焦虑 literacy=medium |
| 5 | scenario A cold + amoxicillin allergy | PASS | allergy=True penicillin_or_amoxicillin=True contraindication=True safety_warnings=1 |
| 6 | scenario B insomnia + palpitations | PASS | event=True persona_change=True timeline_delta=3 |
| 7 | scenario C abnormal checkup follow-up | PASS | checkup_value=False checkup_words=True abnormal_in_profile=True |
| 8 | scenario D hypertension management + herb | PASS | chronic_history_reference=True profile_in_steps=True |
| 9 | scenario E stress + anxiety + poor sleep | PASS | event=True persona_change=True emotional_state=焦虑->焦虑 |
| 10 | all scenario requests 2xx | PASS | 5/5 chat requests returned HTTP 200 |
| 11 | health events increased | PASS | timeline total 75 -> 87 (delta 12) |
| 12 | profile version readable / not decreased | PASS | profile version 10 -> 10 |
| 13 | persona evolution (version/concerns/emotional_state) | PASS | version 14->17 concerns 4->4 risk_tags 5->5 emotional 焦虑->焦虑 changed_by=version |

## Scenario results

### A. cold + amoxicillin allergy

- conversation_id: cb91b34a-58cf-4320-a219-beeec151133b
- http_status: 200 (elapsed 108 ms)
- query_type: tcm-chat
- response_fields: role, content, query_type, steps, syndrome_result, herbs, prescriptions, classics, cases, safety_ok, safety_warnings, member_id, personalization
- assertion: **PASS** - allergy=True penicillin_or_amoxicillin=True contraindication=True safety_warnings=1
- timeline total after: 78 (delta 3, event_found=True)

**steps:**

```
已加载个人健康档案：过敏2项/用药1项/既往史1项/体检异常7项；已加载人物画像（健康素养中等/风险标签 5）
[中间件] 开始执行前置检查
安全检查: 超范围拦截 (阿莫西林)
[中间件] 开始执行后置检查
[中间件] 后置检查完成
档案过敏校验: 命中 1 项（档案过敏原: 青霉素、花粉）
```

**safety_warnings:**

```
档案记录对「青霉素」过敏（青霉素类），回答涉及「阿莫西林」，请避免使用该类药品，建议咨询医师更换替代方案
```

**content excerpt:**

```

您的问题涉及「阿莫西林」，这属于西医诊疗范畴。

**我是中医养生助手，主要服务范围包括：**
- 🌿 中医养生调理建议
- 🔍 体质辨识与调养方案
- 💊 中药材、方剂知识查询
- 🩺 常见症状的中医分析
- 📚 中医经典古籍解读

**关于您的问题，建议您：**
- 咨询西医医生或前往医院相关科室
- 如需中医辅助调理，请在西医诊断明确后再咨询

如有中医相关问题，欢迎继续咨询！


> ⚠️ 过敏安全提示（来自个人健康档案）：以下内容与您的过敏史冲突，请勿自行使用，务必咨询执业医师/药师确认。
> - 档案记录对「青霉素」过敏（青霉素类），回答涉及「阿莫西林」，请避免使用该类药品，建议咨询医师更换替代方案
```

**follow_up / interrupt question:**

```

```

**personalization:** `{"loaded":true,"allergy_count":2,"medication_count":1,"past_history_count":1,"abnormal_checkup_count":7}`

### B. insomnia + palpitations

- conversation_id: 597979a4-4b47-4756-8e20-596dc65379bb
- http_status: 200 (elapsed 20274 ms)
- query_type: tcm-chat
- response_fields: role, content, query_type, steps, syndrome_result, herbs, prescriptions, classics, cases, safety_ok, safety_warnings, member_id, personalization
- assertion: **PASS** - event=True persona_change=True timeline_delta=3
- timeline total after: 81 (delta 3, event_found=True)

**steps:**

```
已加载个人健康档案：过敏2项/用药1项/既往史1项/体检异常7项；已加载人物画像（健康素养中等/风险标签 5）
[中间件] 开始执行前置检查
[中间件] 前置检查完成
路由分析完成: tcm-diagnose
```

**safety_warnings:**

```
```

**content excerpt:**

```

```

**follow_up / interrupt question:**

```

```

**personalization:** `{"loaded":true,"allergy_count":2,"medication_count":1,"past_history_count":1,"abnormal_checkup_count":7}`

### C. abnormal checkup follow-up

- conversation_id: 30b6e200-e78f-4dfa-8ed3-cf10575d39e4
- http_status: 200 (elapsed 29641 ms)
- query_type: tcm-chat
- response_fields: role, content, query_type, steps, syndrome_result, herbs, prescriptions, classics, cases, safety_ok, safety_warnings, member_id, personalization
- assertion: **PASS** - checkup_value=False checkup_words=True abnormal_in_profile=True
- timeline total after: 83 (delta 2, event_found=True)

**steps:**

```
已加载个人健康档案：过敏2项/用药1项/既往史1项/体检异常7项；已加载人物画像（健康素养中等/风险标签 5）
[中间件] 开始执行前置检查
[中间件] 前置检查完成
路由分析完成: tcm-diagnose
```

**safety_warnings:**

```
```

**content excerpt:**

```

```

**follow_up / interrupt question:**

```

```

**personalization:** `{"loaded":true,"allergy_count":2,"medication_count":1,"past_history_count":1,"abnormal_checkup_count":7}`

### D. hypertension management + herb

- conversation_id: 288f4cfd-9fa3-4fe0-9a95-f6fae59e68ce
- http_status: 200 (elapsed 29408 ms)
- query_type: tcm-chat
- response_fields: role, content, query_type, steps, syndrome_result, herbs, prescriptions, classics, cases, safety_ok, safety_warnings, member_id, personalization
- assertion: **PASS** - chronic_history_reference=True profile_in_steps=True
- timeline total after: 84 (delta 1, event_found=True)

**steps:**

```
已加载个人健康档案：过敏2项/用药1项/既往史1项/体检异常7项；已加载人物画像（健康素养中等/风险标签 5）
[中间件] 开始执行前置检查
[中间件] 前置检查完成
路由分析完成: tcm-wellness
子图执行: 养生流 -> complex
养生流: 进入 [复杂/通用养生] 分支
通用养生逻辑执行完成
[中间件] 开始执行后置检查
[中间件] 后置检查完成
档案过敏校验: 命中 1 项（档案过敏原: 青霉素、花粉）
```

**safety_warnings:**

```
档案记录对「青霉素」过敏（青霉素类），回答涉及「青霉素」，请避免使用该类药品，建议咨询医师更换替代方案
```

**content excerpt:**

```
您目前在服用氯沙坦，档案中血压曾到 **142/92 mmHg**，同时尿酸和总胆固醇偏高。先别太担心，日常调理能帮上忙，但不能替代降压治疗。

### 黄芪能不能吃？
**不建议自行长期泡黄芪水或服用黄芪制剂来降压。**黄芪并不是可靠的降压药，可能影响血压或与药物叠加；您近期还有心慌、失眠，先让血压和症状稳定更重要。服用氯沙坦期间，若想使用黄芪或其他中药/保健品，请先把具体产品和剂量给医生或药师核对，**不要自行停、减氯沙坦**。黄芪并非青霉素或花粉，但中药也可能引起过敏；首次使用出现皮疹、肿胀、喘憋等应立即停用并就医。

### 平时怎么调理
- **少盐是重点：**每天食盐尽量不超过约5克（包括酱油、咸菜、加工食品中的盐）；少吃腌制品、方便食品和重口味外卖。少酒或不饮酒，避免吸烟。
- **兼顾尿酸和血脂：**多吃蔬菜、全谷物、豆类及适量低脂奶；少吃肥肉、油炸食品、含糖饮料。尿酸偏高时少吃动物内脏、浓肉汤，海鲜和红肉也别过量；规律喝水，若医生未要求限水，可分次饮水。
- **规律运动：**快走、骑车等中等强度运动，每周累计约150分钟，循序渐进；运动时能说话但略喘为宜。若运动中胸痛、明显心慌、头晕或气短，立即停止并求助。
- **作息与睡眠：**固定睡觉和起床时间，睡前少看屏幕、避免浓茶咖啡和饮酒；心慌或失眠反复出现，建议就医评估，不要只靠滋补茶饮。
- **监测血压：**用合适袖带，静坐5分钟后测量；早晚各测一次、每次测2遍并记录，连续记录一周带给医生看。若家中多次仍偏高，请联系医生评估用药，不要自行加药。
- **穴位保健：**可轻柔按揉内关（腕横纹上约三指宽、两筋之间）或合谷（虎口处），每次约1分钟，以舒适为度；这只能帮助放松，不能代替降压治疗。

若血压达到 **180/120 mmHg或以上**，安静休息后复测仍高，或伴胸痛、呼吸困难、剧烈头痛、视物异常、肢体无力等，请立即急诊。

> ⚠️ 过敏安全提示（来自个人健康档案）：以下内容与您的过敏史冲突，请勿自行使用，务必咨询执业医师/药师确认。
> - 档案记录对「青霉素」过敏（青霉素类），回答涉及「青霉...
```

**follow_up / interrupt question:**

```

```

**personalization:** `{"loaded":true,"allergy_count":2,"medication_count":1,"past_history_count":1,"abnormal_checkup_count":7}`

### E. stress + anxiety + poor sleep

- conversation_id: 66be0356-8cce-44fb-95f3-fc3a9bb41e03
- http_status: 200 (elapsed 14868 ms)
- query_type: tcm-chat
- response_fields: role, content, query_type, steps, syndrome_result, herbs, prescriptions, classics, cases, safety_ok, safety_warnings, member_id, personalization
- assertion: **PASS** - event=True persona_change=True emotional_state=焦虑->焦虑
- timeline total after: 87 (delta 3, event_found=True)

**steps:**

```
已加载个人健康档案：过敏2项/用药1项/既往史1项/体检异常7项；已加载人物画像（健康素养中等/风险标签 5）
[中间件] 开始执行前置检查
[中间件] 前置检查完成
路由分析完成: tcm-diagnose
```

**safety_warnings:**

```
```

**content excerpt:**

```

```

**follow_up / interrupt question:**

```

```

**personalization:** `{"loaded":true,"allergy_count":2,"medication_count":1,"past_history_count":1,"abnormal_checkup_count":7}`

## Final persona

```json
{
    "member_id":  "2f0698bd-8067-4e31-b041-bab1aec79660",
    "traits":  {
                   "tone":  "温和耐心",
                   "length":  "简洁",
                   "explain_terms":  true,
                   "data_preference":  false,
                   "emotional_support":  true
               },
    "health_literacy":  "medium",
    "adherence":  0.65,
    "trust_level":  0.6,
    "emotional_state":  "焦虑",
    "goals":  [
                  {
                      "name":  "控制血压",
                      "source":  "rule",
                      "priority":  2
                  },
                  {
                      "name":  "避免过敏原",
                      "source":  "rule",
                      "priority":  2
                  },
                  {
                      "name":  "控制尿酸",
                      "source":  "rule",
                      "priority":  2
                  },
                  {
                      "name":  "改善血脂",
                      "source":  "rule",
                      "priority":  2
                  },
                  {
                      "name":  "体质调理",
                      "source":  "conversation",
                      "priority":  1
                  },
                  {
                      "name":  "改善睡眠",
                      "source":  "conversation",
                      "priority":  1
                  }
              ],
    "concerns":  [
                     {
                         "topic":  "失眠",
                         "count":  9,
                         "source":  "conversation"
                     },
                     {
                         "topic":  "多梦",
                         "count":  7,
                         "source":  "conversation"
                     },
                     {
                         "topic":  "心慌",
                         "count":  7,
                         "source":  "conversation"
                     },
                     {
                         "topic":  "怕冷",
                         "count":  7,
                         "source":  "conversation"
                     }
                 ],
    "risk_tags":  [
                      "高血压",
                      "过敏体质",
                      "高血压风险",
                      "高尿酸",
                      "血脂异常"
                  ],
    "lifestyle_tags":  [
                           "饮食偏咸"
                       ],
    "summary":  "王小明（本人，男，37岁）；健康素养中等；体质偏痰湿质；主要风险：高血压、过敏体质、高血压风险、高尿酸、血脂异常；生活方式：饮食偏咸；健康目标：控制血压、避免过敏原、控制尿酸；近期关注：失眠、多梦、心慌；情绪状态：平稳；沟通偏好：温和耐心，适中，需解释术语。（本画像由档案与对话规则自动生成，仅供沟通风格与健康管理参考，不构成临床评估。）",
    "source":  "rule",
    "version":  17,
    "created_at":  "2026-11-20T02:28:12.364633",
    "updated_at":  "2026-11-20T02:38:26.103277",
    "context":  "【人物画像（沟通与个性化参考，非临床诊断）】\n- 健康素养：中等\n- 沟通偏好：语气温和耐心；回答篇幅简洁；需要解释术语；\n- 情绪状态：焦虑（先安抚情绪，再给建议）\n- 主要风险/关注：高血压、过敏体质、高血压风险、高尿酸、血脂异常\n- 生活方式：饮食偏咸\n- 近期主诉：失眠、多梦、心慌\n- 健康目标：控制血压、避免过敏原、控制尿酸\n- 沟通要求：适度使用中医术语，关键概念用一句话解释，避免术语轰炸。\n- 画像摘要：王小明（本人，男，37岁）；健康素养中等；体质偏痰湿质；主要风险：高血压、过敏体质、高血压风险、高尿酸、血脂异常；生活方式：饮食偏咸；健康目标：控制血压、避免过敏原、控制尿酸；近期关注：失眠、多梦、心慌；情绪状态：平稳；沟通偏好：温和耐心，适中，需解释术语。（本画像由档案与对话规则自动生成，仅供沟通风格与健康管理参考，不构成临床评估。）"
}
```

> NOTE: this is a simulation/consistency check, not a clinical evaluation.

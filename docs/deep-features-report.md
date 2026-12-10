# Deep features end-to-end verification report

- time: 2026-11-20 12:01:41 +08:00
- account: records_demo@example.com
- member: 2f0698bd-8067-4e31-b041-bab1aec79660
- api: http://localhost:7640
- elapsed: 41s
- overall: **PASS** (8 passed, 0 failed, 0 skipped)

## Assertions

| # | feature/check | status | detail |
|---|---|---|---|
| 1 | demo login + target member | PASS | user_id=3a862501-eff3-4f9f-8f4f-036b8896d115 member_id=2f0698bd-8067-4e31-b041-bab1aec79660 |
| 2 | F1 tongue regional CV | PASS | HTTP 200 elapsed_ms=8960 regions=True tooth_marks=True cracks=True legacy=tongue_color/coating_color fields=tongue_color,tongue_shape,coating_color,coating_texture,analysis,syndrome_hints,suggestions,regions,tooth_marks,cracks |
| 3 | F2 diagnosis profile/persona | PASS | HTTP 200 elapsed_ms=5260 profile_in_steps=True loaded=True personal_evidence=True content_len=471 personalization={"loaded":true,"allergy_count":2,"medication_count":1,"past_history_count":1,"abnormal_checkup_count":7} |
| 4 | F3a tool call tcm_kg_query | PASS | HTTP 200 elapsed_ms=5356 tool_step=False content_evidence=True content_len=314; primary_question_routed_to_tcm_herb_no_tool_step; fallback_tool_query=tcm_kg_query called (general chat intent) |
| 5 | F3b tool call medical_calculator | PASS | HTTP 200 elapsed_ms=9768 tool_step=True content_evidence=True content_len=68 |
| 6 | F4 checkup trends (batch) | PASS | HTTP 200 array_fields=indicators/abnormal_summary/suggestions summary_fields=abnormal_count fields=member_id,generated_at,data_range,indicators,abnormal_summary,abnormal_count,suggestions,coverage, |
| 7 | F4b checkup trends (single indicator) | PASS | HTTP 200 indicator=总胆固醇 points=2 |
| 8 | all chat requests 2xx | PASS | 4/4 chat requests HTTP 200 (diag/kg/calc/kg-tool) |

## Feature 1 - tongue regional CV

- status: **PASS**
- http/evidence: HTTP 200 elapsed_ms=8960 regions=True tooth_marks=True cracks=True legacy=tongue_color/coating_color fields=tongue_color,tongue_shape,coating_color,coating_texture,analysis,syndrome_hints,suggestions,regions,tooth_marks,cracks
- steps:

```
```

- content excerpt:

```

```

- payload fields: tongue_color,tongue_shape,coating_color,coating_texture,analysis,syndrome_hints,suggestions,regions,tooth_marks,cracks

## Feature 2 - diagnosis reads profile/persona

- status: **PASS**
- http/evidence: HTTP 200 elapsed_ms=5260 profile_in_steps=True loaded=True personal_evidence=True content_len=471 personalization={"loaded":true,"allergy_count":2,"medication_count":1,"past_history_count":1,"abnormal_checkup_count":7}
- steps:

```
已加载个人健康档案：过敏2项/用药1项/既往史1项/体检异常7项；已加载人物画像（健康素养中等/风险标签 5）；当前健康目标 5 个/待办任务 5 个（逾期1）；已加载体检趋势（异常指标 3 项 / 指标 8 项）；已加载可穿戴设备数据（7 类指标）
[中间件] 开始执行前置检查
[中间件] 前置检查完成
路由分析完成: tcm-wellness
子图执行: 养生流 -> daily
养生流: 进入 [日常科普] 分支
日常养生逻辑执行完成
[中间件] 开始执行后置检查
[中间件] 后置检查完成
```

- content excerpt:

```
怕冷、乏力、失眠是几种常见表现，**不能单凭这几个症状就判断为“阳虚”或开补药**。中医辨证还要看怕冷的程度、手脚是否冰凉、食欲和大小便、舌象脉象，以及失眠是难入睡、易醒还是早醒等。

可以先做些温和的日常调整：

- **规律作息**：固定起床时间，白天适当晒太阳、散步；睡前少看屏幕，避免浓茶、咖啡、酒和熬夜。
- **注意保暖、适度活动**：避免受凉，运动以微微发热、不勉强为宜。若运动后更疲惫，就降低强度。
- **饮食均衡**：按时吃饭，保证蛋白质、蔬菜和主食，不要为了“温补”长期大量吃姜、桂圆、羊肉等，也不要自行服用补肾或助眠中药。
- **记录症状**：记下持续时间、睡眠情况、月经（如适用）、饮食和体重变化，方便就诊时判断。

如果症状持续两周以上、逐渐加重，或明显影响工作生活，建议看全科/内科医生做评估；贫血、甲状腺功能异常、睡眠问题、情绪压力等也可能造成类似表现。中医调理最好由中医师面诊辨证后进行，不建议仅凭“怕冷乏力”自行温补。

若出现胸闷气短、晕厥、心悸明显、体重快速下降，或连续多晚几乎无法入睡，应尽快就医。
```

- payload fields: 

## Feature 3a - tcm_kg_query tool calling

- status: **PASS**
- http/evidence: HTTP 200 elapsed_ms=5356 tool_step=False content_evidence=True content_len=314; primary_question_routed_to_tcm_herb_no_tool_step; fallback_tool_query=tcm_kg_query called (general chat intent)
- steps:

```
已加载个人健康档案：过敏2项/用药1项/既往史1项/体检异常7项；已加载人物画像（健康素养中等/风险标签 5）；当前健康目标 5 个/待办任务 5 个（逾期1）；已加载体检趋势（异常指标 3 项 / 指标 8 项）；已加载可穿戴设备数据（7 类指标）
[中间件] 开始执行前置检查
[中间件] 前置检查完成
路由分析完成: tcm-herb
药材知识检索: 命中 1 条（来源: PostgreSQL herbs 表）
命中药材: 甘草
古籍条文参考: 命中 5 条（来源: Qdrant 向量检索；重排: bge-reranker-v2-m3（命中 5）; 伤寒论、神农本草经、金匮要略）
Neo4j 知识图谱: 关联 14 条（方剂/禁忌/古籍提及）
LLM 基于药材知识库检索结果组织回答完成
[中间件] 开始执行后置检查
[中间件] 后置检查完成
安全校验: 检测到 1 组十八反/十九畏配伍禁忌
已加载个人健康档案：过敏2项/用药1项/既往史1项/体检异常7项；已加载人物画像（健康素养中等/风险标签 5）；当前健康目标 5 个/待办任务 5 个（逾期1）；已加载体检趋势（异常指标 3 项 / 指标 8 项）；已加载可穿戴设备数据（7 类指标）
[中间件] 开始执行前置检查
[中间件] 前置检查完成
路由分析完成: tcm-chat
工具调用: tcm_kg_query(王小明) -> 0 条
工具 Agent 回答完成
[中间件] 开始执行后置检查
[中间件] 后置检查完成
```

- content excerpt:

```
**不建议甘草和甘遂同用。**按传统中药“十八反”，**甘草反甘遂**，属于配伍禁忌；你提供的药材资料也明确注明不宜同用。

甘遂是有毒药材，古籍记载其“有毒”。不要因个别古籍方剂中出现两药同方，就自行照方服用；是否属于特定医师处方及其适用情况，应由执业中医师判断。

若已同时服用，尤其出现恶心、呕吐、腹痛或腹泻等不适，请尽快就医，并告知医生所服药物和剂量。

以上内容仅供中医药知识学习参考，不能替代面诊；具体用药请咨询执业中医师，切勿自行组方服用。

> ⚠️ 安全校验提示（十八反/十九畏）：以下药材组合存在配伍禁忌，请勿照方抓药，请咨询执业中医师调整处方。
> - 【甘草】与【甘遂】存在配伍禁忌（十八反：甘草反甘遂）
```

- payload fields: 

## Feature 3b - medical_calculator tool calling

- status: **PASS**
- http/evidence: HTTP 200 elapsed_ms=9768 tool_step=True content_evidence=True content_len=68
- steps:

```
已加载个人健康档案：过敏2项/用药1项/既往史1项/体检异常7项；已加载人物画像（健康素养中等/风险标签 5）；当前健康目标 5 个/待办任务 5 个（逾期1）；已加载体检趋势（异常指标 3 项 / 指标 8 项）；已加载可穿戴设备数据（7 类指标）
[中间件] 开始执行前置检查
[中间件] 前置检查完成
路由分析完成: tcm-chat
工具调用: medical_calculator(bmi) -> 22.86 kg/m²
工具 Agent 回答完成
[中间件] 开始执行后置检查
[中间件] 后置检查完成
```

- content excerpt:

```
你的 BMI = **22.86 kg/m²**，按中国成人标准属于**正常范围**（18.5–23.9）。计算方式是体重 ÷ 身高²。
```

- payload fields: 

## Feature 4 - checkup trends (batch)

- status: **PASS**
- http/evidence: HTTP 200 array_fields=indicators/abnormal_summary/suggestions summary_fields=abnormal_count fields=member_id,generated_at,data_range,indicators,abnormal_summary,abnormal_count,suggestions,coverage,
- steps:

```
```

- content excerpt:

```

```

- payload fields: member_id,generated_at,data_range,indicators,abnormal_summary,abnormal_count,suggestions,coverage,

> NOTE: consistency/linkage check only, not a clinical evaluation.

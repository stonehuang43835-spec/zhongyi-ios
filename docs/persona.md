# 人物画像（Persona）后端：构建 / 演化 / API / 对话注入

> 对应 task-27「目标人物深挖」。基于健康档案 + 近期体检异常 + 健康事件 + 近期对话，
> 用**规则**生成人物画像（沟通偏好/健康素养/风险标签/目标/关注点），并让问诊回答按画像调整语气与深度。
> 模型：`member_personas`（`records_models.MemberPersona`，字段勿改，启动自动建表）。
> 约束：不改 frontend/compose、不改既有 records 合并/权限语义（对 records 表只读）。

---

## 1. 画像字段

| 字段 | 说明 |
|---|---|
| `traits` JSON | 沟通偏好：`tone`（语气）、`length`（篇幅 简洁/适中/详细）、`explain_terms`（是否需解释术语）、`data_preference`（是否偏好指标数据）、`emotional_support`（是否需情绪支持） |
| `health_literacy` | 健康素养 `low/medium/high`（影响解释深度与术语使用） |
| `adherence` / `trust_level` | 依从性/信任度 0-1（规则估计，非临床评估） |
| `emotional_state` | 情绪状态（平稳/焦虑/压力大/睡眠困扰/情绪低落/易烦躁） |
| `goals` | 健康目标 `[{name, source, priority}]` |
| `concerns` | 近期关注/主诉 `[{topic, count, source}]` |
| `risk_tags` | 风险标签（高血压、糖尿病、血脂异常、过敏体质、久坐、失眠、超重…） |
| `lifestyle_tags` | 生活方式标签（久坐、熬夜、睡眠不足、缺乏运动、吸烟、饮酒、饮食偏咸、喜甜、咖啡因摄入） |
| `summary` | 150-300 字中文画像摘要 |
| `source` | `rule`（自动）/`manual`（用户手工修改） |
| `version` | 版本号（构建/演化/手工修改时按需 +1） |

---

## 2. 规则构建（`build_persona`）

只读汇总：成员基本信息（姓名/性别/年龄/关系）+ `member_profiles`（过敏/用药/既往史/家族史/体质/生活方式/basic_info）
+ 近一年 `health_checkup_items(abnormal=true)`（最多 20）+ 近 40 条 `health_events` + 关联对话最近 50 条用户消息。

| 规则 | 逻辑 |
|---|---|
| 健康素养 | 医学术语密度（辨证/证型/气血/血压/血糖/方剂/剂量…）≥2.5 → high；职业为医生/护士/教师/工程师等且密度≥1 → high；≥70 岁且密度<1 → low；<35 岁且密度≥1 → high；其余 medium |
| 风险标签 | 既往史映射（高血压/糖尿病/冠心病/血脂异常…）；过敏→「过敏体质」；家族史→「家族病史」；体检异常项映射（血压→高血压风险、血糖→血糖偏高、血脂→血脂异常、尿酸→高尿酸、肝功/肾功/血常规/贫血）；BMI≥24→超重、≥28→肥胖；对话/生活方式中的久坐、失眠、熬夜 |
| 生活方式标签 | `profile.lifestyle` 字段 + 对话关键词（久坐/熬夜/失眠/运动少/吸烟/饮酒/咖啡/口重/喜甜） |
| 关注点 `concerns` | 近期对话与健康事件中的症状词频，取 Top5（`{topic,count}`） |
| 目标 `goals` | 对话关键词（减重/助眠/降压/调理/备孕/养生…）+ 风险标签映射（高血压→控制血压、失眠→改善睡眠、超重→体重管理…） |
| 情绪状态 | 近 10 条消息情绪词（焦虑/担心/压力/失眠/低落/烦躁…） |
| 依从/信任 | 消息数、风险标签数启发式（0.5-0.9） |
| summary | 汇总上述字段生成 150-300 字中文摘要 |

**幂等**：对画像字段做 SHA1 指纹，同样输入重复 build 不升版本（返回 `changed=false`）。

---

## 3. 对话演化（`evolve_persona`）

`records_auto_update.after_chat` 在对话收尾后台调用（异常吞掉）：

- 症状/关注点：从用户消息抽取症状，更新 `concerns` 计数（Top8）；反复失眠（≥2 次）→ `traits.emotional_support=true`；
- 情绪：命中情绪词 → 更新 `emotional_state`；
- 沟通偏好：有实质内容且消息很短 → `length=简洁`；长消息（≥80 字）→ `详细`；出现具体数值 → `data_preference=true`；
- 风险标签：对话/辨证结论中出现慢病词 → 追加 `risk_tags`；
- 目标：对话提到减重/助眠等 → 追加 `goals`；
- **有变化才升版本**：`changes` 为空则不写库、不升版本；
- **同一对话只演化一次**：按 `health_events(event_type=persona_update, source_id=conversation_id)` 去重
  （interrupt 补记 + 收尾任务可能各调用一次，避免重复累加）；
- 有变化时写 `health_events(event_type=persona_update, title=人物画像更新, details={version,changes,conversation_id,source})`。

---

## 4. API（前缀 `/api/v1/records`，用户 Bearer token，统一信封）

| 方法 | 路径 | 说明 |
|---|---|---|
| GET | `/members/{id}/persona` | 获取画像；不存在时**自动规则构建**；返回画像字段 + `context`（chat 用中文段） |
| POST | `/members/{id}/persona/rebuild` | 重新规则构建；同输入返回 `changed=false`（版本不变） |
| PATCH | `/members/{id}/persona` | 手工修改 `health_literacy/adherence/trust_level/emotional_state/goals/concerns/risk_tags/lifestyle_tags/traits/summary`；`source=manual`、version+1（数组整体替换、traits 浅合并） |

权限复用档案成员级校验：owner 全权、绑定成员仅自己、其他账号 403、未登录 401。

示例：

```bash
curl -s http://localhost:7640/api/v1/records/members/<member_id>/persona -H "Authorization: Bearer $TOKEN"
curl -s -X POST http://localhost:7640/api/v1/records/members/<member_id>/persona/rebuild -H "Authorization: Bearer $TOKEN"
curl -s -X PATCH http://localhost:7640/api/v1/records/members/<member_id>/persona \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d '{"risk_tags":["高血压","过敏体质"],"health_literacy":"high","summary":"手工画像摘要"}'
```

---

## 5. 对话注入（chat）

`tcm_service` 在生成前（非流式/流式/resume 三处）执行 `_enrich_persona`：

1. 成员来源：`user_profile.member_id` → 成员 id → 当前账号默认成员；
2. 调用 `persona_service.persona_context(member_id)`（不存在时按需构建）；
3. 把画像中文段拼入 `user_profile.persona_context`，与档案段合并为 `profile_context`；
4. 作为 `SystemMessage` 注入消息历史最前 + 供辨证节点 prompt 使用；
5. `steps` 增加：`已加载人物画像（健康素养中等/风险标签 3）`（与档案 steps 合并为一条）。

`persona_context` 渲染内容示例：

```
【人物画像（沟通与个性化参考，非临床诊断）】
- 健康素养：偏低
- 沟通偏好：语气温和耐心；回答篇幅简洁；需要解释术语；
- 情绪状态：焦虑（先安抚情绪，再给建议）
- 主要风险/关注：高血压、过敏体质
- 健康目标：控制血压、改善睡眠
- 沟通要求：避免专业术语与长句，用生活化语言解释；先说结论再解释原因。
- 画像摘要：…
```

---

## 6. 测试

```bash
docker cp tests/test_persona.py zhongyi-backend:/app/tests/test_persona.py
docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_persona -v
```

覆盖（26 项）：

- 规则纯函数：健康素养 4 种判定、风险/生活方式标签、情绪/关注点/目标/沟通偏好、依从信任边界、
  完整画像字段与摘要 150-300 字、指纹稳定性、上下文内容（低/高素养语气）；
- 演化：空/中性对话无变化、症状+情绪变化、反复失眠→情绪支持、目标与风险标签变化；
- API：OpenAPI 路由、GET 自动构建、rebuild + PATCH（source=manual/version+1）、越权 403/未登录 401；
- DB 服务流程：build 幂等（同输入不升版本）、evolve 有变化才升版本、同一对话只演化一次、persona_update 事件写入。

---

## 7. 实测（records_demo，2026-11-20）

演示账号 `records_demo@example.com / Demo123456`，默认成员王小明（本人，37岁；过敏史青霉素/花粉、高血压、痰湿质、体检异常 7 项）：

1. `GET /members/{王小明id}/persona` → 自动构建 version=1、source=rule：
   - `health_literacy=medium`；`risk_tags=高血压,过敏体质,高血压风险,高尿酸,血脂异常`；
   - `lifestyle_tags=饮食偏咸`；`goals=控制血压,避免过敏原,控制尿酸,改善血脂`；
   - `concerns=多梦x2,失眠x2,心慌x2,怕冷x2`；`emotional_state=平稳`；summary 约 230 字；
   - `context` 含健康素养/沟通偏好/风险/目标/沟通要求（"适度使用中医术语…避免术语轰炸"）。
2. 对话「最近总是失眠，很焦虑，吃什么调理比较好？」→ steps 首行：
   `已加载个人健康档案：过敏2项/用药1项/既往史1项/体检异常7项；已加载人物画像（健康素养中等/风险标签 5）`
3. 对话后画像演化（after_chat 后台）：version **1 → 2**，`emotional_state=焦虑`，
   `concerns` 失眠计数 2→3，`goals` 追加「改善睡眠、体质调理」，`traits.emotional_support=true`；
4. 时间线新增 `event_type=persona_update`「人物画像更新」，details 含
   `{version:2, changes:{emotional_state:{before:"平稳",after:"焦虑"}, traits.emotional_support:true, goals:[...], concerns:{...}}, conversation_id, source:"rule"}`；
5. 同一对话重复收尾不会再次升版本（按 conversation_id 去重，单测覆盖）。

---

## 8. 已知限制

- 规则画像**不是临床评估**，仅用于沟通风格/健康管理参考；情绪、依从性为启发式估计；
- 数据稀疏（新用户无对话/无体检）时画像较粗；`summary` 可能被裁到 300 字；
- 画像构建按需触发（GET/chat/rebuild）；后台对话演化仅在 `after_chat` 有事实/情绪信号时产生变化；
- 手工 PATCH 的数组字段整体替换（不 append），traits 浅合并；
- 未使用 LLM 生成画像（`source` 预留 `llm`），后续可增加 LLM 版本。

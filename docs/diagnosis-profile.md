# 辨证子代理结构化读取档案/画像（Diagnosis Profile Injection）

> 对应 task-34「深挖 ②」：让辨证子图与 complex 子代理**直接从 state 读取结构化 user_profile**，
> 把过敏/用药/既往史/体检异常/画像/目标拼入各自 prompt，而不是只依赖父图 SystemMessage；
> 处方子代理复用 SafetyEngine 复检过敏与十八反十九畏；steps/结论给出个性化依据。
> 约束：不改 frontend/compose/records 服务语义；空档案时行为与改造前一致。

---

## 1. 传递链

```
chat_servcie（档案+persona+goals）
  └─ tcm_service: user_profile（含 profile_context/persona_context/goals_context/goals_meta）
       ├─ SystemMessage 注入（父图，原有能力）
       └─ TCMAgentState.user_profile
            └─ diagnose handler → 诊断子图 input（user_profile 透传）
                 ├─ collect_info：追问 prompt 拼入结构化档案段（帮助有针对性追问）
                 ├─ assess_complexity → route_by_complexity
                 ├─ simple_diagnosis：_format_user_profile 优先 profile_context，
                 │    否则 build_profile_section 结构化段；steps 标注"已读取个人档案/画像"
                 ├─ moderate_diagnosis：Map-Reduce 子图 input 带 user_profile；
                 │    答案附个性化依据、steps 标注；降级串行路径同样处理
                 └─ complex_diagnosis（DeepSearch）：
                       _build_diagnosis_prompt(collected_info, user_profile) 显式拼入档案段，
                       5 位专家（differential/treatment/prescription/prognosis/verification）
                       SystemPrompt 由 compose_expert_prompt 注入档案段与个性化要求，
                       最终答案附【个性化依据】+ 处方安全复检结果
```

> 注：`route_by_complexity` 目前把 COMPLEX 降级到 moderate（既有 TODO 行为），
> complex 链路代码与测试已就绪，路由放开后即可生效。

---

## 2. 核心模块 `components/diagnose/utils/profile_context.py`

| 函数 | 作用 |
|---|---|
| `has_profile_data(profile)` | 是否有可注入数据（过敏/用药/既往史/家族史/体质/体检异常/persona/goals） |
| `build_profile_section(profile)` | 渲染结构化中文段：用户（关系/性别/年龄）、过敏史、正在用药、既往史、家族史、体质、近期体检异常、人物画像（健康素养/风险标签/偏好）、健康目标；附"辨证时直接使用 + 避免冲突 + 说明个性化依据"要求 |
| `build_profile_steps(profile, prefix)` | steps 文案：`复杂诊断: 已读取个人档案/画像（过敏2项/用药1项/既往史1项/体检异常1项；含人物画像）` |
| `build_personalized_evidence(profile)` | 个性化依据列表（过敏/既往史/体检异常/画像风险标签/当前目标），供结论追加 |
| `check_prescription_allergies(herbs_or_text, profile)` | 处方复检：中药过敏（SafetyEngine `validate_allergies`，含同类同源如海鲜→牡蛎）、西药过敏映射（青霉素→阿莫西林等）、十八反十九畏（`validate_herb_combination`）；文本输入时补扫过敏原规则 targets 防漏检 |
| `format_prescription_warnings(result)` | 生成"⚠️ 处方安全复检"提示块 |
| `compose_expert_prompt(base, label, profile, extra)` | 专家 SystemPrompt = 原 prompt + 结构化档案段 + 【专家·个性化要求】（直接使用档案/避免过敏与配伍禁忌/说明依据） |

**隐私**：只输出辨证必要字段（过敏/用药/既往史/体检异常/画像摘要/目标），不输出手机号、证件号等。

---

## 3. 各子代理使用方式

| 子代理 | 工厂签名 | prompt 注入 | 额外要求 |
|---|---|---|---|
| 鉴别诊断 `create_differential_expert` | `(llm, user_profile=None)` | `compose_expert_prompt` | 结合既往史/体检异常鉴别 |
| 治则治法 `create_treatment_expert` | `(llm, user_profile=None)` | 同上 | 治法兼顾慢病与体质 |
| 方药推荐 `create_prescription_expert` | `(llm, user_profile=None)` | 同上 | **逐味核对过敏史 + 十八反/十九畏，冲突必须替代并提示** |
| 预后评估 `create_prognosis_expert` | `(llm, user_profile=None)` | 同上 | 结合慢病/年龄评估 |
| 质疑验证 `create_verification_expert` | `(llm, user_profile=None)` | 同上 | 验证是否遗漏过敏/配伍风险 |

复杂诊断节点（`complex_diagnosis`）：
- `state.get("user_profile")` 构建 prompt 与 `create_deep_search_agent(..., user_profile=...)`；
- 答案追加【个性化依据】（如"结合用户对青霉素、花粉的过敏史，已避开相关用药/药材"）；
- `check_prescription_allergies(answer, user_profile)` 命中时追加安全提示与 step；
- `diagnosis_result["personalization"] = {profile_used, evidence, safety_warnings}`。

简单/中等/降级链路：优先使用后端已渲染的 `profile_context`；没有时用 `build_profile_section`
生成结构化段（过敏/用药/体检异常/画像/目标），答案追加个性化依据，steps 标注"已读取个人档案/画像"。

---

## 4. 测试（`backend/tests/test_diagnosis_profile.py`，23 项）

| 分组 | 覆盖 |
|---|---|
| 结构化段 | 字段齐全（过敏/用药/既往史/家族史/体质/体检异常/画像/目标）、空档案返回空、**不泄露手机号/证件号** |
| steps/依据 | 计数与 prefix、个性化依据含过敏/高血压/体检异常 |
| 处方复检 | 海鲜→牡蛎、青霉素→阿莫西林、甘草+甘遂十八反、无冲突放行 |
| 5 个专家 | 每个工厂 SystemPrompt 含过敏史/正在用药/【专家·个性化要求】；处方含十八反要求；无档案不追加 |
| 三条链路 | **complex**（mock DeepSearch agent：prompt 含档案、steps 标注、答案含个性化依据、personalization 字段；无档案不报错）、**moderate**（mock Map-Reduce 图：input 透传 user_profile、steps/结论）、**simple**（mock LLM：prompt 含档案、steps；无档案不报错） |
| 降级 | handlers `_fallback_diagnose` 注入档案段/个性化依据/steps；空档案不报错 |

运行：

```bash
docker cp tests/test_diagnosis_profile.py zhongyi-backend:/app/tests/test_diagnosis_profile.py
docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_diagnosis_profile -v
```

---

## 5. 实测（records_demo，2026-11-20）

演示账号 `records_demo@example.com / Demo123456`，默认成员王小明（过敏 2 项/用药 1 项/既往史 1 项/体检异常 7 项），
两轮问诊：①「我最近怕冷、乏力、失眠、头重，血压偏高，请帮我做中医辨证分型诊断」→ 追问；
② 回答「平时稍动容易出汗…大便偏稀…舌淡胖有齿痕，苔白腻」后进入中等辨证（Map-Reduce）。

**steps（done 事件）**：

```
已加载个人健康档案：过敏2项/用药1项/既往史1项/体检异常7项；已加载人物画像（健康素养中等/风险标签 5）；
当前健康目标 5 个/待办任务 5 个（逾期1）；已加载体检趋势（异常指标 3 项 / 指标 8 项）
辨证推理
辨证子代理: 已读取个人档案/画像（过敏2项/用药1项/既往史1项/体检异常7项；含人物画像）
信息收集 / 追问分析 / 复杂度评估 / 深度辨证 / 查询规划 / 知识检索 / 诊断综合 / 完成处理
```

**回答末尾个性化依据（节选）**：

```
【个性化依据】
- 结合用户对「青霉素、花粉」的过敏史，已避开相关用药/药材
- 结合用户「高血压」既往史调整辨证与用药建议
- 参考近期体检异常（血压 142/92（偏高）、尿酸 486umol/L（偏高）、总胆固醇 6.5mmol/L（偏高）、收缩压 138mmHg（偏高）…）
- 结合人物画像风险标签（高血压、过敏体质、高血压风险）
- 结合当前健康目标（5 个）给出可执行建议
```

同时父图安全复检追加「⚠️ 过敏安全提示（来自个人健康档案）」（回答提及青霉素过敏时触发）。

---

## 6. 限制

- 复杂链路当前被 `route_by_complexity` 降级到 moderate（既有 TODO），complex 代码与测试已就绪；
- 档案抽取本身的准确性依赖 records；画像为规则生成（非临床评估）；
- 处方复检基于规则（SafetyEngine + 常见西药过敏映射），不能替代药师/医师审核；
- `create_agent`/`create_deep_agent` 依赖 langchain/deepagents 环境；生产镜像未安装 deepagents 时导入已做可选兼容；
- 个性化依据仅用于展示与可解释性，不改变诊断结论的医学责任边界。

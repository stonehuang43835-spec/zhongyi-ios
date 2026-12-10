# LangGraph 自主工具（tool-calling）—— 知识图谱 / 计算器 / FHIR / 目标任务

> 目标：让「灵动康养云」的通用对话节点（`tcm-chat`）不再只会"凭记忆回答"，而是可以
> **自主选择调用只读医疗工具**：中医知识图谱、临床计算器、FHIR R4 导出、健康目标与任务。
> 每一步工具调用都会写入 `steps` 供前端/验收审计，且所有工具**只读、成员隔离、异常不抛**。
>
> 本次改动只新增 `agent/tools/` 并接入 `respond_to_general_query`，不改 frontend /
> docker-compose / records 语义、不重建镜像。

---

## 1. 一句话结论

| 问题 | 结论 |
|---|---|
| 工具在哪 | `backend/app/src/agent/tools/medical_tools.py`（4 个 LangChain `@tool`，全部只读） |
| 谁在编排 | `backend/app/src/agent/tools/agent_loop.py` 的 `run_tool_agent()`：`bind_tools` + 最多 3 轮 tool_calls |
| 谁触发 | `components/general/handlers.py`：命中工具意图词且 `RAG_TOOL_AGENT=1`（默认）时进入工具 Agent |
| 步骤长什么样 | `工具调用: tcm_kg_query(甘草) -> 24 条`、`工具调用: medical_calculator(bmi) -> 22.49 kg/m²` |
| 成员安全 | 工具上下文 `contextvars` 由 handler 从 `state.user_profile` 注入；工具不接受 LLM 传的任意 `member_id`，`fhir_export(patient_id)` 仅用于校验 |
| 失败了会怎样 | 工具异常 → 结构化错误字符串；Agent 异常/超时/无产出 → 保留审计 steps 并回退普通回答，对话不报错 |
| 开关 | `RAG_TOOL_AGENT=0` 关闭工具 Agent；`RAG_TOOL_AGENT_TIMEOUT`（默认 30s）控制总预算 |

---

## 2. 架构与执行链路

```
用户问题（tcm-chat 路由）
  └─ respond_to_general_query
       ├─ ① 古籍 RAG（既有）：向量+关键词混合检索 → system prompt
       ├─ ② 工具意图门控（_TOOL_INTENT_HINTS）+ RAG_TOOL_AGENT
       │     └─ _run_tool_agent
       │          ├─ set_tool_context(account_id=state.user_id,
       │          │                   member_id=user_profile.member_id)
       │          └─ run_tool_agent(llm, [SystemMessage, *messages], MEDICAL_TOOLS, 3)
       │               ├─ llm.bind_tools(tools) → 第 1 轮 ainvoke
       │               ├─ 无 tool_calls → 直接作为最终回答
       │               └─ 有 tool_calls → 逐个 await tool.ainvoke(args)
       │                    ├─ 成功/失败都转成文本 ToolMessage 追加进对话
       │                    ├─ 记录 steps + tool_calls（name/args/result_summary/ok）
       │                    └─ 下一轮（最多 3 轮）
       ├─ ③ 工具 Agent 产出回答 → 返回 {answer, steps}
       └─ ④ 工具 Agent 无产出/不可用 → 回退普通流式回答（保留已执行工具步骤）
```

- steps 顺序：`古籍向量检索...`（若有）→ `工具调用: ...` → `工具 Agent 回答完成`；
  回退时最后一条是 `一般性回答生成完成`。
- 工具 Agent 关闭/不命中意图时行为与旧版完全一致（普通 RAG + LLM 回答）。

---

## 3. 工具清单

所有工具定义在 `agent/tools/medical_tools.py`，通过 `MEDICAL_TOOLS` 统一导出并绑定。

| 工具 | 输入（pydantic schema） | 数据源 | 返回摘要 |
|---|---|---|---|
| `tcm_kg_query` | `entity: str`、`kind: herb/prescription/incompatible` | Neo4j 知识图谱（`agent/kg_query.py`，只 MATCH） | `available/count/counts` + herb/prescriptions/incompatible/classics 采样 |
| `medical_calculator` | `name: str`、`params: dict` | `clinical/calculators.py`（纯函数） | `calculator/value/score/display/interpretation/warnings/disclaimer` |
| `fhir_export` | `resource: metadata/Patient/Bundle`、`patient_id: str = ""` | `clinical/fhir.py` + PostgreSQL（SELECT） | CapabilityStatement 摘要 / Patient 摘要 / Bundle 资源类型统计 |
| `health_goals_tasks` | `view: goals/tasks/both`、`status: str = ""` | `service/goal_service.py`（SELECT） | `member/goals{total,items}/tasks{total,items}/count` |

### 3.1 `tcm_kg_query`

```json
// 请求
{"entity": "甘草", "kind": "herb"}
// 返回（节选）
{
  "ok": true, "tool": "tcm_kg_query", "kind": "herb", "entity": "甘草",
  "available": true,
  "counts": {"prescriptions": 10, "incompatible": 4, "classics": 10, "total": 24},
  "herb": {"name": "甘草", "nature": "平", "flavor": "甘", "meridian": "心、肺、脾、胃"},
  "incompatible": [{"name": "甘遂", "rule": "十八反"}]
}
```

- `kind=herb`：药材 → 关联方剂 / 配伍禁忌 / 古籍提及（各采样 ≤5/5/3 条）；
- `kind=prescription`：方剂 → 组成药材 / 出处古籍 / 组成内禁忌；
- `kind=incompatible`：药材 → 十八反 / 十九畏（双向）；
- Neo4j 不可用：`available=false`、`error` 字段说明，`ok` 仍为 `true`（不是调用失败）。

### 3.2 `medical_calculator`

支持 8 个确定性计算器：`bmi`、`bsa`、`egfr_ckd_epi_2021`、`cha2ds2_vasc`、`has_bled`、
`curb_65`、`qsofa`、`child_pugh`（含中文别名，如 `体质指数`、`卒中风险`）。

```json
{"name": "bmi", "params": {"weight_kg": 65, "height_cm": 170}}
→ {"ok": true, "calculator": "bmi", "value": 22.49, "unit": "kg/m²",
   "display": "22.49 kg/m²", "interpretation": {...}, "disclaimer": "..."}
```

参数非法/计算器不存在 → `{"ok": false, "error": "计算失败: ..."}`，不抛异常。

### 3.3 `fhir_export`

| resource | 行为 | 权限 |
|---|---|---|
| `metadata` | 返回 FHIR R4 `CapabilityStatement` 摘要（资源类型/格式） | 无需成员档案 |
| `Patient` | 当前成员关联的 `patients` → Patient 资源摘要 | 需成员上下文 + patient 关联 |
| `Bundle` | 当前成员 Patient + Observation（舌象）+ Condition 汇成 Bundle | 同上 |

- 当前成员解析顺序：`FamilyMember.patient_id` → **本人成员**回退到同账号 `patients`；
- 家庭 owner / 本人账号校验失败直接拒绝；
- `patient_id` 入参只用于**校验**：与当前成员关联 patient 不一致 → 拒绝导出他人数据；
- 无关联用户 → `{"ok": false, "error": "当前成员尚未关联用户档案..."}`。

### 3.4 `health_goals_tasks`

```json
// 请求
{"view": "both", "status": ""}
// 返回（节选）
{
  "ok": true, "tool": "health_goals_tasks", "member": "ragpatient2026",
  "goals": {"total": 1, "items": [{"title": "控制血压到 130/80", "category": "bp", ...}]},
  "tasks": {"total": 1, "items": [{"title": "每天早晚测量血压", "status": "pending", ...}]},
  "count": 2
}
```

- `member_id` 只来自工具上下文（`state.user_profile.member_id`），工具签名里**没有** member 参数；
- 越权/未关联成员 → `{"ok": false, "error": "当前会话未关联健康档案成员..."}`；
- 只读：`goal_service.list_goals / list_tasks`（内部 SELECT + 访问校验）。

---

## 4. tool-calling 循环（`agent_loop.py`）

### 4.1 语义

```python
result = await run_tool_agent(llm, messages, tools, max_rounds=3)
# result = {
#   "answer": "最终文本（可能为空 = 需要调用方回退）",
#   "steps": ["工具调用: tcm_kg_query(甘草) -> 24 条", ...],
#   "tool_calls": [{"name": "tcm_kg_query", "args": {...},
#                   "result_summary": "24 条", "ok": True}],
# }
```

- **无 tool_calls**：LLM 的 content 直接作为 answer；
- **有 tool_calls**：逐个执行，结果（JSON 字符串）作为 `ToolMessage` 追加，进入下一轮；
- **工具异常/未知工具**：`_execute_tool` 捕获并生成结构化错误 ToolMessage，循环继续；
- **达到 max_rounds**：不再请求 LLM，返回最后一次响应文本（通常为空）并追加
  `工具调用达到最大轮数（3），已停止继续调用`；
- **bind_tools 不可用 / LLM 调用异常**：返回空 answer + 降级 step，由 handler 回退普通回答。

### 4.2 Prompt 策略

工具 Agent 的 SystemMessage = 普通对话 system prompt + 古籍上下文（如有）+ 工具说明：

```
【工具使用说明】你可以调用只读工具获取权威数据：知识图谱（药材/方剂/配伍禁忌）、
临床计算器（BMI 等）、FHIR 导出、健康目标与任务。需要数据时先调用工具，再基于工具结果回答；
不得编造工具未返回的数据；工具返回错误时如实说明限制并给出通用建议。
```

工具描述本身（docstring）即 LLM 可见的 schema 说明；参数由 pydantic 模型自动生成。

### 4.3 预算

| 项 | 默认 | 说明 |
|---|---|---|
| `max_rounds` | 3 | 最多 3 轮 LLM↔工具往返 |
| `RAG_TOOL_AGENT_TIMEOUT` | 30s | handler 外层 `asyncio.wait_for` 总预算，超时回退普通回答 |
| 单工具结果进对话长度 | 4000 chars | `MAX_TOOL_MESSAGE_CHARS` 截断，防撑爆上下文 |
| 工具返回 JSON | 4000 chars | `MAX_TOOL_OUTPUT_CHARS` 截断 |

---

## 5. 接入通用对话节点

`backend/app/src/agent/components/general/handlers.py`：

```python
if _tool_agent_enabled() and _match_tool_intent(query):
    tool_result = await _run_tool_agent(state, system_prompt, messages)
    tool_steps = list(tool_result.get("steps") or [])
    if str(tool_result.get("answer") or "").strip():
        return {"answer": answer, "steps": ([rag_step] if rag_step else []) + tool_steps + ["工具 Agent 回答完成"]}
    # 否则回退普通回答，tool_steps 仍保留用于审计
```

### 5.1 意图词（`_TOOL_INTENT_HINTS`）

只有命中以下类型的词才进入工具 Agent（避免闲聊触发）：

- 图谱类：`图谱`、`知识图谱`、`关系`、`配伍`、`相恶`、`相反`、`十八反`、`十九畏`、`禁忌`；
- 计算类：`计算`、`算一下`、`BMI`、`体表面积`、`eGFR`、`评分`、`CHA2DS2`、`HAS-BLED`、`CURB`、`qSOFA`、`Child-Pugh`；
- FHIR 类：`FHIR`、`HL7`、`互操作`、`导出`、`CapabilityStatement`；
- 目标/任务类：`我的目标`、`健康目标`、`目标`、`任务`、`待办`、`打卡`、`计划`；
- 显式工具元问题：`工具`、`tcm_kg_query`、`medical_calculator`、`fhir_export`、`health_goals_tasks`。

### 5.2 开关

| 环境变量 | 默认 | 说明 |
|---|---|---|
| `RAG_TOOL_AGENT` | `1` | 0/false/off 关闭工具 Agent（回退普通回答） |
| `RAG_TOOL_AGENT_TIMEOUT` | `30`（秒） | 工具 Agent 总预算 |

---

## 6. 安全限制

1. **只读**：4 个工具全部只读——Neo4j 只 MATCH；FHIR/目标/任务只 SELECT；计算器是纯函数。
   任何工具都没有写库路径，DB session 不 commit。
2. **成员隔离**：工具上下文只能由 handler 写入（`contextvars`），来源是 `state.user_profile`
   （由 chat 层解析并做过账号权限校验）。`health_goals_tasks` 不接受 member 参数；
   `fhir_export` 的 `patient_id` 仅用于比对当前成员关联用户，不一致直接拒绝。
3. **异常不抛**：工具内部所有异常转 `{"ok": false, "error": ...}`；Agent 循环捕获工具异常，
   单个工具失败不会中断回答。
4. **轮数/长度/超时上限**：最多 3 轮、单结果 4000 字符、总预算 30s；超限降级。
5. **审计**：`steps` 记录每次工具调用（名称/首个参数/摘要），`tool_calls` 记录完整
   `name/args/result_summary/ok`，日志 `[tool]` / `[tool_agent]` 可追踪。
6. **隐私**：`fhir_export` 只返回资源摘要（id/类型/计数/基本字段），不返回完整 Bundle 明细；
   目标/任务最多返回 10 条。

---

## 7. 如何新增一个工具

1. 在 `medical_tools.py` 定义 `class XxxInput(BaseModel)`（字段 + `Field(description=...)`）；
2. 用 `@tool("工具名", args_schema=XxxInput)` 装饰 `async def` 或普通 `def`：
   - docstring 写清楚用途/参数/返回（LLM 会看到）；
   - 所有异常 `try/except` → `_error("工具名", ...)`，成功 → `_dump(payload)`（含 `ok: true`）；
   - 只读，且不要接受任意 `member_id`/`patient_id`（需要成员就复用 `_resolve_current_member()`）；
3. 加入 `MEDICAL_TOOLS` 列表（顺序即 prompt 展示顺序）；
4. 若是新的意图类别，在 general handler 的 `_TOOL_INTENT_HINTS` 补关键词；
5. 在 `tests/test_medical_tools.py` 增加成功/异常/参数校验用例，`tests/test_tool_agent.py`
   无需改动（循环逻辑与工具解耦）；
6. 更新本文档与 `docs/vector-rag.md`（如与 RAG 链路有关）。

---

## 8. 测试

### 8.1 单元测试

```bash
docker cp zhongyi-agentic/backend/tests/test_medical_tools.py zhongyi-backend:/app/tests/
docker cp zhongyi-agentic/backend/tests/test_tool_agent.py zhongyi-backend:/app/tests/
docker exec zhongyi-backend sh -c \
  'cd /app && /app/.venv/bin/python -m unittest tests.test_medical_tools tests.test_tool_agent -v'
```

- `test_medical_tools.py`（29 条）：工具注册信息/args schema、KG 三种 kind 成功与异常、
  计算器真实 BMI/CHA2DS2 与非法参数、FHIR metadata/Patient/Bundle/越权 patient_id/未关联用户、
  目标与任务成功/异常、上下文 set/get/reset；
- `test_tool_agent.py`（11 条）：无工具调用、单工具、多轮、工具异常、未知工具、
  最大轮数、bind_tools 不支持、LLM 异常；handler 接入（命中工具 → 真实计算器执行并标 steps、
  成员上下文注入与清理、RAG_TOOL_AGENT=0 回退、非工具意图跳过、工具无产出回退、工具异常回退）。

实测：`Ran 40 tests ... OK`。

### 8.2 端到端（用户账号，`POST /api/v1/chat/generate` stream=false）

| 类别 | 问句 | steps 中的工具调用 |
|---|---|---|
| 知识图谱 / 药材 | `请调用 tcm_kg_query 工具（kind=herb），实体你自己选一个最熟悉的...` | `工具调用: tcm_kg_query(甘草) -> 24 条` |
| 计算器 | `帮我计算一下 BMI，身高170cm，体重65kg` | `工具调用: medical_calculator(bmi) -> 22.49 kg/m²` |
| FHIR | `用 FHIR 导出我的用户档案 Bundle` | `工具调用: fhir_export() -> 1 条` |
| 目标 / 任务 | `我的健康目标和待办任务有哪些` | `工具调用: health_goals_tasks() -> 2 条` |

回答分别引用了真实图谱 JSON 摘要、BMI 分级、FHIR Bundle 资源统计、目标与任务条目
（`控制血压到 130/80`、`每天早晚测量血压`），并由 `工具 Agent 回答完成` 结束。

---

## 9. 局限与后续扩展

1. **意图路由是前置条件**：工具 Agent 只接在 `tcm-chat` 节点；自然语言「甘草有什么配伍禁忌」
   会被 router 分类为 `tcm-herb`，走药材 handler（该 handler 自己已有 Neo4j 图谱步骤
   `Neo4j 知识图谱: 关联 14 条`），**不会**经过工具 Agent。本次未改 router/herb handler
   （按任务约束）。后续可选：在 herb/prescription handler 也接入 `run_tool_agent`，
   或让 router 对「工具/图谱」类元问题优先 `tcm-chat`。
2. **非流式工具阶段**：tool-calling 循环使用 `ainvoke`（非流式），工具阶段前端看不到逐字输出；
   最终回答仍走 graph 的 steps 返回。后续可改为 `astream_events` 展示工具进度。
3. **工具返回是 JSON 字符串**：LLM 需要自行解读；可进一步压缩字段或对每个工具提供
   `summary` + `data` 两段式结构。
4. **只读定位**：工具不写库；若后续需要"创建目标/完成任务"等写操作，应单独设计确认流程
   （人工确认 + 审计），不要直接暴露为 LLM 工具。
5. **测试覆盖**：工具的真实数据库/Neo4j/FHIR 路径以 e2e 验证为主，单测通过 mock 隔离；
   CI 中若无外部服务会自动走 mock 路径。

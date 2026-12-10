# 工具调用流式进度（tool-calling steps → 实时 SSE）

> 目标：通用对话进入 tool-calling 循环时，用户能**实时看到**「正在调用什么工具、返回了什么」，
> 而不是等整个工具 Agent 跑完才在 `done.steps` 里看到历史。前端无需改动——它已经把
> `data.type` 非 `content` / `error` 的任意事件作为 `agentSteps` 追加显示。

---

## 1. 一句话结论

| 问题 | 结论 |
|---|---|
| 事件从哪来 | `run_tool_agent(on_step=...)`：每次工具调用前/后回调步骤文本 |
| 怎么发射 | `general handlers._emit_tool_step()` 双通道：LangGraph `StreamWriter` + `adispatch_custom_event(TOOL_STEP_EVENT_NAME)` |
| 怎么到前端 | `tcm_service.chat_stream_with_tcm_agent` 在 `astream_events` 里消费 `on_custom_event` → `yield {"type": "<步骤文本>"}` → `chat_servcie` 透传为 `data: {...}` SSE |
| 前端兼容 | 事件形如 `{"type": "工具调用: medical_calculator(bmi)…"}`；前端把任意非 `content`/`error` 的 `type` 追加到 `agentSteps`，**零前端改动** |
| 去重 | `tcm_service` 按步骤文本去重（同一文本只发一次） |
| 审计 | `done.steps` = 已实时发送的步骤 + 图上最终 `steps`，去重保序，完整可追溯 |
| 降级 | writer/回调/图上下文任一不可用 → 事件不发送，但步骤仍进 `steps`，最终在 done 中返回 |

---

## 2. 事件流

```
run_tool_agent
  ├─ 工具执行前: on_step("工具调用: tcm_kg_query(甘草)…")
  ├─ 工具执行后: on_step("工具结果: 24 条")
  └─ 每次 tool_call 都回调；最多 3 轮
        │
        ▼
general handlers._emit_tool_step(text)
  ├─ ① langgraph.config.get_stream_writer()(payload)          # stream_mode="custom" 时生效
  └─ ② adispatch_custom_event("tool_step", payload, config=…)  # astream_events 链路生效
        │  payload = {"type": "<步骤文本>"}
        ▼
tcm_service.chat_stream_with_tcm_agent 的 astream_events 循环
  └─ event == "on_custom_event" && name == "tool_step"
       └─ 去重后 yield json.dumps({"type": "<步骤文本>"})
             │
             ▼
chat_servcie._generate_tcm_agent_stream
  └─ yield f"data: {chunk}\n\n"          # 原样透传，不包装
             │
             ▼
前端: data.type 非 content/error → 追加 agentSteps（实时）
```

### 2.1 SSE 原始事件示例

```text
data: {"type": "thread_init", "thread_id": "..."}

data: {"type": "已加载人物画像（健康素养中等/风险标签 0）；当前健康目标 1 个/待办任务 1 个（逾期0）"}

data: {"type": "安全检查", "content": "正在进行安全检查..."}

data: {"type": "意图识别", "content": "正在识别您的意图..."}

data: {"type": "工具调用: medical_calculator(bmi)…"}

data: {"type": "工具结果: 22.86 kg/m²"}

data: {"type": "生成回答", "content": "正在生成回答..."}

data: {"type": "content", "content": "你的 BMI 是 "}
...

data: {"type": "done", "query_type": "tcm-chat", "steps": [
  "已加载人物画像（...）",
  "工具调用: medical_calculator(bmi)…",
  "工具结果: 22.86 kg/m²",
  "工具调用: medical_calculator(bmi) -> 22.86 kg/m²",
  "工具 Agent 回答完成"
]}
data: [DONE]
```

> 工具步骤事件一定在 `content` 之前（工具 Agent 是「先工具、后回答」），并在 `done` 之前。
> 实际顺序还取决于 LangGraph 事件与 RAG 检索先后，前端按到达顺序追加即可。

---

## 3. 为什么是「双通道」

项目当前用 `graph.astream_events(version="v2")` 驱动流式输出（节点状态、token、interrupt 都依赖它）。
在 **langgraph 1.1.3** 中：

- `get_stream_writer()` 写入的 custom chunk **只会**在 `graph.astream(stream_mode="custom")` 时可见，
  `astream_events` 不会转发（已实测）；
- 而 `langchain_core.callbacks.manager.adispatch_custom_event()` 派发的自定义事件，会以
  `on_custom_event` 出现在 `astream_events` 流中（已实测）。

因此 `_emit_tool_step()` 同时尝试两条通道：

1. `StreamWriter`（future-proof：若后续改为 `stream_mode=["custom", ...]` 可零改动生效）；
2. `adispatch_custom_event`（当前 `astream_events` 链路真正生效的通道）。

两条都可用时可能重复，`tcm_service` 按文本去重；两条都不可用时静默降级。

---

## 4. 去重与 done.steps 审计

`tcm_service.chat_stream_with_tcm_agent`：

```python
streamed_tool_steps: list[str] = []          # 已实时发送的步骤（保序）
_streamed_tool_step_set: set[str] = set()    # 去重集合

elif event_kind == "on_custom_event":
    if event_name != TOOL_STEP_EVENT_NAME:
        continue
    step_text = data.get("type") or data.get("content")
    if step_text and step_text not in _streamed_tool_step_set:
        _streamed_tool_step_set.add(step_text)
        streamed_tool_steps.append(step_text)
        yield json.dumps({"type": step_text}, ensure_ascii=False)

# done 之前：
state_steps = (aget_state(config).values or {}).get("steps") or []
for step in [*streamed_tool_steps, *state_steps]:
    if step and step not in executed_steps:
        executed_steps.append(step)
```

- 实时事件只负责"即时展示"；`done.steps` 仍包含**全部**工具步骤（含实时步骤文本和
  `工具调用: ... -> N 条` 审计行），去重保序，不会因为流式而丢审计；
- 未开流式（`stream=false`）路径不受影响，工具步骤本来就在 `TCMOutputState.steps`。

---

## 5. 降级与容错

| 场景 | 行为 |
|---|---|
| 单测/脚本直接调用 handler（无图上下文） | `get_config()` / `get_stream_writer()` 抛错被捕获，`adispatch_custom_event` 也失败 → 仅收集 steps |
| 模型不支持工具/工具 Agent 失败 | 无自定义事件；steps 记录降级说明，回退普通回答 |
| 回调 `on_step` 抛异常 | `agent_loop._call_on_step` 吞掉；工具循环与最终回答不受影响 |
| 工具执行异常/未知工具 | 仍回调 `工具结果: 执行异常/未知工具`，并结构化进 ToolMessage |
| 前端未升级 | 多收到 `data: {"type": "工具调用: ..."}`，旧前端忽略未知类型，不报错 |
| 自定义事件重名/未知 name | `tcm_service` 只消费 `tool_step`，其他 name 忽略 |

`on_step` 支持同步或异步回调（返回 awaitable 会被 await）；每次工具调用固定两次回调，
最多 3 轮（`TOOL_AGENT_MAX_ROUNDS=3`）。

---

## 6. 限制

1. **工具阶段非流式**：工具内部执行（Neo4j/DB/FHIR/计算）是同步等待，只暴露"开始/结果"两个
   步骤事件，看不到工具内部细节（如逐条查询）。
2. **事件粒度是工具级**：一次多工具调用会依次出现 2N 个事件（调用/结果各 N），不做压缩。
3. **resume_stream 未接入**：`resume_stream`（interrupt 后续跑）复用同一图但未加
   `on_custom_event` 分支；当前工具 Agent 只会在第一轮 `respond_to_general_query` 触发，
   通常不涉及 resume，故未扩展（后续可复用同一逻辑）。
4. **顺序依赖 LangGraph 事件**：`on_custom_event` 与 `on_chat_model_stream` 的相对顺序取决于
   节点执行；工具步骤在工具 Agent 回答生成前发出，正常先于 `content`。
5. **文本去重**：同一工具被调用两次且参数/结果完全一致时，第二条实时事件会被去重
   （done.steps 仍保留审计行）；这是为了避免前端出现重复步骤。

---

## 7. 测试

### 7.1 单元测试

```bash
docker cp zhongyi-agentic/backend/tests/test_tool_stream.py zhongyi-backend:/app/tests/
docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_tool_stream -v
```

`test_tool_stream.py`（16 条）覆盖：

- `run_tool_agent(on_step=)`：单工具调用前/后顺序、多工具顺序、多轮顺序、异步回调、
  回调异常不影响回答、回调可选、未知工具/工具异常的结果事件；
- handler：`adispatch_custom_event` 收到 `tool_step` 事件且 payload 顺序正确、
  `get_stream_writer` 缺失时仍走回调、派发失败不影响最终回答；
- tcm_service：自定义事件 → 实时步骤 SSE、去重、未知事件名忽略、空 payload 忽略、
  content/done 协议不变、done.steps 合并实时步骤 + 图上 steps 且无重复。

### 7.2 流式实测（用户账号）

请求 `POST /api/v1/chat/generate`，`stream=true`，query=`帮我算 BMI 175cm 70kg`，
原始 SSE 中应先出现工具步骤事件（`{"type": "工具调用: medical_calculator(bmi)…"}`、
`{"type": "工具结果: ..."}`），再出现 `content` 与 `done`（见 §2.1 示例格式）。

---

## 8. 如何把流式步骤扩展到其他节点

1. 在节点内构造同步/异步 `emit(text)`，调用 `general handlers._emit_tool_step(text)`；
2. ensure 该节点在 `_ANSWER_STREAM_NODES`（若也输出正文）或至少其事件能到达
   `astream_events`；
3. `tcm_service` 已按 `TOOL_STEP_EVENT_NAME` 统一消费，无需改动；
4. 新增测试：`run_tool_agent` 层测 `on_step`，`tcm_service` 层测事件→SSE 与 done 审计。

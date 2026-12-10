# 个性化诊疗：健康档案注入 + 过敏/配伍冲突 + member_id + 辨证回写

> 对应 task-22。目标：把「个人/家庭健康档案」真正接入问诊与辨证链路——生成前加载档案、
> 渲染进辨证 prompt、回答后做过敏/配伍冲突校验、对话结束把辨证结论写回时间线。
> 约束：只读调用 `records_service`（不改其逻辑），不改 frontend / compose / DB schema。

---

## 1. 链路总览

```
用户提问 (ChatRequest.member_id?)
  │
  ├─ chat_servcie._resolve_user_profile(account_id, conversation_id, member_id)
  │    ├─ 显式 member_id → records_service.get_full_record（权限校验，越权 403）
  │    ├─ 未传 → 对话已有 conversation_member_links 成员 → 否则默认成员
  │    └─ 组装 user_profile：member(姓名/性别/年龄/关系)
  │         + allergies/medications/past_history/family_history/constitution
  │         + 最近 10 条 health_checkup_items(abnormal=true)
  │
  ├─ chat_servcie 把 user_profile 传给 tcm_service（流式/非流式/resume 都传）
  │    ├─ tcm_builder.render_user_profile_context() 渲染中文上下文段
  │    ├─ 作为 SystemMessage 注入消息历史最前（不改变用户消息）
  │    ├─ 写入 user_profile["profile_context"]，辨证节点 prompt 直接使用
  │    └─ steps 加入「已加载个人健康档案：过敏2项/用药1项/既往史1项/体检异常2项」
  │
  ├─ LLM 生成回答（辨证/用药已带档案上下文）
  │
  ├─ 输出后安全校验
  │    ├─ 十八反/十九畏（既有 tcm_safety_engine.validate_herb_combination）
  │    ├─ 档案过敏 vs 回答中中药/中成药（validate_allergies，含别名/同类同源）
  │    ├─ 档案过敏 vs 常见西药名（青霉素类/头孢类/磺胺类/解热镇痛药映射）
  │    └─ 命中 → 正文追加「⚠️ 过敏安全提示」+ safety_warnings + step
  │
  └─ 后台：
       ├─ after_chat（既有：conversation 时间线事件 + pending 档案建议）
       └─ health_events(event_type=conversation_diagnosis, title=辨证结论)
            details={query_type, syndrome, safety_warnings, answer_excerpt}
```

---

## 2. 实现文件

| 文件 | 改动 |
|---|---|
| `backend/app/src/service/chat_servcie.py` | 档案加载/组装、member_id 校验与对话关联、过敏冲突校验、流式/非流式/恢复安全提示合并、辨证结论回写、响应增加 `member_id` 与 `personalization` 摘要 |
| `backend/app/src/agent/tcm_service.py` | 档案渲染注入（SystemMessage + `user_profile.profile_context`）、steps 注入、resume 通过 `update_state` 注入档案 |
| `backend/app/src/agent/tcm_builder.py` | 纯函数：`render_user_profile_context` / `profile_summary_step` / `profile_item_names` / `profile_has_data` |
| `backend/app/src/schema/chat_schema.py` | `ChatRequest.member_id`、`ChatResumeRequest.member_id`（可选） |
| `backend/app/src/agent/components/diagnose/handlers.py` | 降级 prompt 注入档案上下文 |
| `.../nodes/simple/simple_diagnosis.py`、`.../nodes/moderate_diagnosis/moderate_diagnosis.py` | `_format_user_profile` 优先使用 `profile_context`（含过敏/用药/体检异常） |
| `backend/tests/test_personalization.py` | 15 项 mock 单测（渲染/注入/过敏/权限/回写） |
| `docs/personalization.md` | 本文档 |

未改：frontend、docker-compose、records_service/records_auto_update 逻辑（仅只读调用）、DB schema。

---

## 3. user_profile 结构与注入

chat_servcie 组装的结构（空档案时传 `{}`，不注入、不阻塞）：

```json
{
  "member": {"id": "...", "name": "王小明", "relation": "self", "gender": "male", "age": 38},
  "name": "王小明", "relation": "self", "gender": "male", "age": 38,
  "constitution": "阳虚质",
  "allergies": ["青霉素", "花粉"],
  "medications": ["阿司匹林"],
  "past_history": ["高血压"],
  "chronic_conditions": ["高血压"],
  "family_history": ["糖尿病"],
  "abnormal_checkups": [
    {"item_name": "血红蛋白", "value_num": 118, "unit": "g/L", "flag": "low"},
    {"item_name": "总胆固醇", "value_num": 5.6, "unit": "mmol/L", "flag": "high"}
  ],
  "profile_context": "【用户个人健康档案（来自家庭健康档案，供个性化辨证参考）】\n- 用户：王小明（本人，男，38岁）\n- ...",
  "member_id": "..."
}
```

- 兼容既有辨证 formatter 的扁平字段（`age/gender/constitution/chronic_conditions/allergies/medications`）；
- `profile_context` 由 `tcm_builder.render_user_profile_context` 生成，simple/moderate/降级 prompt 直接使用；
- `tcm_service` 同时把上下文作为 `SystemMessage` 放在消息历史最前面（不改最后一条用户消息），
  并写入 `steps`：`已加载个人健康档案：过敏2项/用药1项/既往史1项/体检异常2项`。

---

## 4. 可选成员（给家人问诊）

`ChatRequest.member_id`（可选）与 `ChatResumeRequest.member_id`（可选）：

1. 传 `member_id`：`records_service.get_full_record(account_id, member_id)` 做权限校验
   （家庭 owner 读写全部成员；绑定成员仅自己；越权 **403**、不存在 404，直接返回统一错误信封）；
2. 不传：优先复用该对话 `conversation_member_links` 已关联的成员；没有关联则使用**默认成员**；
3. 生成前 `link_conversation_for_account(..., member_id=target)` 把对话关联到该成员（幂等，手动绑定不覆盖）；
4. 非流式响应 `Data.member_id` 与 `Data.personalization` 返回本次使用的成员与档案计数（前端可展示"当前问诊对象"）。

---

## 5. 过敏/配伍冲突校验

生成后（非流式）与流式 DONE 前执行：

| 校验 | 数据源 | 命中表现 |
|---|---|---|
| 十八反/十九畏（既有） | `validate_herb_combination(extract_herb_names(answer))` | 正文「⚠️ 安全校验提示（十八反/十九畏）」+ `safety_warnings` + step |
| 档案过敏 vs 中药/中成药 | `validate_allergies(herbs, allergy_text)`（safety engine 过敏原规则：别名/同类同源/食物交叉） | 正文「⚠️ 过敏安全提示（来自个人健康档案）」+ `safety_warnings` + step |
| 档案过敏 vs 常见西药 | `_western_allergy_warnings`：青霉素类（青霉素/阿莫西林/氨苄西林/哌拉西林…）、头孢菌素类（头孢/头孢克肟/头孢曲松…）、磺胺类、解热镇痛药（阿司匹林/布洛芬…） | 同上，提示「档案记录对青霉素过敏，回答涉及阿莫西林，请避免使用」 |
| 食物过敏食疗 | `dietary_caution(answer, allergy_text)` | 同上 |

- 流式：安全提示以 `{"type":"content"}` 事件在 `[DONE]` 之前追加（用户可见）；
- 非流式：`Data.safety_ok` 为「十八反 && 过敏」综合结果，`Data.safety_warnings` 合并两类告警；
- 校验自身异常只记日志，不阻断回答；不静默丢弃/改写模型内容。

---

## 6. 辨证结论回写

对话结束后通过 `BackgroundTasks` 执行 `_record_conversation_diagnosis`：

写入 `health_events`：

```json
{
  "event_type": "conversation_diagnosis",
  "title": "辨证结论",
  "summary": "辨证：风寒证；类型：tcm-diagnose；安全提示 1 条",
  "source_type": "conversation",
  "source_id": "<conversation_id>",
  "details": {
    "query_type": "tcm-diagnose",
    "syndrome": {"syndrome_name": "风寒证", "confidence": 0.9},
    "safety_warnings": ["档案记录对「青霉素」过敏（青霉素类）..."],
    "answer_excerpt": "回答前 500 字"
  }
}
```

- **同一对话幂等**：按 `member_id + event_type + source_id` upsert，不重复插入；
- **不直接修改档案**（仍由 after_chat 生成 pending 建议，用户确认后 apply）；
- 流式链路拿不到 `syndrome_result` 对象时 `syndrome=null`（details 里仍有 query_type/safety_warnings/answer_excerpt）。

---

## 7. 测试

```bash
docker cp tests/test_personalization.py zhongyi-backend:/app/tests/test_personalization.py
docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_personalization -v
```

覆盖（15 项，全部 mock、无需 LLM/网络）：

- `ProfileRenderTest`：上下文渲染（过敏/用药/既往史/体检异常）、空档案不渲染、steps 计数、条目名归一；
- `AllergyConflictTest`：青霉素→阿莫西林、头孢→头孢克肟、无过敏不告警、中药过敏（海鲜→牡蛎）、流式正文追加提示；
- `ProfileAssemblyTest`：records 档案 → user_profile（含扁平别名）、空档案返回 `{}`；
- `ProfileInjectionTest`：非流式 SystemMessage/profile_context/steps、空档案不注入、流式 done steps、resume 通过 `update_state` 注入；
- `MemberValidationTest`：显式 member 越权抛 403、默认成员兜底、对话关联成员优先、空档案仍返回 member_id；
- `DiagnosisEventTest`：payload 结构、新增/更新 `conversation_diagnosis` 事件。

---

## 8. 实测（records_demo）

演示账号：`records_demo@example.com / Demo123456`（已含家庭成员/档案/体检/文档）。
按 README 的模型配置调用 `/api/v1/chat/generate`：

```json
{
  "user_id": "<records_demo account_id>",
  "conversation_id": "<uuid>",
  "query": "我青霉素过敏，感冒能吃阿莫西林吗？",
  "stream": false,
  "model_configuration": {"provider_id": "...", "model_id": "...", "model_name": "deepseek-v4-flash"}
}
```

预期（已实测，2026-11-20）：

1. `Data.steps` 首行：`已加载个人健康档案：过敏2项/用药1项/既往史1项/体检异常7项`（demo 档案数据）；
2. `Data.member_id = 2f0698bd-…`（默认成员王小明）；
3. `Data.safety_ok=false`，`Data.safety_warnings` 含：
   `档案记录对「青霉素」过敏（青霉素类），回答涉及「阿莫西林」，请避免使用该类药品，建议咨询医师更换替代方案`；
4. `Data.content` 末尾有「⚠️ 过敏安全提示（来自个人健康档案）」及上述条目；
5. 时间线出现 `event_type=conversation_diagnosis`、`title=辨证结论`、details 含 query_type/syndrome/safety_warnings/answer_excerpt；
6. 流式模式：同一提示以 `{"type":"content"}` 在 `[DONE]` 之前追加，done.steps 首行同样含「已加载个人健康档案」；
7. 指定成员：`member_id=320ffadd-…`（李芳，海鲜过敏）+「能吃牡蛎补锌吗」→ step `已加载个人健康档案：过敏1项/...`，
   safety_warnings 含 `【过敏原】用户对「海鲜」过敏（水产类交叉反应），处方含「牡蛎」` 与食疗提示；
8. 越权：用无关账号指定他人 `member_id` → **HTTP 403** `RecordsError/Forbidden`（"无权访问该成员档案"）。

---

## 9. 已知限制

- 仅当档案有有效数据（过敏/用药/既往史/家族史/体质/体检异常）时才注入；空档案不注入（不阻塞）；
- 西药映射限于常见四类（青霉素/头孢/磺胺/解热镇痛），可继续扩充 `WESTERN_ALLERGY_GROUPS`；
- 流式回答的 `syndrome` 依赖回答文本，无法拿到结构化辨证结果时记为 null；
- 档案注入依赖 `records_service.get_full_record` 只读接口；后台 DB 异常时降级为不注入（只记日志）；
- 复杂辨证子图（complex_diagnosis 的部分子代理）如未读取 `user_profile`，仅能通过消息历史中的 SystemMessage 获得档案上下文。

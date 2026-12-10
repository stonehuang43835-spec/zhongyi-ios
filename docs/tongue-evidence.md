# 舌象区域特征进入辨证证据链（Tongue Evidence）

> 对应 task-46：问诊页已做舌象分析（舌色/苔色/区域/齿痕/裂纹），后端把该结果**结构化注入**
> profile_context、SystemMessage 与辨证子图 prompt，使回答/辨证结论能引用"舌根苔黄、齿痕、裂纹"等客观特征。
> 约束：图片分析结果仅客观参考，不单独作为诊断；无舌象不注入、不阻塞对话。

---

## 1. 请求契约

`ChatRequest` / `ChatResumeRequest` 新增可选字段（pydantic）：

```json
{
  "user_id": "…",
  "conversation_id": "…",
  "query": "我最近怕冷乏力，帮我看一下",
  "model_configuration": { "…": "…" },
  "tongue_analysis": {
    "tongue_color": "淡红",
    "coating_color": "黄",
    "coating_texture": "厚腻",
    "tongue_shape": "胖大",
    "regions": [
      {"region": "tip", "color": "偏红"},
      {"region": "root", "coating": "苔黄"},
      {"region": "edge", "note": "齿痕"}
    ],
    "tooth_marks": true,
    "cracks": "裂纹",
    "analysis": "舌淡红、苔黄厚腻，舌尖偏红，舌根苔黄，齿痕，裂纹",
    "created_at": "2026-11-20T10:00:00"
  }
}
```

**字段白名单**：`tongue_color / coating_color / coating_texture / tongue_shape / regions /
tooth_marks / cracks / analysis / created_at`，其他字段丢弃（防注入）。
**限制**：整体 JSON ≤ **12KB**；超限 → 字段置 None、`logger.warning`，对话继续（不 422）。
`regions` 最多 8 条，仅保留 `region/zone/name/color/coating/note/confidence`；
文本字段按上限截断（analysis ≤1200 字）。

**传递方式**：schema 校验后把 sanitized 结果放入 `contextvar`（`_CURRENT_TONGUE`，请求级、任务间隔离），
`tcm_service` 在请求上下文读取后并入 `user_profile["tongue_analysis"]`——因此无需改 chat_servcie 调用链。

---

## 2. 注入点与渲染

### 2.1 `profile_context`（SystemMessage + 各节点 prompt）

`TCMAgentService._prepare_profile` 末尾追加：

```
【舌象客观特征（图片分析，仅客观参考）】
- 舌色：淡红
- 苔色：黄
- 苔质：厚腻
- 舌形：胖大
- 区域：舌尖偏红、舌根苔黄、舌边齿痕
- 齿痕：有
- 裂纹：裂纹
- 分析：舌淡红、苔黄厚腻，舌尖偏红，舌根苔黄，齿痕，裂纹
辨证时请把以上舌象客观特征作为参考证据之一，与问诊症状/既往史/体检异常综合判断；
图片分析结果仅客观参考，不单独作为诊断结论。
```

同一段进入：
- 父图 `SystemMessage`（`_inject_profile_messages`）；
- 诊断子图 `user_profile`（handlers 透传；`simple/moderate` 的 `_format_user_profile`、`complex` 的
  `_build_diagnosis_prompt` 使用 `build_profile_section` 渲染）；
- `handlers` 同时把舌象写入子图输入 `tongue_analysis` 字段（moderate/simple prompt 的 `{tongue_analysis}` 占位）。

### 2.2 steps

`_prepare_profile` 追加：`已加载舌象分析结果（舌色/苔色/区域/齿痕/裂纹）`
（与档案/画像/目标/趋势/可穿戴 steps 以 `；` 合并）。无舌象不追加。

### 2.3 个性化依据

`diagnose/utils/profile_context.build_personalized_evidence` 增加：
`结合舌象：舌尖偏红、舌根苔黄、舌边齿痕、齿痕、裂纹`
→ 中等辨证/复杂诊断答案末尾【个性化依据】中出现；复杂诊断 `diagnosis_result.personalization.evidence` 同样包含。
不写 `health_events`（避免时间线噪声）。

---

## 3. 示例

请求（带舌象）→ steps（首行）：

```
已加载个人健康档案：…；已加载人物画像（…）；当前健康目标 5 个/待办任务 5 个（逾期1）；
已加载体检趋势（…）；已加载可穿戴设备数据（7 类指标）；已加载舌象分析结果（舌色/苔色/区域/齿痕/裂纹）
```

辨证回答末尾：

```
【个性化依据】
- 结合用户对「青霉素、花粉」的过敏史，已避开相关用药/药材
- 结合用户「高血压」既往史调整辨证与用药建议
- 结合舌象：舌尖偏红、舌根苔黄、舌边齿痕、齿痕、裂纹
```

---

## 4. 测试

```bash
docker cp tests/test_tongue_evidence.py zhongyi-backend:/app/tests/
docker cp app/src/agent/components/diagnose/utils/tongue.py zhongyi-backend:/app/app/src/agent/components/diagnose/utils/
docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_tongue_evidence -v
```

`test_tongue_evidence.py` **21 项**：

- 字段白名单/regions 规范化/空值丢弃/非 dict 忽略/超 12KB 忽略并 warning；
- ChatRequest/ChatResumeRequest 接受 tongue 并写入 contextvar；超限字段为 None；
- 渲染：舌色/苔色/苔质/舌形/区域（舌尖/舌根/舌边）/齿痕/裂纹/分析；
- `_attach_request_tongue` 合并；`_prepare_profile` 注入 context+steps、无舌象/坏数据不阻塞；
- `build_profile_section`/`build_personalized_evidence` 含舌象；
- 复杂诊断 prompt 含舌象段；中等 `_format_user_profile` 含舌象。

实测（records_demo，2026-11-20，脚本 `_scratch/t46_e2e.py` / 结果 `_scratch/t46_e2e_result.json`）：

- 普通问诊带舌象 → steps 首行末段出现
  `已加载舌象分析结果（舌色/苔色/区域/齿痕/裂纹）`；回答开头引用
  `舌淡红、胖大有齿痕、黄厚腻苔` 并提示"不能只凭舌象判断"。
- 辨证链路（首轮 interrupt → 追问补答 + 舌象）→ steps 同样含舌象段；回答【个性化依据】含
  `结合舌象：舌尖偏红、舌根苔黄、舌边齿痕、齿痕、裂纹`。
- 超 12KB 舌象（analysis 13KB）→ HTTP 200、字段被忽略（`tongue_analysis 原始大小 40265B 超过 12288B，已忽略` warning），
  steps 无舌象段，对话正常完成。

---

## 5. 限制

- 舌象来自图片分析模型，**仅客观特征参考**，不能单独作为辨证/诊断结论；提示词已注明。
- 12KB 限制按原始请求 JSON 计算，超限静默忽略（warning 日志），前端应只传必要字段。
- 舌象不写 `health_events`（避免噪声）；如需留痕由舌象 API 自身历史记录负责。
- 追问恢复（ChatResumeRequest）同样可带舌象；若不带则沿用首轮已注入的舌象（图状态/本轮 profile）。
- `contextvar` 为请求级；跨请求不会串数据，但后台任务（非请求上下文）不会自动获得舌象。

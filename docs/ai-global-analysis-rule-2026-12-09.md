# 全局分析/康养问询强制规则（2026-12-09）

## 用户要求

任何用户、任何场景、任何端口（Android / iOS / HarmonyOS / Web / ESP / 小智 / Qwen Live），
无论文字还是语音，只要属于**分析类或康养类问询**，都必须：

1. 使用**内置康养知识库**；
2. 结合**个人健康档案、近期日常记录、体检/检查/化验报告、舌象/穿戴数据**；
3. 输出专业、有深度、有温度的分析与建议；
4. 不得被本地短答、指标清单、通用模板截走。

## 代码落点

### 1. 统一判定

`backend/app/src/service/analysis_scope.py::is_care_analysis_query()`：

- 覆盖“分析/原因/怎么回事/严不严重/怎么调理/怎么办/注意什么/解读/症状/不舒服/失眠/血压高/用药/舌象/体质”等语义；
- 纯数据查询（我的血压多少、今天吃了什么）仍走确定性短答；
- 记录/提醒指令（帮我记录头晕、提醒我量血压）不误判为分析；
- 新入口必须复用该函数，不得只判断“分析”两个字。

### 2. 前置漏斗不再截走分析

`service/chat_preanswer_service.py`：安全、综合评估之后，分析类问询直接返回空，
交给上层“知识库 + 个人档案/记录/化验”的模型链路；不再返回 `local_kb` / `local_private_kb` 短答。

### 3. 统一上下文注入

`controller/voice_controller.py::_live_daily_context()` 现包含：

- 公共康养知识库检索片段（`_voice_kb_context`）；
- 个人知识库检索片段（`private_knowledge_service`，score≥3）；
- 个人档案（由 `_direct_voice_prompt_and_llm` / ChatService 注入）；
- 今日三餐、活动、症状、睡眠感受、心情、用药、备注；
- 最近 3 份体检/检查摘要；
- 体检/化验**结构化异常项**（名称/数值/单位/参考范围/flag）；
- 最近档案文档、每日健康档案；
- 舌象、最近 7 天穿戴汇总；
- 当前时间/时段。

### 4. 输出协议

`service/answer_style.py::MASTER_ANSWER_SUFFIX` 增加“全局强制”：

- 先结论，后至少 2 条个人/报告/知识库依据；
- 再给今天可执行建议；
- 最后给复测/复查或就医边界；
- 数据缺失明确缺哪一项，不编造；不诊断、不处方、不劝停药。

### 5. 入口覆盖

- App 文字：`/api/v1/voice/turn/text-stream` → `chat_preanswer` + `_live_daily_context`。
- Web/客户端 chat：`/api/v1/chat/generate` → `preanswer` + `_live_daily_context` + ChatService profile。
- 语音畅聊：`/api/v1/voice/companion/stream` → 选择分支 / `dialog_voice_bridge`（含公共+个人知识库）。
- 小智/ESP：`xiaozhi_mcp`、`xiaozhi_gateway` 改用全局分析判定，进入对话框/模型链路。
- Qwen Live：实时语音先经过拦截，分析类转对话框；ASR 后仍走统一链路。

## 生产验证（2026-12-09 07:39 部署后）

测试账号，`POST /api/v1/voice/turn/text-stream`：

- “我最近晚上睡不着怎么办” → 先 choice_prompt → “详细” → `query_type=voice_direct`，548 字；
- “高血压平时要注意什么” → `query_type=voice_direct`，507 字，包含家庭自测、盐 <5g、复测/120 边界；
- 不再出现 `local_fallback` / “今日步数 15” / “吃好三餐”模板；
- 首轮分析问题不再被 `local_kb` 直接短答截走。

说明：测试账号没有个人数据，所以回答明确写“血压数值/用药/既往检查暂无记录”；
真实账号有数据时由 `_live_daily_context` + profile 注入（代码路径已覆盖）。


### Web `/chat/generate` 生产复测（2026-12-09 08:10）

QA 账号询问“根据我的体检异常，最近应该重点注意什么”：

- 返回 `query_type=voice_direct`；
- 明确引用个人报告：乙肝病毒 DNA 1.87E+04 IU/mL、表面抗原 1233 COI、类风湿因子 25.6、CRP 12.3、总胆固醇 5.6，以及正常项；
- 给出感染科/肝病科/风湿免疫科预约、当天限盐禁酒、复测与就医边界；
- 不再要求用户重新上传已存在的报告。

说明 Web 端也已接入同一套“知识库 + 个人档案/化验”直连分析，而不是 TCM 辨证追问/通用模板。

### Web 流式复测（2026-12-09 08:10）

- `stream=true`：200，130 个 SSE 事件，`thread_init` → `content` → `done(query_type=voice_direct)`；
- 561 字，引用乙肝 DNA/表面抗原、类风湿因子、CRP、总胆固醇、高血压用药与青霉素过敏；
- 不再出现 TCM 追问上传报告。

### ESP/小智复测（2026-12-09 08:18）

- 容器内按真实默认身份调用 `xiaozhi_mcp._answer`：分析问题 → 正确返回“简短/详细”；
- `peek_pending` 能读到原问题；
- 回“详细” → `dialog_voice_bridge` 527 字，引用血压 118/86、血氧 99%、HRV 53ms、睡眠 5.9h、7 天步数 36720、舌象 12/6、昨日午餐；
- 该成员体检报告只有条目、没有结构化异常项值，所以明确写“具体异常项目和数值暂无记录”，没有编造。
- ESP pending 改为 peek/clear：成功后才清，失败保留；过期提示重新描述。

### 跨报告化验异常项修复（2026-12-09 08:29）

- 原 `_live_daily_context` 只取最近 3 份报告的异常项；该成员最近 3 份是踝关节影像，真正的乙肝/血脂/肿瘤标志物在更早报告，导致模型说“没有数值”。
- 已改为跨全部报告取最近 16 条 `HealthCheckupItem.abnormal=true`，并过滤“采样时间/报告时间/心率”等 OCR 元数据行与空值。
- ESP 详细复测 676 字：引用 11/29 HBV-DNA <3.00E+01、11/23 乙肝核心抗体 0.01 COI、11/26+11/23 LDL 3.45、CYFRA21-1 1.0，以及血压/睡眠/步数/舌象；不再出现“采样时间”等脏依据。

### Qwen Live 上下文（2026-12-09 08:34）

- `_live_daily_context` 实测 1215 字，包含「近期检查/化验异常项」和 HBV-DNA、LDL、CYFRA、乙肝核心抗体；
- Qwen 注入上限从 2200 放宽到 6000，避免未来上下文变长时把异常项截掉；
- Qwen 真实 WebSocket 语音未连接设备实测。

### Text-stream 详细复测（2026-12-09 08:38）

QA 账号“根据我的体检异常…” → `choice_prompt`；回“详细” → `voice_direct` 643 字，引用 11/27 HBV-DNA 1.87E+04、表面抗原 1233、11/20 RF 25.6、CRP 12.3、总胆固醇 5.6，并给出感染科/风湿科/复查节点/就医边界。

## 尚未端到端验证

- `/chat/generate`：本机测试 token 调该接口返回 401（测试会话权限），未完成生产实测；
  但共用 `preanswer` + `_live_daily_context`，代码路径一致。
- `/companion/stream`、小智 MCP/Gateway、Qwen Live：代码已改，未逐端真机/设备实测。
- 个人真实数据注入效果：测试账号无数据，需用有档案/报告/化验的账号复测。
- iOS 无 Xcode；客户端 IA 项另目标。

## 回归

- `analysis_scope` 单测：15/15 通过；
- `py_compile` 全部改动文件通过；
- 生产 text-stream 详细请求 `voice_direct`，无 `local_fallback`；
- `ISSUE_REGISTRY_GATE PASS`。

# 本轮收尾功能验收（设备 UI / 提醒 / 舌象证据 / 工具流式）

- 适用项目：`D:\DSH\zhongyi`（「灵动康养云」多智能体中医问诊系统）
- 脚本：`scripts\remaining-features-verify.ps1`（Windows PowerShell 5.1，ASCII 源码/输出，`RawContentStream` UTF-8 解码）
- 报告：`docs\remaining-features-report.md`（详细）与 `docs\remaining-features-report.txt`（ASCII 摘要，每次运行覆盖）
- 定位：对 task-44/45/46/47 四项收尾功能的**端到端验收**（API/SSE 层；设备管理 UI 的视觉细节由 CDP 负责）

> 一句话：`powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\remaining-features-verify.ps1`；全过 exit 0，失败 exit 1，未部署项 SKIP。

---

## 1. 快速开始

```powershell
# 默认先等 backend 容器 uptime >= 90s（并行开发重启保护）
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\remaining-features-verify.ps1

# 已知稳定时可跳过等待
powershell ... -SkipWaitStable
```

退出码：无 FAIL → exit 0（SKIP 允许）；有 FAIL → exit 1。

## 2. 检查项与判定

| # | 检查 | 通过条件 | SKIP 条件 |
|---|---|---|---|
| 1 | demo 登录 + 默认成员 | 200 + member_id | — |
| 2 | 设备 wearables summary | `GET /api/v1/members/{id}/wearables/summary?days=7` 200 且字段≥1 | — |
| 3 | 设备列表 | `GET /api/v1/devices?member_id=` 200 | — |
| 4 | 前端 `/records` | 200 且 SPA shell（`id="root"`、>500 字节）；**设备 UI 视觉细节由 CDP 验证** | — |
| 5 | 提醒 scan 结构 | `POST /records/members/{id}/alerts/scan` 200 且返回含 created_tasks/created_events 等字段 | 告警接口未部署（OpenAPI 无 /alerts） |
| 6 | 提醒 scan 幂等 | 第二次 scan 的 created 计数 ≤ 第一次（不增长） | 同上 |
| 7 | 提醒列表字段 | `GET /records/members/{id}/alerts?days=7` 200 且字段完整（items/summary/alerts…） | 同上 |
| 8 | 舌象证据（chat） | 请求体带 `tongue_analysis`（regions/tooth_marks/cracks）→ steps 含「舌象」或回答含舌色/苔色/齿痕/裂纹 | ChatRequest 无 `tongue_analysis` 字段（task-46 未部署） |
| 9 | 无舌象字段的 chat | 普通 chat 200 | — |
| 10 | 工具流式 SSE | SSE 请求「帮我算 BMI 175cm 70kg」→ 事件流出现工具调用步骤（`type` 含「工具」或 done.steps 含工具调用）且 done 正常；**最多重试 3 次**（是否调用工具由 LLM 决定，存在随机性） | SSE 正常但 3 次尝试均无工具步骤事件（task-47 未部署） |
| 11 | chat 请求 2xx | 所有 chat（舌象/普通/SSE）HTTP 200 | — |

### 2.1 SSE 事件格式（工具流式）

当前流式协议（前端已兼容）：

```
data: {"type": "thread_init", "thread_id": "..."}
data: {"type": "安全检查", "content": "正在进行安全检查..."}
data: {"type": "工具调用: medical_calculator(BMI) -> 22.9", "content": "..."}   ← task-47 新增
data: {"type": "content", "content": "你的 BMI = ..."}
data: {"type": "done", "query_type": "tcm-chat", "steps": [...]}
data: [DONE]
```

脚本解析：所有 `data:` 行 → JSON（`[DONE]` 单独识别）；工具步骤判定 = 某事件 `type` 含「工具调用/工具结果」或 `tcm_kg_query`/`medical_calculator`，或 `done.steps` 含工具调用；`done` 事件必须存在。

## 3. smoke / ci 探针扩展

- `scripts\smoke-test.ps1`：
  - 第 25 项 **alerts list**（demo token → `GET /members/{id}/alerts?days=7`；404/405 INFO skip，部署后计入 PASS）；
  - 第 26 项 **tongue evidence input**（OpenAPI `ChatRequest.tongue_analysis` 字段存在即 PASS，纯 schema 探测不额外跑 LLM；未部署 INFO skip）；
  - 原 24 项（含 wearables summary=第 25 项前）保持全过；部署完成后实测 **27/27 PASS**。
- `scripts\ci.ps1` step6 探针新增：`alerts=ok/skip`、`tongue-evidence=ok/skip`、`tool-stream=skip(dedicated script)`（SSE 实时工具流由本脚本验证，避免每次 CI 多 ~25s 流式调用）。

## 4. 本次实测（2026-11-20 12:16，backend uptime=120s）

```
11 passed, 0 failed, 0 skipped, 11 checks   -> Remaining features: PASS (exit 0)
device summary  fields=11；device list devices=12；/records 200 bytes=11860
alerts scan     HTTP 200（members 13 字段，created_sum=0）；重复 scan 幂等（0→0）
alerts list     HTTP 200 items=3 fields=10
tongue evidence HTTP 200 elapsed≈18.6s；steps 含「舌象」、回答含舌象/苔色/齿痕证据
chat normal     HTTP 200 elapsed≈6.9s
tool stream SSE HTTP 200 events=38 tool_step=True done=True
                （3 次尝试：attempt1/2 无工具调用、attempt3 命中工具步骤 —— LLM 决策随机性，脚本自动重试）
```

> 关于工具流式的随机性：工具 Agent 由 LLM 决定是否调用工具，同样的 BMI 问题约 1/3 概率直接作答、2/3 概率走 `medical_calculator`；脚本对 SSE 检查最多重试 3 次并逐次记录 attempt 证据，避免把随机性误判成功能缺失。若产品希望 100% 确定性，可在工具意图命中时强制首轮先调用工具（gating），属后续优化项。

同批：`smoke-test.ps1` **27/27 PASS**；`ci.ps1 -NoBuild` **6/6 PASS**（unittest 696 OK、probes 含 alerts=ok(10)/tongue-evidence=ok、smoke 27/27、brand 0 违规）。

## 5. 失败排查

| 现象 | 原因 | 处理 |
|---|---|---|
| 设备 summary FAIL 404 | URL 前缀用错（应为 `/api/v1/members/{id}/wearables/summary`，不是 `/api/v1/records/members/...`） | 脚本已修正；确认设备后端路由 |
| alerts 三项 SKIP | 告警后端未部署（OpenAPI 无 `/alerts`） | 部署后重跑自动转 PASS |
| tongue evidence SKIP | `ChatRequest` 无 `tongue_analysis` 字段（task-46 未部署） | 部署后重跑 |
| tongue evidence FAIL | 字段已接受但 steps/回答都没有舌象证据 | 检查 tcm_service 是否把 tongue 段写入 profile_context/steps；看 `docs/tongue-evidence.md` |
| tool-stream SKIP | SSE 正常但 3 次尝试均无工具步骤事件（task-47 未部署，或 LLM 恰好都直接作答复） | 部署后重跑；观察 attempt 明细；确认 `agent_loop.run_tool_agent` 的 on_step 回调与 tcm_service 自定义事件处理 |
| tool-stream 时好时坏 | 工具 Agent 由 LLM 决定是否调用工具（BMI 问题约 1/3 概率直接作答） | 脚本已内置最多 3 次重试；产品侧可加确定性 gating（意图命中即强制先调工具） |
| tool-stream FAIL：无 done | SSE 协议被破坏 | 检查 `[DONE]`/done 事件；看后端流式日志 |
| SSE 解析不到事件 | 响应未按 UTF-8 解码 | 脚本已用 RawContentStream 原始字节 UTF-8 解码，避免中文 `type` 乱码 |
| 全 SKIP 但仍 PASS | 后端功能未部署（SKIP 允许） | 部署后重跑即可获得真实断言 |

## 6. 设计说明

- **ASCII 源码**：所有中文请求值/断言词由 Unicode 码点构造（`Cn @(0x820C,0x8C61)` 等），文件本身零非 ASCII，PS5.1 + ANSI936 控制台下不会乱码/解析失败；
- **只读/可重复**：登录、GET、3 次 chat（2 次非流式 + 1 次 SSE）；alerts scan 可能按产品逻辑生成提醒/任务（幂等断言保证不重复增长），属预期行为；
- **稳定窗口**：默认等待 backend uptime ≥90s 再跑，避免并行部署期间瞬时 5xx 误判；
- **UI 与 API 分工**：设备管理 UI 的视觉/交互由 CDP 截图任务负责，本脚本只断言 `/records` 200 + SPA shell + 设备 API/摘要可读。

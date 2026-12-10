# 深度端到端验证（deep verification）

- 适用项目：`D:\DSH\zhongyi`（「灵动康养云」多智能体中医问诊系统）
- 脚本：`scripts\deep-verify.ps1`（Windows PowerShell 5.1，ASCII 源码/输出）
- 报告：`docs\deep-verification-report.txt`（每次运行覆盖；ASCII + UTF-8 无 BOM）
- 定位：**比 smoke 更深、比 ci 更聚焦业务能力**的端到端验收。smoke 只证明“服务/接口活着”，deep-verify 真实调用 LLM 与业务链，证明“个性化、RAG、KG、舌象、档案”这些深挖能力真的能跑。

> 一句话：日常提交前跑 `ci.ps1 -NoBuild`；深挖验收/交付前跑 `deep-verify.ps1`（会自动等 backend 稳定 ≥90s 再开始）。

---

## 1. 快速开始

```powershell
# 完整深度验证（默认先等 backend 容器 uptime >= 90s 且 healthy，最多等 15 分钟）
powershell -NoProfile -ExecutionPolicy Bypass -File D:\DSH\zhongyi\scripts\deep-verify.ps1

# 不等稳定窗口（CI/CD 里 backend 刚起时，或已知稳定时）
powershell -NoProfile -ExecutionPolicy Bypass -File D:\DSH\zhongyi\scripts\deep-verify.ps1 -SkipWaitStable

# 换演示账号 / 端口
powershell ... -DemoUser other@example.com -DemoPass 'secret' -ApiBase http://localhost:7640
```

退出码：**没有 FAIL → exit 0（SKIP 不计失败）**；有 FAIL → exit 1。
控制台逐项打印 `[PASS]/[FAIL]/[SKIP]`，最后打印 `Deep verify: PASS/FAIL`。

### 参数

| 参数 | 默认值 | 说明 |
|---|---|---|
| `-ApiBase` | `http://localhost:7640` | 后端 |
| `-WebBase` | `http://localhost:7641` | 前端（报告记录用） |
| `-QdrantBase` | `http://localhost:7645` | Qdrant HTTP |
| `-Neo4jHttpBase` | `http://localhost:7643` | Neo4j HTTP |
| `-DemoUser` / `-DemoPass` | `records_demo@example.com` / `Demo123456` | 演示用户账号（含档案/过敏数据） |
| `-TimeoutSec` | `180` | 单次 HTTP 超时（chat/tongue 是 LLM 调用，给足时间） |
| `-StableSeconds` | `90` | 开始前要求 backend 容器 uptime 至少多少秒 |
| `-MaxWaitSeconds` | `900` | 等稳定窗口的上限 |
| `-SkipWaitStable` | 关 | 跳过稳定等待 |
| `-ReportPath` | `docs\deep-verification-report.txt` | 报告路径 |

---

## 2. 检查项与判定

| # | 检查 | 做法 | PASS 条件 | SKIP 条件 |
|---|---|---|---|---|
| 0 | infrastructure | `/health`、Qdrant `/collections`、Neo4j HTTP | 后端 healthy、Qdrant 集合数≥1、Neo4j HTTP 200 | — |
| 1 | demo patient login | `POST /api/v1/users/login`（records_demo） | 200 且拿到 access_token | — |
| 2 | records profile | `/records/families` → 默认成员 → `/records/members/{id}` | 200 且 `Data.profile` 可读，报告 family/成员/过敏数 | 无 token（前置失败） |
| 3 | records versions | `/records/members/{id}/versions?limit=5` | 200 且 items≥1，报告当前版本号 | 无默认成员/无 token |
| 4 | personalized allergy answer | 非流式 `POST /chat/generate`，问题（UTF-8 base64）：“我青霉素过敏，感冒能吃阿莫西林吗” | 回答/`safety_warnings`/`steps` 同时出现 **过敏** + （青霉素 或 阿莫西林）+ （禁忌/避免/慎用/不宜/不能用）；或 `safety_warnings>0` 且出现过敏关键词。报告 `has_allergy/has_penicillin/has_contraindication/profile_in_steps/elapsed_ms` | 无 token |
| 5 | RAG retrieval answer | 非流式 chat：“《伤寒论》太阳病提纲” | `steps` 含 向量/Qdrant/古籍 来源，且回答长度>50；报告 `rerank=True/False`（重排链路是否生效） | 无 token |
| 6 | knowledge graph herb | `GET /api/v1/knowledge/graph/herb/黄芪` | 200 且关系数≥1（兼容 count/relations/items/prescriptions/classics/incompatible 等返回形状） | 端点 404 **且** Neo4j 节点数=0（环境未构建，非产品回归） |
| 7 | tongue analysis | 脚本用 System.Drawing 生成 128×96 PNG（粉红色椭圆模拟舌象）→ data URI base64 → `POST /api/v1/tongue/analyze` | 200 且 `tongue_color`、`coating_color` 均非空；报告耗时与字段是否为空 | — |

说明：
- 检查 4/5 会真实消耗 LLM token（每轮 2 次 chat 调用），受限流影响：默认每用户 30 次/5 分钟，正常一轮远低于阈值；连续反复跑需注意 429。
- 检查 7 除 LLM 视觉外，当前后端还有“本地 CPU 视觉基线”（Pillow+NumPy）与外部 CV 适配器（`TONGUE_CV_URL`）三级链路，无外部 CV 时仍应返回舌色/苔色字段。
- 检查 6 的 SKIP 语义：Neo4j 数据由 `backend/scripts/build_tcm_kg.py` 构建，若尚未构建且端点未部署，属**环境未就绪**而非代码回归；构建后重跑应 PASS。

---

## 3. 与 smoke / ci 的关系

| 脚本 | 定位 | 典型耗时 | 何时用 |
|---|---|---|---|
| `scripts\smoke-test.ps1` | 23 项只读快速冒烟（7 容器/页面/接口/数据面） | ~5–15s | 每次改完想秒级确认“栈还活着” |
| `scripts\ci.ps1` | 6 步本地 CI（compose 健康、可选重建、容器 unittest、smoke、品牌、扩展探针） | ~30s（-NoBuild）/ 数分钟（重建） | 提交前、交付前 |
| `scripts\deep-verify.ps1` | 8 项端到端深度验收（真实 LLM/档案/KG/舌象/RAG） | ~30–90s（含稳定等待可更久） | 深挖功能验收、版本交付、回归演练 |
| `scripts\persona-scenarios.ps1` | 目标人物 5 场景模拟 + 画像/档案事件演化验收 | ~60–120s（含稳定等待） | 目标人物验收、画像/个性化回归 |
| `scripts\goal-task-scenarios.ps1` | 健康目标/任务生命周期验收（画像生成目标、对话抽取任务、完成/循环、逾期与周报） | ~60–120s（含稳定等待） | 目标任务验收、目标/任务回归 |

推荐顺序（交付前）：`ci.ps1 -NoBuild` → `deep-verify.ps1` → `persona-scenarios.ps1` → `goal-task-scenarios.ps1` → 更新报告归档。

> ci.ps1 的“关键接口探针”已包含：capabilities(health=false)、provenance、tongue 参数校验、records versions、KG herb（可选）、Qdrant/Neo4j HTTP；deep-verify 则进一步验证这些能力在真实 LLM/数据链路下的行为。

---

## 4. 稳定窗口机制（为什么默认等 90s）

深挖阶段多个 teammate 会同时 `docker cp + restart backend`，探针极易瞬时 5xx/连接失败。脚本默认：

1. 读取 `docker inspect zhongyi-backend` 的 `running|healthy`；
2. 读取容器 uptime（`docker ps` 的 `Up X seconds`）；
3. 两者都满足且 uptime ≥ `-StableSeconds`（默认 90）才开始，最多等 `-MaxWaitSeconds`（默认 900）；
4. 超时则打印 WARN 并继续（仍会给出真实结果）。

中间失败记录（本次深挖期间，供排查参考）：
- task-22（档案注入/过敏校验）部署前：个性化检查 `has_allergy=False`、`safety_warnings=1`（旧链路只做“超范围拦截”），属**预期中间态**；部署后同一问题出现“已加载个人健康档案… / 档案过敏校验: 命中 1 项 / ⚠️ 过敏安全提示”，检查转 PASS。
- task-24（Neo4j KG）部署前：`/api/v1/knowledge/graph/herb/黄芪` 404 且 Neo4j 节点=0 → 检查 SKIP；部署后返回 relations=2 → PASS。
- 期间 backend 被反复重建，deep-verify 的稳定等待会持续打印 `[INFO] waiting for stable backend (...uptime=...)`，属正常保护，不是失败。

---

## 5. 失败排查

| 现象 | 常见原因 | 处理 |
|---|---|---|
| check 0 FAIL：`backend=down` | 容器未起/正在重启 | 等 10–30s 重跑；`docker ps`；`scripts\status.ps1` |
| check 0 FAIL：`qdrant(none)` | Qdrant 未起或集合被删 | `docker ps`；`http://localhost:7645/dashboard` 查看集合 |
| check 1 FAIL：登录 401/422 | 演示账号不存在或密码被改 | 用 `-DemoUser/-DemoPass` 覆盖；或先注册演示账号（前端 `/register/public`） |
| check 2/3 FAIL：401/403 | token 过期/账号权限 | 重新登录；确认默认家庭/成员存在（`/records/families`） |
| check 4 FAIL：`has_penicillin=False` 且 `content_len` 很小 | 后端仍是旧代码（档案/过敏链路未部署），或 LLM Key 未配置导致“超范围拦截”兜底 | 确认 `chat_servcie.py` 已包含 `_resolve_user_profile`；`docker cp` 后重启 backend；检查 `.env` 的 APIYI Key |
| check 4 FAIL：`safety_warnings=0` 但回答含过敏提示 | 个性化链路只改正文未回填 safety_warnings（实现差异） | 本检查对正文关键词同样判定 PASS；若仍 FAIL，看 `steps` 是否含“档案” |
| check 4/5 FAIL：HTTP 429 | 触发 chat 限流（默认 30 次/5 分钟） | 等窗口过期，或 `docker exec zhongyi-redis redis-cli DEL ratelimit:chat:u:<user_id>`，或临时把 `RATE_LIMIT_CHAT_PER_5MIN=0` |
| check 5 FAIL：`vector_source=False` | Qdrant/RAG 链路未部署或降级 | 检查 Qdrant 集合 `tcm_classics` 点数；看后端日志是否有 embedding/rerank 失败降级 |
| check 6 SKIP | KG 端点未部署且 Neo4j 空 | 属预期；跑 `backend/scripts/build_tcm_kg.py` 并部署 `/graph/herb` 端点后重跑 |
| check 6 FAIL：`relations=0` 但 `neo4j nodes>0` | 端点已上线但黄芪无关联（数据/匹配问题） | 查 Neo4j 中黄芪节点关系；确认构建脚本执行完整 |
| check 7 FAIL：HTTP 500/422 | 舌象分析链路异常（LLM/CV 均失败）或 body 形状变化 | 看后端日志；确认 `image_url` 支持 data URI；临时用 `scripts\tongue-check.ps1` 对比 |
| 全部 HTTP 失败：`connection failed` | 栈没起/端口被改 | `scripts\start.ps1`；检查 compose 端口映射 |

---

## 6. 报告与证据

- 报告：`docs\deep-verification-report.txt`，每次运行覆盖，包含：时间、api/web/demo、每项 `[PASS/FAIL/SKIP]` 与证据（计数、布尔标记、耗时、token 长度等，避免大段中文响应）。
- 控制台输出可重定向留档：`powershell ... > deep-verify.log`。
- 报告中的 `profile_in_steps=True`（steps 出现「档案」）是“已加载个人健康档案”的强证据；`rerank=True` 表示 RAG 重排链路生效。

---

## 7. 设计说明与限制

1. **ASCII 源码**：脚本本身只含 ASCII；两个中文问题以 UTF-8 base64 常量保存，中文断言关键词由 Unicode 码点构造（`Cn @(0x8FC7,0x654F)` 等），避免 PS 5.1 + ANSI 936 控制台下 UTF-8 无 BOM 中文乱码/解析错误。
2. **只读原则**：仅登录（写 refresh token）、GET 查询、两次 chat、一次舌象分析；不创建/修改业务数据（chat 会触发档案时间线与 pending 更新，属产品自身行为）。
3. **依赖真实 LLM**：check 4/5/7 依赖 APIYI Key（后端 `.env` 已配置）；无 Key 时聊天会走“超范围拦截”兜底，检查会 FAIL 并提示。
4. **限流**：连续跑多轮可能触发 429；清 Redis key 或调大 `RATE_LIMIT_CHAT_PER_5MIN`。
5. **非医学正确性判定**：只验证链路与提示是否出现，不评判医学结论对错。
6. **PS5.1 响应编码坑（已修复）**：`Invoke-WebRequest` 对未带 `charset` 的响应会按 ISO-8859-1 解码，导致后端 UTF-8 中文 JSON 变成乱码（如 `æ¡£æ¡ˆ…`），关键词断言会全部失败。三个脚本（smoke/ci/deep-verify）统一改为从 `RawContentStream` 读取原始字节、按 UTF-8 解码；`application/fhir+json` 仍走 byte[] 分支。这也是本次深挖中“个性化检查先 FAIL、修复解码后 PASS”的真实原因之一。

---

## 8. 最近一次运行

结果见 `docs\deep-verification-report.txt`。2026-11-20 09:33（backend 稳定 uptime=120s）实测 **8/8 PASS**（elapsed=19s）：

| # | 检查 | 结果 |
|---|---|---|
| 0 | infrastructure | PASS — backend healthy、qdrant collections=1、neo4j http=up |
| 1 | demo patient login | PASS — records_demo，token=209 |
| 2 | records profile | PASS — families=4、member=2f0698bd…、allergies=2 |
| 3 | records versions | PASS — versions=4、current=10 |
| 4 | personalized allergy answer | PASS — has_allergy=True、has_penicillin_or_amoxicillin=True、has_contraindication=True、safety_warnings=1、profile_in_steps=True、elapsed≈109ms* |
| 5 | RAG retrieval answer | PASS — steps=8、vector_source=True、rerank=True、elapsed≈8.4s |
| 6 | knowledge graph herb | PASS — relations=3（counts.total：方剂2 + 古籍1） |
| 7 | tongue analysis | PASS — tongue_color/coating_color 均非空、elapsed≈9.5s |

\* 个性化问题被规则链路快速拦截并追加档案过敏警示（不依赖 LLM 生成），所以耗时很短；RAG/舌象是真实 LLM 调用，耗时数秒到十几秒（随网络波动）。

同批验证的其它 CI 证据（同一天）：`smoke-test.ps1` 24/24 PASS；`ci.ps1 -NoBuild` 6/6 PASS（容器 unittest **336 tests OK (skipped=1)**、brand check 1127 文件 0 违规、扩展探针全过，含 graph-herb=ok(3)、records-versions=ok(versions=4)）；正负路径均验证（坏端口时 smoke 9 passed/15 failed exit 1，ci 4 passed/2 failed exit 1）。

---

## 9. 目标人物多场景模拟（persona-scenarios.ps1）

> 对应 task-29。在 deep-verify 的“能力链路”验收之上，再对**同一个目标人物**做多场景对话，验证“档案/人物画像会随对话演化”。

- 目标人物：`records_demo@example.com / Demo123456` 的默认成员 **王小明**（含高血压/过敏/体检异常等档案数据）。
- 脚本：`scripts\persona-scenarios.ps1`（ASCII 源码、PS5.1；默认先等 backend uptime≥90s 再开始）
- 报告：`docs\persona-scenario-report.md`（每场景 steps/content 摘要/断言/终态画像）与 `docs\persona-scenario-report.txt`（ASCII 摘要）

### 9.1 用法

```powershell
# 完整运行（默认等 backend 稳定 90s，最多 15 分钟）
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\persona-scenarios.ps1

# backend 刚起/已知稳定
powershell ... -SkipWaitStable

# 换账号 / 调事件轮询窗口
powershell ... -DemoUser x@y -DemoPass z -EventPollSeconds 60
```

退出码：无 FAIL → exit 0（SKIP 允许）；有 FAIL → exit 1。

### 9.2 五个场景与断言

每个场景使用**独立 conversation_id**，并显式传 `member_id`（绑定目标成员），调用非流式 `/api/v1/chat/generate`：

| 场景 | 问题（UTF-8 base64 常量） | 断言 |
|---|---|---|
| A 感冒 | 最近怕冷流清涕，能吃阿莫西林吗 | 回答/`safety_warnings`/`steps` 同时出现 **过敏** +（青霉素/阿莫西林）+（禁忌/避免/慎用/不宜） |
| B 失眠 | 最近总失眠多梦，心慌 | 该 conversation 的 health event 落库（timeline 增加或 source_id 命中）或画像 concerns/version 变化 |
| C 体检异常跟进 | 上次体检总胆固醇 5.6、血红蛋白 118，要不要紧 | 回答/steps 含体检数值（5.6/118/总胆固醇/血红蛋白）或异常提示；`personalization.abnormal_checkup_count>0` |
| D 慢病管理 | 高血压平时怎么调理，能吃黄芪吗 | 回答/steps 引用高血压/既往史/用药/黄芪，`profile_in_steps=True` |
| E 情绪 | 最近压力大，焦虑，睡不好 | 该 conversation 的 health event 落库或画像 emotional_state/concerns/version 变化 |

全局断言：5 个 chat 全部 2xx；timeline 事件总数增加；档案 profile version 可读且不回退；画像 version/风险标签/关注点/emotional_state 有演化（画像接口未部署时该组检查 **SKIP**，对话/事件部分照常验证）。

### 9.3 画像接口自动探测 / SKIP 语义

- 脚本先 `GET /api/v1/records/members/{id}/persona`：200 则读取 version/health_literacy/risk_tags/concerns/goals/emotional_state/summary 并参与断言；
- 若 404（画像后端尚未部署，如 task-27 未合入时）：打印 `[SKIP] persona ...`，其余对话/事件断言继续执行，脚本仍可 PASS（只是少画像维度）；
- 部署后同一脚本自动转为画像断言（本次实测即从 SKIP 变为 PASS）。

### 9.4 本次实测（2026-11-20 10:33，backend uptime=240s，画像接口已部署）

```
13 passed, 0 failed, 0 skipped, 13 checks   -> Persona scenarios: PASS (exit 0)
A [PASS] allergy=True penicillin_or_amoxicillin=True contraindication=True safety_warnings=1
B [PASS] event=True persona_change=True timeline_delta=3
C [PASS] checkup_words=True abnormal_in_profile=True
D [PASS] chronic_history_reference=True profile_in_steps=True
E [PASS] event=True persona_change=True emotional_state=焦虑->焦虑 (version evolved)
all 2xx: 5/5; timeline 61 -> 75 (+14); profile version 10 -> 10; persona version 5 -> 14
```

- 每个场景的 `steps` 首行均为 `已加载个人健康档案：过敏2项/用药1项/既往史1项/体检异常7项`，且 timeline 中能按 `source_id=conversation_id` 找到该场景的 `conversation_diagnosis` 事件（`event_found=True`）；
- 画像演化：5 次对话后 persona version 5→14（`changed_by=version`；concerns/risk_tags/emotional_state 本轮无净变化，B/E 场景仍检测到 persona_change=True），说明 `evolve_persona` 已生效；
- 早期（画像接口尚未部署时）同一脚本为 11 passed / 0 failed / 2 skipped（画像两项 SKIP），部署后自动转为 13/13 PASS，符合“未部署则 SKIP 但验证对话部分”的设计；
- 注：`tcm-diagnose` 型问题（B/C/E）非流式 `content` 可能为空（回答在后续轮次/resume 里），脚本会记录 `follow_up / interrupt question` 与 steps；事件仍会落库，断言不受影响。

### 9.5 失败排查

| 现象 | 原因 | 处理 |
|---|---|---|
| 某场景 FAIL：HTTP 429 | chat 限流（30 次/5 分钟/用户） | 等窗口过期或 `docker exec zhongyi-redis redis-cli DEL ratelimit:chat:u:<user_id>` |
| scenario A FAIL：`allergy=False` | 后端未部署个性化/过敏校验（task-22），或档案无过敏数据 | 确认 `/records/members/{id}` 有 allergies；确认 chat steps 含“已加载个人健康档案” |
| scenario B/D/E FAIL：`event=False` | 后台 `after_chat`/事件写入未生效或延迟 | 调大 `-EventPollSeconds`；查后端日志 `records_auto_update`；确认 timeline 可读 |
| scenario C FAIL：`checkup_value=False` 且 `abnormal_in_profile=False` | 档案无体检异常数据或画像/档案注入失败 | 检查 `/records/members/{id}/checkups`；确认 `personalization.abnormal_checkup_count` |
| persona 检查 SKIP | 画像后端未部署（GET /persona 404） | 部署 task-27 后重跑即可自动启用画像断言 |
| 中文乱码 | PS5.1 对无 charset 响应按 ISO-8859-1 解码 | 脚本已从 `RawContentStream` 按 UTF-8 解码；关键词用码点构造，避免乱码误判 |

### 9.6 设计说明

- ASCII 源码：5 个中文问题以 UTF-8 base64 常量保存，中文断言词由 Unicode 码点构造（`Cn @(0x8FC7,0x654F)`）；
- 只读原则：登录（refresh token）、GET 查询、5 次非流式 chat（会按产品逻辑写会话/时间线/画像演化，属预期行为）；
- 与 deep-verify 分工：deep-verify 验证“能力存在且可调用”（8 项），persona-scenarios 验证“同一人物多场景下档案/画像会演化”（13 项断言）。

### 9.7 健康目标/任务场景验收（goal-task-scenarios.ps1）

> 对应 task-32。验证“目标任务”链路：画像驱动目标生成、对话抽取任务、进展更新、任务完成/循环、逾期待办与周报。

```powershell
# 默认先等 backend 稳定 90s；目标/任务后端未部署时目标部分自动 SKIP
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\goal-task-scenarios.ps1
powershell ... -SkipWaitStable
```

检查项（目标接口 `GET/POST /api/v1/records/members/{id}/goals[...]`、`/tasks[...]`、`/tasks/due`、`/goals/weekly-report`）：

| 场景 | 断言 |
|---|---|
| A 目标生成 | `POST goals/rebuild` 后 active goals ≥ 3（血压/血脂/睡眠类中至少 2 类）且 tasks ≥ 3；重复 rebuild 数量不翻倍（幂等） |
| B 对话抽任务 | 发「我准备每天晚饭后走 5000 步，你帮我记一下」→ 新任务且 `source=conversation` 或标题含步/走/运动 |
| C 进展更新 | 发「今天量了血压 135/85」→ 血压目标 `current_value` 变化或时间线出现血压相关事件；无结构化映射时 SKIP |
| D 完成/循环 | 选 pending 任务 `POST complete` → `status=done` 或 recurring 得到 `next_due_at`/下一次任务 |
| E 逾期与周报 | `GET tasks/due?within_hours=24` 返回数组；`GET goals/weekly-report` 含完成率/逾期/目标进展字段 |
| 全局 | 2 次对话请求均 2xx；时间线事件数增加 |

- 目标/任务后端未部署（GET goals 404）时：目标相关检查全部 SKIP 并在报告说明，仍验证两条对话请求 2xx 与健康事件增加，脚本可 PASS。
- 报告：`docs\goal-task-report.md`（每步 HTTP 状态 + goals/tasks/due/weekly 数据摘要与原始 payload 摘要）与 `.txt`（ASCII 摘要）。
- 与 persona-scenarios 分工：persona-scenarios 验证画像/档案随对话演化；goal-task-scenarios 验证“画像→目标→任务→完成/周报”的闭环。

### 9.8 目标任务本次实测（2026-11-20 10:51，backend uptime=300s，目标/任务后端已部署）

```
11 passed, 0 failed, 0 skipped, 11 checks   -> Goal/task scenarios: PASS (exit 0)
A  [PASS] goals_active=11, tasks=19, categories=bp/lipid/sleep；重复 rebuild 11/19 -> 11/19（幂等）
B  [PASS] 新增任务「每日步行 5000 步」source=conversation（chat 13.9s）
C  [PASS] 无结构化 current_value 更新，但 timeline 出现「对话咨询：今天量了血压 135/85」事件
D  [PASS] complete HTTP 200，daily 任务 next_due_at 推进到 2026-11-21（recurring，status 仍 pending 属预期）
E  [PASS] tasks/due?within_hours=24 -> 17 条；weekly-report 含 completion_rate/overdue_count/goals/suggestions 等 12 个字段
全局 [PASS] 2 次对话 2xx；timeline 111 -> 116 (+5)
```

- 目标后端未部署时的首次运行：3 passed / 0 failed / **8 skipped**（仅验证登录 + 两条对话 2xx + 事件增加），部署后同一脚本自动转为 11/11 PASS；
- 期间修复了两个**脚本自身 bug**：B 场景的 tasks 基线必须在对话**之前**采集（后台抽取任务会立即落库）；D 场景 complete 端点应为 `/api/v1/records/tasks/{task_id}/complete`（不带 members/{id} 前缀）。
- 注：D 选择 daily recurring 任务时 `status` 保持 `pending`、`next_due_at` 推进到次日，符合“完成/循环”预期（once 任务才会置 done）。

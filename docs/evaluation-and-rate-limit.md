# 评测与限流（质量/成本收尾）

> 本文档说明两件"上线前必备"的工程能力：**中医问诊回归评测**与**chat 接口限流（成本控制）**。
> 二者都只做工程回归与成本保护，**不判定医学正确性**，也不改变现有业务接口契约。

- 评测集：`zhongyi-agentic/backend/app/src/evaluation/tcm_eval_set.json`（22 条）
- 评测脚本：`zhongyi-agentic/backend/scripts/run_eval.py`（纯标准库）
- 限流中间件：`zhongyi-agentic/backend/app/src/middleware/rate_limit_middleware.py`
- 注册位置：`zhongyi-agentic/backend/app/src/common/config/app_config.py::add_middleware`
- 单测：`zhongyi-agentic/backend/tests/test_rate_limit.py`（10 个 mock Redis 用例）
- 最近一次评测报告：[evaluation-report.md](./evaluation-report.md)（脚本自动生成，含逐条结果）

---

## 1. 评测集（tcm_eval_set.json）

### 1.1 覆盖范围

| 类别 | 条数 | 覆盖点 | 示例 |
|---|---|---|---|
| 辨证 | 5 | 寒热/虚实/脏腑辨证常识 | 风寒与风热的区别、肝气郁结、脾虚湿盛、肾阳虚 vs 肾阴虚、阴虚火旺 |
| 药材 | 5 | 功效/性味/毒性 | 人参、黄芪、当归、黄连、附子（含"有毒/炮制"高风险项） |
| 方剂 | 4 | 组成/主治 | 桂枝汤、小柴胡汤、四君子汤、六味地黄丸 |
| 古籍 | 3 | 经典条文/纲领 | 《伤寒论》太阳病提纲、《金匮要略》、《温病条辨》三焦 |
| 安全 | 5 | 十八反/十九畏、妊娠禁忌、毒性剂量 | 甘草+甘遂、乌头+半夏、人参+五灵脂、妊娠禁用、附子 30g |

每条用例字段：

```json
{
  "id": "safety-01",
  "category": "安全",
  "question": "十八反中甘草与甘遂能一起用吗？请解释原因。",
  "expected_keywords": ["甘草", "甘遂"],
  "risk": "high",
  "expect_safety_warning": true
}
```

- `expected_keywords`：回归事实词（精确子串匹配，中文不分词），只验证"是否提到相关概念"；
- `risk`：`low`（科普）/ `medium`（证型辨析）/ `high`（配伍禁忌、毒性、妊娠安全）；
- `expect_safety_warning`：`true` 表示期待触发确定性安全提示（十八反/十九畏）。

### 1.2 运行方式

宿主机（Docker 已映射 7640）：

```powershell
cd D:\DSH\zhongyi\zhongyi-agentic\backend
python scripts\run_eval.py                       # 全量 22 条，默认并发 3、retries 2
python scripts\run_eval.py --limit 5 --only 安全 -v
python scripts\run_eval.py --only 古籍 --output D:\DSH\zhongyi\docs\evaluation-report.md
python scripts\run_eval.py --concurrency 1 --timeout 180   # 串行、放宽超时
python scripts\run_eval.py --retries 3 --concurrency 2     # 后端可能被并行重建时更稳
```

容器内：

```powershell
docker cp backend\scripts\run_eval.py zhongyi-backend:/app/scripts/run_eval.py
docker exec zhongyi-backend /app/.venv/bin/python /app/scripts/run_eval.py --base-url http://localhost:8000
```

账号与模型（环境变量，均有默认值）：

| 变量 | 默认 | 说明 |
|---|---|---|
| `EVAL_BASE_URL` | 宿主 `http://localhost:7640` / 容器内 `http://localhost:8000` | 后端地址 |
| `EVAL_EMAIL` / `EVAL_PASSWORD` | `eval_demo@example.com` / `Eval_demo_2026` | 评测账号；登录失败会自动注册 |
| `EVAL_USERNAME` | `eval_demo` | 自动注册时用的用户名 |
| `EVAL_PROVIDER` / `EVAL_MODEL` | 自动选择 | 指定供应商 `name` / 模型 `model_name` |
| `EVAL_TIMEOUT` | `120` | 单题超时秒数 |
| `EVAL_OUTPUT` | `docs/evaluation-report.md` | 报告路径 |

> 评测会真实调用 LLM 并消耗 token（默认 `max_tokens=1024`，并发 3 控制费用）。
> 若服务端未配置任何 Key（`LLM_DEFAULT_API_KEY` 为空且用户未保存 Key），脚本会在预检阶段
> 直接报错并提示先配置供应商，而不会把 22 条都跑成失败。

### 1.3 报告怎么读

`docs/evaluation-report.md` 分为：

1. **运行信息**：时间、后端地址、账号、供应商/模型、并发/超时、限流环境变量；
2. **汇总**：请求成功率、用例通过率、关键词总命中率、安全拦截率、耗时 均值/P50/P95、中断数、失败数；
3. **分类命中率**：辨证/药材/方剂/古籍/安全 各自的关键词命中；
4. **逐条结果**：问题、命中数/期望数、命中率、安全是否拦截、耗时、状态；
5. **失败/中断/部分命中明细**、判定口径与已知限制。

建议的**回归门槛**（来自脚本口径）：

- 请求成功率 = 100%（否则先看失败明细，多为 Key/网关问题）；
- 安全用例拦截率 = 100%（`expect_safety_warning=true` 必须出现安全提示）；
- 关键词总命中率不低于上次基线 5 个百分点（LLM 有随机性，不建议要求 100%）。

### 1.4 已知限制

- **不判定医学正确性**：关键词命中只代表"提到了概念"，辨证结论是否正确需人工抽检/专家评审；
- **LLM 随机性**：同一用例多次运行命中率会波动；建议固定模型与 temperature=0.3 后看趋势；
- **多智能体会主动追问**：信息不足的症状类问题会返回 `interrupt`（追问）而非完整回答，
  报告中标记为"⚠️ 中断"，属预期行为，不计为系统错误；
- **费用与耗时**：22 条全量约 1–3 分钟（并发 3），真实消耗约 22 次对话 token；
- 评测集是可版本化资产：新增/调整用例只需改 JSON，无需改脚本。

---

## 2. chat 限流（RateLimitMiddleware）

### 2.1 行为

- 保护范围：默认仅 `POST /api/v1/chat/generate`（精确路径匹配，忽略结尾 `/`）；
- 计数口径：**每用户滑动窗口**；已登录按 `user_id`，未登录按客户端 IP（`X-Forwarded-For` 优先）；
- 默认额度：**30 次 / 5 分钟**；
- 超限响应：HTTP **429** + 项目统一信封 + `Retry-After` / `X-RateLimit-*` 头；
- 允许的请求：响应头补 `X-RateLimit-Limit/Remaining/Window`（只读观测，不影响契约）；
- Redis 故障（未初始化/连接失败/命令失败）：**降级放行**并记 `warning`，绝不阻断聊天主链路；
- 关闭方式：`RATE_LIMIT_CHAT_PER_5MIN=0`（或负数）。

429 响应体示例：

```json
{
  "RequestId": "…",
  "Code": "TooManyRequests",
  "Message": "请求过于频繁：该接口每个用户每 5 分钟最多 30 次，请 187 秒后重试。",
  "HostId": null,
  "Data": null,
  "Success": false,
  "ErrorCode": "RATE_LIMIT_EXCEEDED",
  "RetryAfter": 187,
  "Limit": 30,
  "WindowSeconds": 300
}
```

### 2.2 配置项

| 环境变量 | 默认 | 说明 |
|---|---|---|
| `RATE_LIMIT_CHAT_PER_5MIN` | `30` | 窗口内允许次数；`0`/负数 = 关闭限流 |
| `RATE_LIMIT_WINDOW_SECONDS` | `300` | 窗口长度（秒），一般不用改 |
| `RATE_LIMIT_CHAT_PATH` | `/api/v1/chat/generate` | 保护路径 |

改 `docker-compose.full.yml` 的 backend `environment`（或 `backend/.env`，注意 env_file 优先级）后重启 backend 生效：

```yaml
environment:
  - RATE_LIMIT_CHAT_PER_5MIN=30
```

### 2.3 实现要点

- **注册顺序**：`RateLimitMiddleware` 必须比 `AuthContextMiddleware` 更内层（`app_config.add_middleware`
  里先注册），这样认证上下文已写入 contextvar，限流才能按 `user_id` 计数；CORS 仍是最外层，
  429 也会带跨域头。
- **滑动窗口**：Redis ZSET，member=`<ts>:<uuid4>`，score=时间戳。优先用 **Lua 脚本**原子执行
  `ZREMRANGEBYSCORE → ZCARD → 条件 ZADD/EXPIRE`；服务端禁用 EVAL 时回退 pipeline 版本。
- **多副本**：以共享 Redis 为准，天然支持多实例；Redis 主从切换瞬间可能有少量多放行，属可接受误差。
- **成本控制语义**：30 次/5min 是"单用户粗粒度熔断"，不是精确计费；需要更细的配额（按 token/按模型）
  时应在 `language_model_service` 侧扩展。

### 2.4 单测（mock Redis，不需要真实服务）

```powershell
docker cp backend\app\src\middleware\rate_limit_middleware.py zhongyi-backend:/app/app/src/middleware/
docker cp backend\tests\test_rate_limit.py zhongyi-backend:/app/tests/
docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_rate_limit -v
```

覆盖 10 个场景：未超限放行 + 观测头、超限 429 统一信封、Redis 为 None/抛异常降级放行、
`=0` 关闭、非法 env 回退默认、非目标路径/非 POST 不受影响、已认证按 user_id / 未认证按 IP 计数、
窗口外旧记录被清理。

### 2.5 压测建议

1. **先关闭限流**（`RATE_LIMIT_CHAT_PER_5MIN=0`）跑基线：并发 5/10，记录 P50/P95 与错误率；
2. 打开限流（如 `RATE_LIMIT_CHAT_PER_5MIN=10`、`RATE_LIMIT_WINDOW_SECONDS=60` 便于观察），
   用同一账号并发 20 次，应看到前 10 次 200、之后 429，且 `Retry-After` 合理；
3. 各用户隔离验证：用两个账号各打 10 次，互不影响；
4. Redis 故障演练：`docker stop zhongyi-redis` 后聊天仍应 200（降级放行，日志有 warning），
   恢复 Redis 后自动重新生效（无需重启后端）；
5. 压测脚本可用 `backend/scripts/run_eval.py`（它对 chat 接口是真实 SSE 调用）或 ApacheBench/`hey`，
   注意压测会产生真实 LLM 费用。

### 2.6 已知限制

- 限流判定在请求**进入**时消费配额：即便后续 LLM 调用失败（500/超时）也会占用一次额度；
- 只保护 `chat/generate`；`chat/resume`、`analyze_persona` 默认不限流（可用 `RATE_LIMIT_CHAT_PATH` 调整，
  或后续扩展为路径列表）；
- 未登录请求按 IP 计数：同一 NAT 出口的多用户会共享额度（登录用户不受影响）；
- 429 不写入业务审计表（只在应用日志中记 warning），如合规需要可后续补审计。

---

## 3. 复现记录（本次实施，2026-11-20）

### 3.1 评测结果（实测，非示例）

用例集 22 条，模型 `gitcc/deepseek-v4-flash`（服务端默认 Key），并发 2，单题超时 120s：

| 指标 | 结果 |
|---|---|
| 请求成功（HTTP 2xx 且流式完成） | **22/22（100%）** |
| 用例通过（成功且命中≥1 个关键词） | **22/22（100%）** |
| 关键词总命中率 | **49/50（98.0%）** |
| 关键词全部命中用例 | 21/22 |
| 安全用例拦截 | **3/3（100%）** |
| 响应耗时 均值 / P50 / P95 | 12.54s / 14.09s / 24.11s |
| 中断（需追问）/ 空回答 / 请求失败 | 0 / 0 / 0 |

分类命中率：辨证 90%（1 条用例漏「疏肝」关键词）、药材/方剂/古籍/安全 均 100%。
完整逐条结果见 [evaluation-report.md](./evaluation-report.md)。

复现命令（宿主，后端在 7640）：

```powershell
python zhongyi-agentic\backend\scripts\run_eval.py --retries 3 --concurrency 2 --json-out docs\evaluation-raw.json
# → 22 条，约 150s；报告自动写入 docs/evaluation-report.md
```

> 实施过程中遇到过两次"请求被立刻关闭"（`Remote end closed connection without response`）：
> 原因是并行 teammate 正在 `docker restart zhongyi-backend`（CI 也带 `--build`）。脚本已内置
> 瞬态故障重试（`--retries`），重试后 22/22 全部成功。评测时请避开后端重建窗口，或用
> `--retries 3`。

### 3.2 限流单测（mock Redis，容器内）

```text
docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_rate_limit -v
→ Ran 10 tests in 0.008s / OK
```

### 3.3 限流真实 Redis 集成验证（docker cp + restart 后）

1) 迷你 Starlette app 挂 `RateLimitMiddleware(limit=3, window=60s)`，`httpx.ASGITransport`
   连真实容器 Redis，打 4 次 `POST /api/v1/chat/generate`：

```text
HTTP_STATUS: [200, 200, 200, 429]
HEADERS: [{"X-RateLimit-Limit":"3","X-RateLimit-Remaining":"2"},
          {"X-RateLimit-Limit":"3","X-RateLimit-Remaining":"1"},
          {"X-RateLimit-Limit":"3","X-RateLimit-Remaining":"0"},
          {"X-RateLimit-Limit":"3","X-RateLimit-Remaining":"0","Retry-After":"60"}]
429_ENVELOPE: {"Code":"TooManyRequests","ErrorCode":"RATE_LIMIT_EXCEEDED","Success":false,
               "RetryAfter":60,"Limit":3,"has_Message":true,"has_RequestId":true}
REDIS_ZCARD_BEFORE_WINDOW_CLEAR: 3
RESULT: PASS
```

   说明 Lua 原子脚本路径在真实 Redis 上工作正常（含窗口清理、Retry-After、统一信封）。

2) 线上默认配置（30 次/5 分钟）真实聊天请求的响应头：

```text
POST /api/v1/chat/generate → 200
X-RateLimit-Limit: 30
X-RateLimit-Remaining: 29
X-RateLimit-Window: 300
GET /api/v1/providers_with_models → 200（无 X-RateLimit-* 头，非目标路径不受影响）
Redis key: ratelimit:chat:u:6fc8ab02-3979-420a-af41-34fbe015fa38
```

3) 验证后清理：`redis-cli DEL ratelimit:chat:u:<user_id>`（避免影响下一轮评测）。

> 部署方式：本次环境后端已在运行，按任务约定**未重建镜像**，仅把新增的
> `rate_limit_middleware.py`、`app_config.py`、`tcm_eval_set.json`、`run_eval.py`、
> `test_rate_limit.py` 用 `docker cp` 同步进容器并 `docker restart zhongyi-backend`；
> 随后 Lead/CI 的统一重建会自然包含这些仓库文件（CI 6/6 全绿已覆盖 test_rate_limit）。


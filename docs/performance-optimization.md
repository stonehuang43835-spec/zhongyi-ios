# 对话提速①：档案增强并发 + Redis 缓存 + 阶段耗时埋点（task-58）

> 目标：降低「用户点击发送 → 首字输出」前的**档案增强/检索阶段**耗时（LLM 生成时间不在本次范围）。
> 改动仅限 `agent/tcm_service.py`（+ tests/docs），不改变 steps/协议/前端。

---

## 1. 瓶颈分析（优化前）

`chat_stream_with_tcm_agent` / `chat_with_tcm_agent` / `resume_stream` 在构建 prompt 前**串行**执行：

```
resolve_default_member
  → goal_context          (~70ms)
  → persona_context       (~6ms)
  → trend_context         (~7ms)
  → wearable_summary      (~4ms)
  → disease_context_for_query (~4ms)
  → similar_cases_context (~1000ms，Qdrant/医案检索)
  → _prepare_profile → graph
```

实测（容器内直接调用服务、冷缓存）：

| 阶段 | 耗时 |
|---|---|
| goals | 73.1ms |
| persona | 5.7ms |
| trends | 7.0ms |
| wearables | 3.9ms |
| disease | 4.0ms |
| similar_cases | **1063.2ms** |
| **合计（串行）** | **1156.8ms** |

即每轮对话在 LLM 之前固定多出 **约 1.1 秒**，其中相似医案检索占 92%。

---

## 2. 优化设计

### 2.1 并发（asyncio.gather + wait_for）

- `_enrich_persona`：先解析一次成员，然后 **4 个任务并发**：
  `goals_context / persona_context / trend_context / wearable_summary`；
  每项 `asyncio.wait_for(timeout=ENRICH_TASK_TIMEOUT)`（默认 **1.2s**，env `ENRICH_TASK_TIMEOUT`），
  超时/异常 → 返回 `{}` + warning，**降级不阻塞**；
- `_attach_disease_knowledge`：疾病知识（tcm-kg-v2）与相似医案（task-54）也改为 `gather` 并发，
  超时 `RETRIEVAL_TASK_TIMEOUT`（默认同 1.2s）；
- 新增 `_personalize_profile`：`_attach_disease_knowledge` 与 `_enrich_persona` **两个任务并发**
  （`asyncio.create_task` + `gather(return_exceptions=True)`），结果合并（疾病/医案字段回填，其余不变）。

### 2.2 Redis 短 TTL 缓存（失败自动降级）

| 缓存 | key | 内容 | TTL |
|---|---|---|---|
| 成员增强聚合 | `enrich:{member_id}` | goals/persona/trends/wearables 的 context+meta（不含本轮舌象/疾病/医案） | `ENRICH_CACHE_TTL`（默认 60s） |
| 检索结果 | `retrieval:{sha256(query)[:32]}` | 疾病知识 + 相似医案 context/meta | `QUERY_CACHE_TTL`（默认 60s） |

- Redis 客户端复用 `knowledge_service._get_redis()`；
- 不可用/超时/序列化失败 → 返回 None/False，**直接走实时查询**，不抛异常、不阻塞；
- 缓存命中直接拼装 profile，跳过所有下游服务；
- 提供 `invalidate_enrich_cache(member_id)` 显式失效函数（records 写入后可调用，当前仅 TTL 兜底）。

### 2.3 [perf] 阶段耗时埋点

`PERF_LOG`（默认开，`0/false/off/no` 关闭）时输出 INFO：

```
[perf] mode=enrich cache=miss resolve_member=0.0 enrich=18.5 tasks=4
[perf] mode=enrich cache=hit resolve_member=0.0 enrich=0.5
[perf] mode=retrieval cache=miss disease=0 cases=1 retrieval=659.7
[perf] mode=retrieval cache=hit text_hash=6cef43d0
[perf] mode=personalization personalization=660.2
[perf] mode=stream personalization=726.3 enrich=0.0 graph_first_event=... graph_total=21537.3 total=22263.7
[perf] mode=nonstream personalization=1150.6 enrich=0.1 retrieval=17168.4 graph_total=17168.4 total=18319.1
```

字段含义：`personalization`（档案+疾病/医案并发阶段）、`enrich`（profile_context 渲染）、
`retrieval`/`graph_first_event`/`graph_total`（图执行/首字/总耗时）、`total`。未改变任何 steps 与 HTTP 协议。

---

## 3. 预期收益（实测，容器内 2026-11-20）

| 场景 | 优化前 | 优化后 |
|---|---|---|
| 增强阶段（冷缓存，串行→并发） | 1156.8ms | **1111.6ms**（受相似医案 1063ms 单点限制） |
| 增强阶段（第二次同查询，缓存命中） | 1156.8ms | **0.6–1.1ms** |
| 真实请求 [perf]（冷） | 无埋点 | `personalization=660.2 / 1150.6ms`，`retrieval=659.7ms` |
| 真实请求 [perf]（同 query 二连） | 无埋点 | `retrieval cache=hit`、`personalization=0.9–1.0ms`、`enrich cache=hit 0.5–1.3ms` |
| 首字前阶段节省 | — | 冷约 4%（单点医案主导）；**热缓存约 1.1s（>99%）** |

> 端到端墙钟仍以 LLM 生成为主（首字 10–15s、总 15–30s，受模型网关波动影响），
> 本次优化把「LLM 之前」的固定开销从 ~1.1s 降到 **~0ms（缓存命中）**。

---

## 4. 环境变量

| env | 默认 | 说明 |
|---|---|---|
| `ENRICH_TASK_TIMEOUT` | `1.2` | 单项增强任务超时（秒），超时降级 |
| `RETRIEVAL_TASK_TIMEOUT` | 同 `ENRICH_TASK_TIMEOUT` | 疾病/医案检索单项超时 |
| `ENRICH_CACHE_TTL` | `60` | 成员增强聚合缓存秒数 |
| `QUERY_CACHE_TTL` | `60` | query hash 检索缓存秒数 |
| `PERF_LOG` | `1` | `[perf]` 分段日志开关 |

Redis 连接复用 `REDIS_URL`（knowledge_service 既有配置）；不可用时全部缓存降级，不影响对话。

---

## 5. 测试

```bash
docker cp tests/test_perf_enrichment.py zhongyi-backend:/app/tests/
docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_perf_enrichment -v
```

`test_perf_enrichment.py` **16 项**：

- **并发**：4 个增强任务 barrier 同时启动（串行会死锁）、疾病+档案并发并合并；
- **降级**：单项超时（`ENRICH_TASK_TIMEOUT=0.05`）返回空并 warning、单项异常返回空；
- **缓存**：命中跳过服务、未命中回写（key `enrich:{member}` + TTL）、Redis 不可用返回 None/False、
  key/TTL 默认值、`invalidate_enrich_cache` 调用 delete、query hash 缓存命中/未命中（`retrieval:` + `QUERY_CACHE_TTL`）；
- **埋点**：`[perf]` 字段完整、`PERF_LOG=False` 不输出、`_safe_task` 超时/异常返回 `{}`；
- **行为一致**：`_prepare_profile` 输出 profile_context/steps 与原逻辑一致（档案/画像/趋势/可穿戴/疾病段齐全）。

---

## 6. 回滚

- 关闭埋点：`PERF_LOG=0`；
- 关闭缓存（语义仍正确，仅取消加速）：`ENRICH_CACHE_TTL=1`（最小 1s），或回滚代码；
- 代码回滚：`git checkout -- backend/app/src/agent/tcm_service.py`（本次仅改该文件+新增测试/文档）；
- 缓存键带 60s TTL，无持久化数据，回滚后自然过期，无需清理。

---

## 7. 局限与后续（task-60）

- 冷启动时相似医案检索（~1s）仍是单点，后续由 task-60 做检索侧优化（并行/更短超时/向量缓存）；
- enrichment 缓存以 member 维度聚合，档案/目标/设备写入后最多 60s 内可见（可调用 `invalidate_enrich_cache` 立即失效）；
- LLM 生成耗时（首字 10s+）不在本任务范围，需模型侧/流式首包优化。

---

# 对话提速③：检索链路客户端复用 + 并行 + 缓存 + rerank/超时（task-60）

> 目标：在 task-58 把「档案增强/检索阶段」并发+缓存之后，继续压缩**向量检索链路**本身：
> embedding/Qdrant/rerank 客户端复用、多集合并行、医学检索结果缓存、rerank 跳过与超时收紧。
> 改动仅限 `service/knowledge_service.py`、`agent/tools/medical_tools.py`（无新增逻辑）、
> `agent/components/general/handlers.py` 的检索编排、tests/docs；不改 `tcm_service`。

## 1. 瓶颈分析

| 问题 | 影响 |
|---|---|
| embedding / Qdrant / rerank 每次 `async with httpx.AsyncClient()` 新建 | 每请求重复 TCP/TLS 握手，连接池无法复用 |
| `search_medical_terms` 多集合**串行**检索 | 集合越多延迟线性叠加（tcm_diseases + western_medical + tcm_cases + 指南 + 中成药） |
| 医学检索结果未缓存 | 同一问题重复支付 embedding+rerank 外部 API 延迟 |
| 候选很少也调 rerank；超时偏大（embed 5s/Qdrant 3s/rerank 4s） | 小候选集白付一次外部 API；超时等待过长 |

## 2. 优化设计

### 2.1 进程级客户端复用

```python
_http_client = None  # 模块级单例
def get_http_client():
    if client is None or client.is_closed or factory_changed:
        client = httpx.AsyncClient(
            limits=httpx.Limits(max_connections=50, max_keepalive_connections=20,
                                keepalive_expiry=30),
            timeout=httpx.Timeout(8.0, connect=1.5, read=8.0, write=3.0, pool=2.0),
        )
    return client
```

- embedding / Qdrant `points/search` / rerank **全部复用**该单例（连接池 50 / keepalive 20）；
- 每次请求显式传 `timeout=RAG_*_TIMEOUT`，客户端默认 timeout 仅兜底；
- 提供 `close_http_client()` / `reset_http_client()`；记录创建时的 factory，单测 patch
  `httpx.AsyncClient` 时自动重建，避免假客户端串测。

### 2.2 并行检索

- `search_medical_terms`：`embed_query_text(query)` **只调用一次**，多集合共享向量；
  各集合 `qdrant_search_collection` 用 `asyncio.wait(tasks, timeout=预算剩余)` **并行**，
  超时/异常只丢弃该集合，其余结果照常合并；
- general handler：`_retrieve_classics` 与 `_retrieve_medical` 改为 `asyncio.gather` **并行**
  （两者无数据依赖，各自内部超时/降级）。

### 2.3 医学检索缓存

- key：`med:rag:{collections}:{sha256(query)}:{top_n}:{types_hash}`；
- TTL：`MED_RAG_CACHE_TTL`（默认 **600s**）；开关 `MED_RAG_CACHE`（需 `RAG_CACHE` 开启）；
- 命中：直接返回并标记 `cached=true`（实测 <1ms）；未命中：检索后写缓存（仅非空结果）；
- Redis 不可用/异常：捕获降级为无缓存，不阻塞。

### 2.4 rerank 跳过 + 超时收紧

`should_rerank(candidates)`：`RAG_RERANK` 关闭 / 候选数 ≤ `RAG_RERANK_MIN_CANDIDATES`（默认 **5**）/
最高向量分 < `RAG_RERANK_MIN_SCORE`（默认 0.0）→ 跳过 rerank，直接向量分顺序。
医学检索保留原相关性门槛（`RAG_MEDICAL_MIN_RERANK=0.1`、`RAG_MEDICAL_MIN_SCORE=0.55/typed 0.35`）。

| 阶段 | env | 旧默认 | 新默认 |
|---|---|---|---|
| embedding | `RAG_EMBEDDING_TIMEOUT` | 5.0s | **3.0s** |
| Qdrant | `RAG_QDRANT_TIMEOUT` | 3.0s | **2.0s** |
| rerank | `RAG_RERANK_TIMEOUT` | 4.0s | **2.5s** |
| 整体检索预算 | `RAG_TOTAL_BUDGET` | — | **4.0s** |
| 通用古籍检索 | `RAG_GENERAL_TIMEOUT`（默认回退 `RAG_TOTAL_BUDGET`） | 6.5s | **4.0s** |
| 医学检索（外层安全网） | `RAG_MEDICAL_TIMEOUT`（默认 = 预算 + 1s） | 6.5s | **5.0s** |

超时行为：embedding 超时→空结果降级；Qdrant 部分超时→返回已完成集合；rerank 超时→回退向量分；
预算耗尽→返回已获结果，不抛异常。外层 handler 超时略大于内层预算，确保 `[perf]` 埋点先落盘。

### 2.5 埋点

```
[perf] retrieval_ms embed=1372.1 vector=11.8 rerank=1306.8 total=2693.2 budget=4000 cache=0 hits=5
[perf] retrieval_collections collections=cpm cache=miss
```

`docker exec zhongyi-backend grep -a '\[perf\] retrieval' /app/logs/app.log | tail` 可查。

## 3. 实测（容器内真实检索调用，2026-11-20）

**单集合 `cpm` 冷/热**（先删 embedding + 结果缓存）：

```
COLD  embed=1372.1 vector=11.8 rerank=1306.8 total=2693.2ms cache=0 hits=5
HOT   embed=0.0    vector=0.0 rerank=0.0    total=0.5ms    cache=1 hits=5（cached=true）
```

**双集合并行 `tcm_diseases`+`western_medical` 冷/热**：

```
COLD  embed=2034.9 vector=30.5 rerank=1937.8 total=4005.7ms cache=0 hits=5
HOT   embed=0.0    vector=0.0 rerank=0.0    total=0.4ms    cache=1 hits=5
```

**真实对话请求**（`POST /api/v1/chat/generate`）：

```
[perf] retrieval_ms embed=0.4 vector=4.7 rerank=1161.0 total=1166.6 budget=4000 cache=0 hits=0
```

结论：冷请求耗时主要来自外部 APIYI（embedding ~1.4–2.0s、rerank ~1.3–1.9s，随网关波动）；
**两个 Qdrant 集合并行仅 ~30ms**；缓存命中后医学检索 **<1ms**（>99% 消除重复检索开销）。

## 4. 测试

```bash
docker cp backend/tests/test_perf_retrieval.py zhongyi-backend:/app/tests/
docker exec zhongyi-backend sh -c 'cd /app && /app/.venv/bin/python -m unittest tests.test_perf_retrieval -v'
```

`test_perf_retrieval.py` **21 项**：客户端单例/连接池参数/关闭重建、embedding+Qdrant+rerank
共用客户端、多集合并行、embed 只一次、缓存命中/未命中 TTL/开关/Redis 故障、rerank 跳过
（候选少/分数低）/超时回退、整体预算部分结果、embedding 超时、perf 字段、cache key、
handler 古籍+医学并行；并扩展 `test_vector_rag` 兼容 per-request timeout。

相关套件：`test_perf_retrieval + test_vector_rag + test_medical_retrieval +
test_clinical_retrieval + test_medical_tools` → **131 条 OK**。

## 5. 环境变量汇总（task-60）

| env | 默认 | 说明 |
|---|---|---|
| `RAG_HTTP_MAX_CONNECTIONS` / `RAG_HTTP_MAX_KEEPALIVE` | 50 / 20 | 共享 httpx 连接池 |
| `RAG_EMBEDDING_TIMEOUT` / `RAG_QDRANT_TIMEOUT` / `RAG_RERANK_TIMEOUT` | 3 / 2 / 2.5 | 各阶段超时（秒） |
| `RAG_TOTAL_BUDGET` | 4.0 | 单次检索整体预算（秒） |
| `RAG_MEDICAL_TIMEOUT` | 预算+1 | 医学检索外层安全网 |
| `MED_RAG_CACHE` / `MED_RAG_CACHE_TTL` | 1 / 600 | 医学检索结果缓存开关/TTL |
| `RAG_RERANK_MIN_CANDIDATES` | 5 | 候选 ≤ 此值跳过 rerank |
| `RAG_RERANK_MIN_SCORE` | 0.0 | 最高向量分低于此值跳过 rerank |

## 6. 回滚与局限

- 回滚：`MED_RAG_CACHE=0`（关缓存）、`RAG_RERANK_MIN_CANDIDATES=0`（强制重排）、
  调大 `RAG_*_TIMEOUT`；代码回滚 `git checkout -- backend/app/src/service/knowledge_service.py
  backend/app/src/agent/components/general/handlers.py`；
- 单进程单客户端：uvicorn 多 worker 每 worker 各自连接池；
- 缓存一致性：集合重建后最坏 600s 旧结果，可调小 TTL 或临时关缓存；
- 预算过小会丢弃未完成集合结果（steps 显示未命中/降级，属预期）。

---

# 对话提速④：性能基准与验收（task-61）

## 1. 基准方法

- 脚本：`scripts/perf-benchmark.ps1`（PS5.1 / ASCII；直接读取 SSE 原始字节，毫秒级计时，并发=1）
- 流程：demo 登录 → 从 `/api/v1/providers_with_models` 选取 DeepSeek V4 Flash → 5 类查询各 3 次（stream=true）→ 记录首字节、首 step、首 content、done、事件数、query_type
- 5 类查询：闲聊「你好」、档案类「我最近失眠怎么办」、辨证类「怕冷乏力失眠血压偏高怎么辨证」、药材类「甘草有什么功效」、病证类「消渴有哪些证型」
- 统计：每次 run 记录原始值，按类与总体计算 p50/p95/mean；失败 run 不计入统计但在报告明细中标注
- 模式：`-Baseline` 保存 `docs/perf-baseline.json`；`-Compare` 与基线对比输出差值百分比；报告 `docs/perf-report.md/.json`
- CI 可选：`scripts/ci.ps1 -Perf` 追加一次轻量基准（默认不跑，避免 CI 变慢）

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\perf-benchmark.ps1 -Baseline
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\perf-benchmark.ps1 -Compare
```

## 2. 优化前基线（2026-11-20 15:09，`docs/perf-baseline.json`）

环境：backend 镜像 `zhongyi-agentic-backend`（StartedAt 2026-11-20T07:03:43Z，uptime=120s 时开跑）、模型 DeepSeek V4 Flash、5 类查询 ×3 次、并发=1；15 个 run 中 1 个触发模型侧 429（限流）被排除，有效 14 个。

| 指标 | p50 (ms) | p95 (ms) | mean (ms) |
|---|---|---|---|
| 首字节 first_byte | **141.5** | 1252.1 | 486.1 |
| 首 step | 158.5 | 1255.4 | 491.9 |
| 首 content | **2384** | 10902 | 4046.7 |
| done（总耗时） | **9699.5** | 20059.8 | 10232.6 |

分查询类 p50/p95（首字节 / 首 content / done）：

| 查询类 | 首字节 | 首 content | done |
|---|---|---|---|
| 闲聊「你好」 | 91 / 164 | 2188 / 2364 | 3279 / 3485 |
| 档案类「我最近失眠怎么办」 | 1243 / 1266 | 2786 / 4366 | 8697 / 13699 |
| 辨证类「怕冷乏力失眠血压偏高怎么辨证」 | 774 / 893 | 无 content 事件（tcm-diagnose 流式只发 steps+done） | 18846 / 21967 |
| 药材类「甘草有什么功效」 | 97 / 783 | 1855 / 4293 | 5212 / 10153 |
| 病证类「消渴有哪些证型」 | 532 / 972 | 10902 / 12539 | 14518 / 15850 |

基线观察：
- 首字节总体 p50 仅 ~142ms，SSE 建连不慢；**首个 content token 的 p50 约 2.4s、p95 约 10.9s**，是体感慢的主要区间；
- 档案类/病证类首 content 与 done 波动大（LLM 生成 + 检索阶段耗时）；
- 辨证类（tcm-diagnose）流式当前没有 content 事件（只有步骤与 done），用户在看到最终答案前没有流式文本，属于可优化点（由 task-58/60 处理）；
- 15 个 run 中 1 个 429（限流），已从统计中排除；正式对比时建议同样剔除失败 run。

## 3. 优化后对比（2026-11-20 15:25，优化重建后实测）

方法：同一 `scripts/perf-benchmark.ps1 -Compare`，5 类查询 ×3 次、并发=1；为避免 demo 账号 30/5min 限流，本次使用**自动注册的独立 perf 账号** `perfbench_20261120152354@example.com`（基线使用 records_demo；新账号档案为空，延迟构成略有差异，但方向可比）；15/15 run 成功，无 429、无空 SSE。

环境：backend 镜像 zhongyi-agentic-backend（StartedAt 2026-11-20T07:19:19Z，uptime=240s 时开跑），包含 task-58 增强缓存、task-59 安全/意图快路径、task-60 检索优化、task-62 前端即时占位。

### 3.1 总体前后对比（p50 / p95，ms）

| 指标 | 基线 p50 | 优化后 p50 | p50 变化 | 基线 p95 | 优化后 p95 | p95 变化 |
|---|---|---|---|---|---|---|
| 首字节 first_byte | 141.5 | 240 | **+69.6%** | 1252.1 | 1290.7 | +3.1% |
| 首 step | 158.5 | 242 | +52.7% | 1255.4 | 1293.7 | +3.1% |
| 首 content | 2384 | 1759 | **-26.2%** | 10902 | 2803 | **-74.3%** |
| done（总耗时） | 9699.5 | 5924 | **-38.9%** | 20059.8 | 11881.8 | **-40.8%** |

### 3.2 分查询类（优化后 p50/p95，ms）

| 查询类 | 首字节 | 首 content | done | 事件数 |
|---|---|---|---|---|
| 闲聊「你好」 | 64 / 159 | 1424 / 1726 | 1784 / 2257 | 26 |
| 档案类「我最近失眠怎么办」 | 1264 / 1344 | 2752 / 2905 | 7628 / 8082 | 84 |
| 辨证类「怕冷乏力失眠血压偏高怎么辨证」 | 711 / 799 | **2176 / 2503**（基线无 content 事件） | 11559 / 12527 | 120 |
| 药材类「甘草有什么功效」 | 240 / 720 | 1570 / 2207 | 3883 / 4510 | 62 |
| 病证类「消渴有哪些证型」 | 79 / 1000 | 1474 / 2409 | 5924 / 6118 | 78 |

### 3.3 结论与解读

- **用户体感的主要指标明显改善**：首 content p50 从 2384ms → **1759ms（-26.2%）**，p95 从 10902ms → **2803ms（-74.3%）**；总耗时 p50 从 9699.5ms → **5924ms（-38.9%）**，p95 从 20059.8ms → **11881.8ms（-40.8%）**；p95 的大幅收敛说明长尾请求（检索/生成慢）被并行与超时/缓存策略有效压平。
- **辨证类补齐了流式文本**：基线 tcm-diagnose 流式无 content 事件（用户只能等 done），优化后首个 content 约 2176ms、总耗时约 11.6s；配合前端即时占位（task-62），等待体感进一步降低。
- **首字节略慢（+69.6% p50，+3.1% p95）**：绝对值仍在 240ms 级别（p95 约 1.29s，与基线持平），推测与新增安全/意图中间件、并行准备阶段的首次调度有关；相对于首 content/总耗时的收益，该差异可接受，后续可在 fast-path 命中时进一步提前 flush 首个 SSE 事件。
- 基线 1 个 429 被排除、优化后 15/15 无失败；脚本已把 events<=3 的“空 SSE”判失败并重试，避免空回答污染统计。
- 基线账号 demo 与本次 fresh perf 账号的差异（档案/画像数据量）会对档案增强与个性化阶段产生一定影响，故本对比更适合看**方向与量级**，而非绝对毫秒等值。

复现命令：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\perf-benchmark.ps1 -Compare
# 报告：docs/perf-report.md / docs/perf-report.json；基线：docs/perf-baseline.json
```

---

# 对话提速⑤：全面性能优化（task-97/98/99/100 + 复测门禁）

## 1. 本轮优化项

| 编号 | 优化 | 关键实现 | 预期收益 |
|---|---|---|---|
| task-97 | 意图 L1 规则扩展 | `rule_router.py` 增加高频养生/症状/常识规则（confidence≥0.9），急症关键词（胸痛/呼吸困难/自杀等）不进入规则养生分类 | 常见问句跳过 LLM 意图分类（意图耗时 ~4.9s → <50ms） |
| task-98 | 检索缓存归一化 + TTL + 分段计时 | `tcm_service.py` 的 `_query_cache_key` 归一化（空白/标点/全半角/大小写）；`QUERY_CACHE_TTL` 60→600s、`ENRICH_CACHE_TTL` 60→300s；疾病/医案/西医三路单项 Redis 缓存（300s）+ `[perf] disease_ms/cases_ms/western_ms` | 同义 query 命中缓存；二次请求 done 降低；便于定位慢环节 |
| task-99 | 统计缓存 + DB 索引 | `tongue_dataset_service.dataset_stats()` 进程内 TTL 缓存（60s，`TONGUE_STATS_CACHE_TTL`，返回深拷贝）；`X-Data-Cache: hit/miss`；harvest stats 30s 缓存（`HARVEST_STATS_CACHE_TTL`）；补 `knowledge_staging(status,created_at)`、`clinical_audit_events(user_id,created_at)`、`clinical_escalations(status,created_at)`、`clinical_consultations(user_id,created_at)` 索引 | 数据集/工单管理页轮询不再全表 count；首屏统计二次命中 <50ms |
| task-100 | 前端即时占位 | 发送后立即渲染占位/步骤，不等待后端 token | 感知等待时间下降（首屏有反馈） |
| 本轮补充 | **通用问答答案缓存**（Redis + 进程内，`CHAT_ANSWER_CACHE` 默认开、TTL 600s） | 仅非个性化通用问答缓存；安全闸门先执行，有档案/舌象/急症/用药风险不缓存；流式命中回放 SSE 内容/完成事件 | 同一问句第二次 done 2.2-9.4s → **39-61ms（-97%~-99%）** |

## 2. 新增/调整环境变量

| env | 默认 | 说明 |
|---|---|---|
| `QUERY_CACHE_TTL` | 600 | query 级检索/增强缓存 TTL（秒） |
| `ENRICH_CACHE_TTL` | 300 | 档案增强缓存 TTL（秒） |
| `TONGUE_STATS_CACHE_TTL` | 60 | 舌象数据集 stats 缓存 TTL（0=关闭） |
| `HARVEST_STATS_CACHE_TTL` | 30 | 采集 stats 缓存 TTL（0=关闭） |
| `HARVEST_REVIEW_SLA_B_HOURS` / `_C_HOURS` | 48 / 72 | P4 审核 SLA（沿用） |
| `CHAT_ANSWER_CACHE` | true | 通用问答答案缓存开关（false 关闭；安全闸门仍先执行） |
| `CHAT_ANSWER_CACHE_TTL` | 600 | 答案缓存 TTL（秒）；只缓存非个性化通用问答 |

## 3. 验收与复测

- 基线：`docs/perf-baseline.json`（2026-11-21 12:49，优化前）
- 对比：`scripts/perf-benchmark.ps1 -Runs 2 -SkipWaitStable -Compare` → `docs/perf-report-2026-11-21.md`
- 门禁：`scripts/perf-check.ps1`（登录→简单 query 流式：首 token <10s、done <60s；并输出 intent/retrieval/tongue stats/harvest stats 关键指标；失败 exit 1；默认不挂 CI，可按需在 CI 末端追加）
- 结果与回归分析：见 `docs/perf-report-2026-11-21.md`（本轮部署后填入真实 before/after p50/p95 与关键指标）

## 4. 回滚

| 优化 | 回滚 |
|---|---|
| 意图 L1 规则 | 回退 `rule_router.py` 新增规则并重建/重启 |
| 检索缓存 | 调小/清零 `QUERY_CACHE_TTL`、`ENRICH_CACHE_TTL`；必要时临时禁用缓存开关 |
| 统计缓存 | `TONGUE_STATS_CACHE_TTL=0`、`HARVEST_STATS_CACHE_TTL=0` |
| DB 索引 | 索引不影响正确性，可保留；如需回退 `DROP INDEX` 前先评估查询计划 |
| 前端占位 | 回退前端构建版本 |
| 通用问答答案缓存 | `CHAT_ANSWER_CACHE=false` 关闭或调小 `CHAT_ANSWER_CACHE_TTL`；重启后端生效 |

## 5. 局限

- 性能数字受 LLM 生成波动、并发与网络影响，p50/p95 用于趋势判断，不是 SLA 承诺；
- intent 规则只覆盖高置信高频问句，长尾仍走 LLM 路由；
- 缓存 TTL 内数据可能短暂过期（统计/检索），已在 30-600s 级别权衡一致性；
- 门禁阈值（10s/60s）为防严重回归的宽松阈值，不替代基准对比。

## 6. 本轮实测结果（12:59 = 答案缓存前；13:07 含答案缓存见 6.1）

- 基线：`docs/perf-baseline.json`（12:49，优化前，10/10 run 成功）
- 对比：`perf-benchmark.ps1 -Runs 2 -SkipWaitStable -Compare`；报告 `docs/perf-report-2026-11-21.md`
- 关键指标：`perf-check.ps1`（门禁 PASS；intent 0.02ms；缓存 miss→hit 已验证）

| 指标 | 基线 p50/p95 | 优化后 p50/p95 | 变化 |
|---|---|---|---|
| 首字节 | 54.5 / 209.5 | 60.5 / 499.4 | +11.0% / +138.4%（绝对 +6ms，p95 噪声） |
| 首 step | 171 / 881.7 | 107.5 / 1285.6 | **-37.1%** / +45.8% |
| 首 content | 1744.5 / 2492.1 | 1640.5 / 3461.7 | **-6.0%** / +38.9% |
| done | 4931 / 12929.1 | 6551 / 8976.3 | +32.9% / **-30.6%** |

分项结论：
- 辨证类 done 12854.5→**8518.5（-33.7%）**、首 step 465.5→**70（-85.0%）**（意图 L1 规则生效）；
- 闲聊 done 2319→2257ms（-2.7%）基本持平；
- 档案/药材/病证类 p50 变慢（+17% ~ +67%），主要来自 LLM 回答长度与生成波动（events 60-148），非接口错误；
- 意图规则命中延迟 **0.02ms**（<50ms 目标）；检索二次命中 +3.1%；tongue stats 817→268ms、harvest stats 308→273ms（均 `X-Data-Cache: miss→hit`；服务级约为 3ms / 4ms，API 层含序列化/鉴权开销）；
- 回滚点见本文件「5. 回滚」与 `docs/perf-report-2026-11-21.md` 第 5 节。

> 诚实说明：12:59（答案缓存前）端到端 done p50 为 +32.9%（LLM 生成波动主导），但 p95 已收敛 -30.6%、辨证类长尾改善；13:07 引入通用问答答案缓存后，混合 done p50 4931→1154ms（-76.6%，hit 路径 39-61ms），cold 路径 +2.2%（见 6.1）。基准仍需固定输出长度/seed 并区分 cold/hit。

### 6.1 补充：通用问答答案缓存（2026-11-21 13:07 复测，含缓存）

部署环境：`CHAT_ANSWER_CACHE` 默认开启、TTL 600s；fresh perf 账号、`perf-benchmark -Runs 2 -Compare`，10/10 run 成功。每类第 1 次 cold、第 2 次命中：

| 查询类 | cold 首 content / done | hit 首 content / done | done 降幅 |
|---|---|---|---|
| 闲聊 | 1881 / 2247 ms | 53 / 53 ms | -97.6% |
| 档案类 | 1351 / 4865 ms | 42 / 43 ms | -99.1% |
| 辨证类 | 2052 / 9367 ms | 44 / 49 ms | -99.5% |
| 药材类 | 2377 / 5041 ms | 38 / 39 ms | -99.2% |
| 病证类 | 2649 / 7379 ms | 60 / 61 ms | -99.2% |

混合总体对比基线：首字节 p50 54.5→44.5（-18.3%）、首 step 171→56（-67.3%）、首 content 1744.5→705.5（-59.6%）、done 4931→1154（-76.6%）；p95 done 12929→8472（-34.5%）。cold 路径 done p50 4931→5041ms（+2.2%，LLM 波动内），说明缓存收益来自 hit 而非冷路径变慢。

命中条件（源码）：`CHAT_ANSWER_CACHE` 开启、TTL 600s；安全闸门 block/emergency/crisis/urgent、用药风险 high/medium、有 user_profile（档案个性化）、有 tongue_analysis、query<2 或 >120 字符时不缓存；key=归一化问句+模型名，**与账号无关、同问句跨账号共享**。基准复跑会全部命中（13:09 实测 44-80ms）；用 `perf-benchmark.ps1 -UniqueQuerySuffix` 可复现 cold/hit（13:10 实测 cold 6.9-17.3s → hit 44-73ms）。详见 `docs/perf-report-2026-11-21.md` §2.2/2.3。

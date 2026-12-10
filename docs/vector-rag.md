# 古籍向量 RAG（Vector RAG）—— Qdrant `tcm_classics` 接入知识检索链路

> **2026-12-04 更新**：检索内核已升级为 KB v2（本地 SQLite FTS5 + 实体卡 + RRF + 引用校验），
> 见 [`docs/kb-v2-2026-12-04.md`](kb-v2-2026-12-04.md)。本文保留为旧链路的原理与回退说明；
> 下文“5034 点”等数字是 2026-11 的历史值，当前索引以 `/api/v1/knowledge/health` 为准。

> 目标：让已经建好的 Qdrant 古籍向量集合 `tcm_classics`（5034 点 / 1024 维 bge-m3 / Cosine）
> 真正参与「灵动康养云」的问诊对话与知识查询，实现 **向量语义优先 + 关键词兜底** 的混合检索。
>
> 本次改动只做「接线」：不重建镜像、不改数据库 schema、不改前端与 docker-compose，
> 向量检索失败必须**自动降级为原有的 PostgreSQL ILIKE 检索**，绝不打断对话主链路。

---

## 1. 一句话结论

| 问题 | 结论 |
|---|---|
| 古籍数据在哪 | PostgreSQL `classic_texts`（5034 行）是唯一事实源；Qdrant `tcm_classics` 是它的向量副本 |
| 向量怎么来 | 宿主机/容器内均可直达的 APIYI `POST https://api.apiyi.com/v1/embeddings`，`model=bge-m3`，1024 维 |
| 检索怎么走 | 多查询召回（原句 + 实体变体）→ Qdrant TopK=20 → **bge-reranker-v2-m3 重排** → TopN；再与 PostgreSQL ILIKE 结果去重合并；任一步失败自动降级 |
| 谁在用 | ① `handle_herb_query` / `handle_prescription_query` 的「古籍条文补充」（`classics_mode="hybrid"`）；② 通用对话 `respond_to_general_query`（tcm-chat 也能引用原文） |
| 缓存 | Redis：query embedding 7 天、检索结果 10 分钟（`RAG_CACHE`，不可用自动跳过；命中条目标 `cached=true`） |
| 失败会怎样 | embedding / Qdrant / rerank / Redis 任一超时或报错 → 逐级降级（rerank 回落向量分、多查询回落原句、缓存跳过），接口/对话不报 500 |
| 最慢多久 | embedding 5s、Qdrant 3s、rerank 4s、多查询整体 5s，均为独立短超时；通用对话整体预算 6.5s（`RAG_GENERAL_TIMEOUT`）；实测冷检索 ≈3.2s，缓存命中 ≈1ms |
| 如何回退 | `RAG_RERANK=0` / `RAG_MULTIQUERY=0` / `RAG_CACHE=0` 分别关闭增强；调用方传 `mode="keyword"` 完全恢复旧行为（零网络依赖） |

---

## 2. 数据链路

```
用户问题（自然语言）
  ├─ handlers: handle_herb_query / handle_prescription_query
  │    └─ knowledge_service.search_for_herb / search_for_prescription
  │         └─ search_related_classics(query, mode="hybrid")
  │              └─ search_classics_semantic(query, limit, multiquery)
  │                   ├─ ① 结果缓存（Redis，TTL 10min，命中则 cached=true 直接返回）
  │                   ├─ ② 多查询：原句 + 实体变体（书名/药材/方剂/证型）
  │                   │     └─ 并行 embed_query_text()（每条形如 query embedding 缓存，TTL 7d）
  │                   │        └─ qdrant_search_classics(topK=20)（Cosine）
  │                   ├─ ③ 按 classic_id 去重合并（保留更高向量分）
  │                   ├─ ④ rerank：POST {OPENAI_BASE_URL}/rerank
  │                   │        model=bge-reranker-v2-m3, topK 20 → topN(默认5)
  │                   │        失败/超时/关闭 → 回退纯向量分
  │                   └─ ⑤ 返回条目带 score/rerank_score/rerank_model/cached
  │         └─ 古籍条文拼入 LLM 上下文 → 回答引用原文；steps 标注「Qdrant 向量检索」+「重排: bge-reranker-v2-m3（命中 N）」
  │
  └─ respond_to_general_query（tcm-chat 通用对话，2026-11 收尾接入）
       ├─ 领域门控（中医/古籍词表；闲聊跳过，不注入无关条文）
       ├─ search_related_classics(query, mode="hybrid", multiquery=False) ≤5 条、单条截断 300 字
       ├─ 整体 asyncio.wait_for 预算 6.5s（RAG_GENERAL_TIMEOUT），超时/异常降级
       ├─ 命中条文拼入 system prompt（要求引用原文并注明书名）
       └─ steps: 「古籍向量检索: 命中 N 条（来源: Qdrant 向量检索；重排: bge-reranker-v2-m3（命中 N））」
```

对话主链路里，古籍补充最多 5 条（见 §4.3、§4.4），失败全部降级，不阻塞问诊。
通用对话对首字延迟更敏感，因此**只查原句、不叠加多查询**（`multiquery=False`），rerank 保留；
herb/prescription 与只读 API 默认享受多查询召回。

---

## 3. Qdrant 集合 schema 与重建向量

### 3.1 集合信息（实测）

```bash
# 宿主
curl -s http://localhost:7645/collections/tcm_classics
# 容器内
docker exec zhongyi-backend curl -s http://qdrant:6333/collections/tcm_classics
```

| 项 | 值 |
|---|---|
| 集合名 | `tcm_classics`（可用 `QDRANT_CLASSICS_COLLECTION` 覆盖） |
| 向量维度 / 距离 | `1024` / `Cosine` |
| 点数 | 5034（与 PostgreSQL `classic_texts` 行数一致） |
| point id | `uuid5(namespace, "lingyi://classic/<classic_texts.id>")`，**幂等**，重复导入不会产生重复点 |
| payload 字段 | `classic_id`、`title`、`chapter`、`section`、`article_number`、`content`、`source_url` |
| payload 索引 | `title` / `chapter`（keyword） |

检索返回被规整成与 PG 行一致的字段（便于 handlers 复用）：

```python
{
  "id": "<classic_texts.id>",      # 来自 payload.classic_id
  "title": "伤寒论",
  "chapter": "辨太阳病脉证并治法上",
  "article_number": "1",
  "content": "太阳之为病，脉浮，头项强痛而恶寒。",
  "translation": None,              # 向量集合不存释义，保持字段一致
  "score": 0.8645,                  # Qdrant 相似度
  "source_table": "qdrant.tcm_classics",   # 上层据此标注“向量来源”
}
```

### 3.2 重建向量（已有脚本，无需新写）

脚本：`backend/scripts/import_classics_vectors.py`（幂等 upsert，`--recreate` 可全量重建）。

**容器内执行（推荐；能直达 `qdrant:6333` 与 `api.apiyi.com`）：**

```bash
# 1) 把脚本送进容器（镜像里不一定带 scripts/，按需 docker cp）
docker cp zhongyi-agentic/backend/scripts/import_classics_vectors.py \
  zhongyi-backend:/tmp/import_classics_vectors.py

# 2) 全量重建（先删集合再建；会消耗 APIYI embedding 额度）
docker exec zhongyi-backend /app/.venv/bin/python /tmp/import_classics_vectors.py \
  --pg-dsn postgresql://zhongyi:zhongyi_2026@postgres:5432/zhongyi_db \
  --recreate

# 3) 增量补齐（断点续跑，只处理集合里没有的 classic_texts.id）
docker exec zhongyi-backend /app/.venv/bin/python /tmp/import_classics_vectors.py \
  --pg-dsn postgresql://zhongyi:zhongyi_2026@postgres:5432/zhongyi_db \
  --skip-existing

# 4) 导入后自测一条语义检索（打印 TopK 分值与条文）
docker exec zhongyi-backend /app/.venv/bin/python /tmp/import_classics_vectors.py \
  --pg-dsn postgresql://zhongyi:zhongyi_2026@postgres:5432/zhongyi_db \
  --skip-existing --query "太阳病 脉浮 头项强痛"
```

**宿主执行（需本机 Python 装有 `asyncpg` / `qdrant-client` / `httpx`，且 Qdrant 端口映射到 7645）：**

```bash
cd zhongyi-agentic/backend
python scripts/import_classics_vectors.py \
  --pg-dsn "postgresql://zhongyi:zhongyi_2026@localhost:7642/zhongyi_db" \
  --qdrant-host localhost --qdrant-port 7645 \
  --skip-existing --query "太阳病提纲"
```

> 注意：`--recreate` 会删除集合后重建，期间向量检索返回 `[]`（自动降级关键词），
> 重建期间对话不受影响。重建/换 embedding 模型后建议清空检索缓存（否则 10 分钟内可能
> 返回旧结果、7 天内命中旧模型向量）：
>
> ```bash
> # 一次性清空 RAG 命名空间（宿主 PowerShell 可直接执行）
> docker exec zhongyi-redis redis-cli EVAL "local ks=redis.call('keys','tcm:rag:*'); if #ks>0 then return redis.call('del',unpack(ks)) end return 0" 0
> ```

---

## 4. 代码接入方式

### 4.1 `backend/app/src/service/knowledge_service.py`

新增/修改的模块级函数与类方法：

| 名称 | 说明 |
|---|---|
| `embed_query_text(text)` | 调 APIYI `/v1/embeddings` 生成单条 query 向量（**Redis 缓存 TTL 7d**）；无 Key / 非 200 / 超时 / 结构异常 → `None` + debug 日志 |
| `qdrant_search_classics(vector, limit)` | 调 Qdrant `POST /collections/tcm_classics/points/search`；404（集合不存在）/ 不可达 / 超时 → `[]` + debug 日志 |
| `rerank_classics(query, items, top_n=5)` | 调 APIYI `/v1/rerank`（`bge-reranker-v2-m3`）重排；返回带 `rerank_score`/`rerank_model` 的新列表，关闭/失败/超时返回 `None`（调用方保留向量分顺序） |
| `rerank_summary(items)` | 生成 steps 用的 `重排: bge-reranker-v2-m3（命中 N）`；未重排返回空串 |
| `build_multiquery_variants(query)` | 规则词表抽取书名/药材/方剂/证型，生成 1-3 条查询变体（原句优先） |
| `search_classics_semantic(query, limit=5, multiquery=None)` | 多查询召回 → Qdrant topK=20 → rerank → topN；带结果缓存；失败返回 `[]`，**不抛错** |
| `search_classics(..., mode="hybrid")` | 统一入口，`mode ∈ {hybrid, keyword, vector}`，默认 `hybrid`；旧的 4 个位置参数调用方式完全兼容 |
| `search_related_classics(..., mode="hybrid", multiquery=None)` | 对话引用专用：整句语义检索优先，不足时用实体词/书名关键词补齐；`multiquery=False` 可只查原句 |
| `search_for_herb(..., classics_mode="hybrid")` | 药材对话检索，`classics_mode` 透传 |
| `search_for_prescription(..., classics_mode="hybrid")` | 方剂对话检索，`classics_mode` 透传 |

`mode` 语义：

| mode | 行为 | 适用场景 |
|---|---|---|
| `hybrid`（默认） | 语义 TopK + 关键词去重合并；语义失败自动退关键词；`q` 恰为书名时该书条文前置（保持只读 API 旧契约） | 对话、知识 API |
| `keyword` | 纯 PostgreSQL ILIKE（旧行为，零网络依赖） | 回退 / 离线 / 测试 |
| `vector` | 只走向量检索，失败返回 `[]`（不降级） | 排查向量质量、只想要语义结果 |

### 4.2 环境变量

| 变量 | 默认值 | 说明 |
|---|---|---|
| `QDRANT_URL` | 无（由 `QDRANT_HOST`/`QDRANT_PORT` 拼 `http://qdrant:6333`） | Qdrant REST 根地址；宿主调试可设 `http://localhost:7645` |
| `QDRANT_HOST` / `QDRANT_PORT` | `qdrant` / `6333` | docker-compose 已注入 |
| `QDRANT_CLASSICS_COLLECTION` | `tcm_classics` | 集合名 |
| `OPENAI_API_KEY` / `LLM_DEFAULT_API_KEY` | backend/.env | embedding / rerank 鉴权（任一存在即可） |
| `OPENAI_BASE_URL` / `LLM_DEFAULT_BASE_URL` | `https://api.apiyi.com/v1` | OpenAI 兼容网关地址（embedding `/embeddings`、rerank `/rerank` 同源） |
| `EMBEDDING_MODEL` | `bge-m3` | 必须与集合维度（1024）匹配 |
| `RAG_EMBEDDING_TIMEOUT` | `5`（秒） | embedding 短超时，防拖垮对话 |
| `RAG_QDRANT_TIMEOUT` | `3`（秒） | Qdrant 短超时 |
| `RAG_RERANK` | `1` | 1=启用 bge-reranker 重排；0=关闭（直接取向量 TopN） |
| `RAG_RERANK_MODEL` | `bge-reranker-v2-m3` | rerank 模型名 |
| `RAG_RERANK_TIMEOUT` | `4`（秒） | rerank 超时；超时回退向量分 |
| `RAG_VECTOR_TOPK` | `20` | rerank 前从 Qdrant 取的候选数 |
| `RAG_MULTIQUERY` | `1` | 1=启用多查询变体召回；0=只查原句 |
| `RAG_MULTIQUERY_TIMEOUT` | `5`（秒） | 多查询并行检索总预算；超时用原句兜底 |
| `RAG_CACHE` | `1` | 1=启用 Redis 缓存（embedding 7d / 结果 10min）；0=完全不用 Redis |
| `RAG_REDIS_URL` | 回退 `REDIS_URL`，再回退 `redis://localhost:6379/0` | 缓存用 Redis 地址（容器内 `redis://redis:6379/0`） |
| `RAG_GENERAL_TIMEOUT` | `6.5`（秒） | 通用对话节点的**整体**检索预算（embedding+多查询+Qdrant+rerank），超时降级为通用回答 |
| `RAG_VECTOR_MIN_SCORE` | `0`（不过滤） | >0 时给 Qdrant 加 `score_threshold`；实测中文古籍即使无关问题也有 ~0.5 分，谨慎调高 |

### 4.3 对话链路改动（最小化）

```python
# backend/app/src/agent/components/herb/handlers.py
result = await knowledge_service.search_for_herb(
    query=query, herb_names=herb_names, limit=5, classics_mode="hybrid"
)
# 来源 + 重排标注（rerank 成功时才会出现“重排: ...”）
rerank_note = rerank_summary(classic_items)
steps.append(
    f"古籍条文参考: 命中 {len(classics)} 条（来源: {_classic_source_label(classic_items)}"
    + (f"；{rerank_note}" if rerank_note else "")
    + "; ...）"
)

# backend/app/src/agent/components/prescription/handlers.py —— 同构
```

`_classic_source_label()` 根据 `item["source_table"]` 产出
`Qdrant 向量检索` / `PostgreSQL classic_texts 表` / 两者 `+` 组合；
`rerank_summary()` 根据 `item["rerank_score"]` 产出
`重排: bge-reranker-v2-m3（命中 N）`，前端与验收可直接看到来源与是否重排。

### 4.4 通用对话节点（tcm-chat，2026-11 收尾接入）

文件：`backend/app/src/agent/components/general/handlers.py`（`respond_to_general_query`）。

```python
# 1) 领域门控：闲聊（“你好”“今天天气”）不检索，避免注入无关条文
if _is_tcm_related(query):
    # 2) 整体预算 6.5s，超时/异常/无命中都只降级（返回 [], status）
    #    通用对话只查原句（multiquery=False）以保首字延迟；rerank 保留
    classic_items, status = await _retrieve_classics(query)

# 3) 命中 ≤5 条、单条截断 300 字，拼进 system prompt 并追加引用约束
system_prompt += "【相关古籍条文（混合检索：Qdrant 向量语义 + PostgreSQL classic_texts 表）】..."
steps = ["古籍向量检索: 命中 N 条（来源: Qdrant 向量检索；重排: bge-reranker-v2-m3（命中 N））", "一般性回答生成完成"]
```

要点：

- 检索调用 `knowledge_service.search_related_classics(query, terms=[], limit=5, mode="hybrid", multiquery=False)`；
- 整体包在 `asyncio.wait_for(..., timeout=RAG_GENERAL_TIMEOUT=6.5s)` 内，超时即取消 HTTP 请求并降级
  （接入 rerank 后冷启动实测约 3~6s，故由 4.5s 放宽；可用环境变量调小保延迟）；
- steps 语义：命中 → `古籍向量检索: 命中 N 条（来源: ...；重排: ...）`；无命中 → `...未命中（来源: Qdrant/PostgreSQL，降级为通用回答）`；
  超时/异常 → `...超时/失败（已降级为通用回答）`；非中医问题 → 不产生该步骤；
- 检索失败不影响 LLM 生成，LLM 失败仍沿用原 `TCM_ERROR_RESPONSE` + `error` 逻辑。

顺带修复：`backend/app/src/agent/tcm_states.py` 的 `TCMQueryType` 补 `"tcm-image"`
（router 对「diagnosis + tongue」会产出该值，之前不在 Literal 中会触发 pydantic `literal_error`）。

### 4.5 只读 API

`GET /api/v1/knowledge/classics?q=...&title=...&limit=...` 的 controller 调用没有传 `mode`，
因此**默认走 hybrid**（语义 + 关键词合并）。

```bash
# 自然语言（语义主导）
curl -s -G 'http://localhost:7640/api/v1/knowledge/classics' \
  --data-urlencode 'q=太阳病提纲' --data-urlencode 'limit=3'
# → Data[*].source_table = "qdrant.tcm_classics"，带 score

# 书名精确查询（关键词书名命中前置，兼容旧契约）
curl -s -G 'http://localhost:7640/api/v1/knowledge/classics' \
  --data-urlencode 'q=伤寒论' --data-urlencode 'limit=3'
# → Data[0].source_table = "postgres.classic_texts"
```

> 只读 API 的 `limit` 上限仍是 `MAX_LIMIT=100`；语义检索同样受该上限约束。
> 注意：该接口默认走完整增强链路（多查询 + rerank），首次查询约 3~5s；
> 相同 `q/limit` 在 10 分钟内命中 Redis 结果缓存后 <10ms。若对 API 延迟敏感，
> 可给调用方传 `mode="keyword"` 或设置 `RAG_RERANK=0`/`RAG_MULTIQUERY=0`。

### 4.6 检索深挖：rerank / 多查询 / Redis 缓存（2026-11）

`search_classics_semantic` 内部按以下顺序增强，所有步骤可独立开关/降级：

| 步骤 | 实现 | 失败行为 | 开关 |
|---|---|---|---|
| 结果缓存 | `_result_cache_key(query, limit, multiquery)` = sha256，Redis `tcm:rag:res:*`，TTL 600s；命中条目 `cached=true` | 读/写异常 → 忽略缓存继续检索 | `RAG_CACHE=0` 关闭 |
| 多查询 | `build_multiquery_variants()`：原句 + 规则词表实体（`KNOWN_BOOKS` / `KNOWN_HERBS` / `KNOWN_FORMULAS` / `KNOWN_SYNDROMES`）组合，最多 3 条；`asyncio.gather` 并行 embedding + Qdrant | 超时/异常 → 丢弃变体，用原句单查兜底 | `RAG_MULTIQUERY=0` 关闭；调用方传 `multiquery=False` 只查原句 |
| query embedding 缓存 | `_embedding_cache_key(text)` = sha256(model+text)，Redis `tcm:rag:emb:*`，TTL 7 天 | Redis 不可用 → 直接请求 API | `RAG_CACHE=0` 关闭 |
| 向量召回 | Qdrant `points/search`，`limit=RAG_VECTOR_TOPK`（默认 20） | 空/异常 → 返回 `[]`（hybrid 退关键词） | — |
| 重排 | `rerank_classics()` → APIYI `POST /v1/rerank`，`{model, query, documents:[str]}`，按 `results[].index/relevance_score` 排序取 topN | HTTP 非 200 / 超时 / 空 results → 保留向量分顺序，`rerank_score=None` | `RAG_RERANK=0` 关闭 |

返回条目新增字段：

```json
{
  "score": 0.6700,              // Qdrant 原始余弦相似度
  "rerank_score": 0.929199,     // rerank relevance_score（未重排/回退时为 null）
  "rerank_model": "bge-reranker-v2-m3",
  "cached": false               // 结果缓存命中时为 true
}
```

`steps` 由 handlers 用 `rerank_summary(items)` 标注：`重排: bge-reranker-v2-m3（命中 N）`；
未重排（关闭/失败）时不出现该片段。Redis 连接失败后冷却 60s（避免每次请求都重连），
期间自动跳过缓存，不影响检索结果正确性。

---

## 5. 超时与降级策略（重点）

原则：**向量检索是增强项，任何异常都不能变成用户可见的 500 或空回答。**

| 故障点 | 行为 |
|---|---|
| 未配置 embedding Key | 直接返回 `[]`，不发任何 HTTP 请求，记 debug |
| embedding HTTP 非 200 / 返回无 `data` / 向量格式异常 | 返回 `[]`，记 debug（截断响应体） |
| embedding 超时（>5s）或网络异常（DNS/连接/SSL） | 返回 `[]`，记 debug |
| Qdrant 集合不存在（HTTP 404） | 返回 `[]`，记 debug |
| Qdrant 不可达 / 超时（>3s）/ 返回非 200 | 返回 `[]`，记 debug |
| rerank HTTP 非 200 / 超时（>4s）/ 空 `results` | 保留 Qdrant 向量分顺序，条目 `rerank_score=null`，记 debug |
| 多查询并行检索超过 `RAG_MULTIQUERY_TIMEOUT`（默认 5s） | 丢弃变体结果，用原句单查兜底 |
| Redis 不可用 / 读写异常 | 跳过缓存（embedding 缓存也跳过），冷却 60s 后重试；检索结果不变 |
| `mode="hybrid"` 且语义为空 | 自动只用 PostgreSQL 关键词结果，接口/对话正常返回 |
| `mode="vector"` 且语义为空 | 返回 `[]`（显式要求纯向量，不降级） |
| 通用对话整轮检索超过 `RAG_GENERAL_TIMEOUT`（默认 6.5s） | `asyncio.wait_for` 取消检索，steps 记「超时（已降级为通用回答）」，继续 LLM 回答 |

日志级别：检索降级/缓存失败统一 `debug`，避免故障时刷屏；**rerank 成功记一条 info**
（`rerank 完成: model=..., 20 个候选 -> 5 条`），便于验收与成本排查：

```bash
docker logs --tail 200 zhongyi-backend 2>&1 | Select-String 'rerank|向量检索降级|Qdrant|embedding'
```

---

## 6. 测试

### 6.1 单元测试（mock httpx / Redis，不依赖外部服务）

文件：

- `backend/tests/test_vector_rag.py`（22 条）：基础向量链路 + 降级 + 集成；
- `backend/tests/test_general_rag.py`（12 条）：通用对话 RAG + tcm-image；
- `backend/tests/test_rag_rerank.py`（13 条）：**深挖增强**
  - rerank 成功排序（Qdrant topK=20、请求 model/documents、`rerank_score`/`rerank_model`、topN）
  - rerank HTTP 500 / 超时 / 空 results → 回退向量分
  - `RAG_RERANK=0` → 不请求 rerank，且只取 limit 条候选
  - 多查询 3 变体并行、按 id 去重合并取最高分、`RAG_MULTIQUERY=0` 只查一次
  - embedding 缓存命中（不再请求 `/embeddings`）、结果缓存命中（`cached=true`、零 HTTP）、
    Redis 故障静默降级、`RAG_CACHE=0` 完全不碰 Redis
  - `rerank_summary` 与通用对话 steps 的「重排: bge-reranker-v2-m3（命中 N）」标注

### 6.2 集成测试（真实环境，不可用自动 skip）

`TestVectorIntegration` 会真实调用 APIYI embedding + Qdrant：

- Qdrant 不可达或集合不存在 → `skipTest`；
- 未配置 API Key → `skipTest`；
- embedding 调用失败 → `skipTest`（避免外部服务波动导致测试红）；
- 成功则断言：返回条目含 `id/title/chapter/content/score/source_table`，
  且查询「太阳病 脉浮 头项强痛」的 TopK 中出现《伤寒论》。

### 6.3 运行方式与实测结果

```bash
# 容器内（推荐）
docker cp zhongyi-agentic/backend/tests/test_rag_rerank.py zhongyi-backend:/app/tests/test_rag_rerank.py
docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_rag_rerank -v

docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_vector_rag tests.test_general_rag -v

# 全量回归
docker exec zhongyi-backend sh -c \
  'cd /app && /app/.venv/bin/python -m unittest discover -s tests -v'
```

2026-11-20 实测（容器内，全量；随其他任务合入测试数量会继续增加）：

```
Ran 336 tests in 6.260s
OK (skipped=1)
```

- `test_rag_rerank` 13 条全过；`test_vector_rag` 22 条；`test_general_rag` 12 条；
- 唯一 skip 是既有的 `test_branding`（容器无源码树，需在宿主跑，与本改动无关）。

---

## 7. 实测对话片段（用户账号）

用户账号 `ragpatient2026@example.com` 经 `POST /api/v1/users/register` + `POST /api/v1/users/login`
取得 Bearer token 后调用 `POST /api/v1/chat/generate`（`stream=false`）。

**问：** `黄芪在《神农本草经》里的原文记载和功效是什么？`（路由 → `tcm-herb`）

```
路由分析完成: tcm-herb
药材知识检索: 命中 2 条（来源: PostgreSQL herbs 表）
命中药材: 黄芪、炙黄芪
古籍条文参考: 命中 5 条（来源: Qdrant 向量检索；重排: bge-reranker-v2-m3（命中 5）; 神农本草经、金匮要略）
LLM 基于药材知识库检索结果组织回答完成
```

回答正文引用了《神农本草经》原文「黄芪，味甘微温。主治痈疽久败疮，排脓止痛……」，
并区分了古籍原文与现代认识的边界。

**问：** `《伤寒论》太阳病提纲是什么`（路由 → `tcm-chat`，2026-11 收尾后通用对话也走向量检索）

```
路由分析完成: tcm-chat
古籍向量检索: 命中 5 条（来源: Qdrant 向量检索；重排: bge-reranker-v2-m3（命中 5））
一般性回答生成完成
```

回答正文：

```
《伤寒论》太阳病提纲是：
> “太阳之为病，脉浮，头项强痛而恶寒。”
——《伤寒论·辨太阳病脉证并治法上》
```

后端日志（冷启动一次检索的真实链路）：

```
INFO [httpx] HTTP Request: POST https://api.apiyi.com/v1/embeddings "HTTP/1.1 200 OK"
INFO [httpx] HTTP Request: POST http://qdrant:6333/collections/tcm_classics/points/search "HTTP/1.1 200 OK"
INFO [httpx] HTTP Request: POST https://api.apiyi.com/v1/rerank "HTTP/1.1 200 OK"
INFO [knowledge_service] rerank 完成: model=bge-reranker-v2-m3, 20 个候选 -> 5 条
```

**问：** `《伤寒论》中桂枝汤的原文条文和组成是什么？`（路由 → `tcm-prescription`，多查询 + rerank）

```
路由分析完成: tcm-prescription
方剂知识检索: 命中 3 条（来源: PostgreSQL prescriptions 表）
命中方剂: 桂枝汤、乌头桂枝汤、枳实薤白桂枝汤
古籍条文参考: 命中 5 条（来源: Qdrant 向量检索；重排: bge-reranker-v2-m3（命中 5）; 伤寒论）
LLM 基于方剂知识库检索结果组织回答完成
```

回答正文引用了《伤寒论·辨太阳病脉证并治法上》的桂枝汤方原文
「桂枝三两，去皮，味辛热；芍药三两，味苦酸，微寒；……」。

**缓存效果（同一问句连续两次，清空 Redis 后实测）**

```
round=1 elapsed=3.192s items=5 cached=0 reranked=5 top=太阳病，脉浮紧，发热，身无汗，自衂者愈。
round=2 elapsed=0.001s items=5 cached=5 reranked=5 top=太阳病，脉浮紧，发热，身无汗，自衂者愈。
```

第一次（冷）：embedding + Qdrant + rerank 全链路 ≈3.2s；第二次（热）：结果缓存命中 ≈1ms，
`cached=5`，且缓存条目保留了 `rerank_score`，steps 仍标注「重排: bge-reranker-v2-m3」。

**问：** `你好，今天天气怎么样？`（非中医问题，领域门控跳过检索）

```
路由分析完成: tcm-chat
一般性回答生成完成
```

> 通用对话的检索有**领域门控**：只有包含中医/古籍词（书名、证候、症状、药材等）的问题
> 才走向量检索，闲聊不会注入无关条文。若某类中医问法未被词表覆盖，可在
> `_TCM_HINTS` 中补充关键词。

---

## 8. 局限与后续扩展

1. **领域门控是启发式词表**：通用对话只在命中 `_TCM_HINTS` / 书名时检索；词表外的中医问法
   （如某些口语化症状描述）可能不检索。可改为「先轻量意图分类再检索」，或直接用
   Qdrant 分数阈值 + 命中条数双重判断。
2. **rerank 是固定延迟开销**：APIYI `bge-reranker-v2-m3` 对 20 个候选实测冷启动 ~1.5~3.3s、
   热调用 ~1.5s，是当前检索链路最大耗时项。若首字延迟敏感可设 `RAG_RERANK=0`，
   或后续换本地 ONNX/GPU 部署的 reranker。
3. **多查询默认开启但只对非实时链路**：herb/prescription 与只读 API 默认 3 变体并行检索
   （embedding 请求数最多 ×3，费用相应增加）；通用对话已显式 `multiquery=False`。
   成本敏感场景可设 `RAG_MULTIQUERY=0`。
4. **缓存是单实例 Redis + TTL 失效**：没有主动失效机制（古籍数据更新后最多 10 分钟内可能
   返回旧条文，embedding 7 天）。重建向量后可手动清 `tcm:rag:*`；后续可加版本号到 key。
5. **分数阈值需谨慎**：中文古籍语料即使无关问题（如「今天天气怎么样」）余弦也有 ~0.5，
   `RAG_VECTOR_MIN_SCORE` 默认关闭；若开启建议从 0.55~0.6 试起，并用对话回归验证。
6. **未做 metadata 过滤**：目前不能按书名/章节在 Qdrant 侧过滤（`title`/`chapter` 已有
   keyword payload 索引，可扩展 `filter={"must":[{"key":"title","match":{"value":"伤寒论"}}]}`）。
7. **检索粒度是段落**：古籍按段落切分，同一方/同一证候的上下文可能被切散；后续可做
   「段落 ± 前后一条」的窗口扩展，或按 `article_number` 聚合。
8. **embedding 模型一致性**：重建向量与在线查询必须使用同一模型（`bge-m3`, 1024 维），
   换模型需 `--recreate` 全量重建，否则相似度不可比（缓存也需清空）。

---

## 9. 约束与回滚

本次改动范围（未触碰 `chat_servcie.py` / `tcm_validators.py` / frontend /
docker-compose / DB schema）：

```
backend/app/src/service/knowledge_service.py          # 向量检索 + mode + rerank/多查询/缓存
backend/app/src/agent/components/herb/handlers.py     # 古籍补充 hybrid + 来源/重排标注
backend/app/src/agent/components/prescription/handlers.py
backend/app/src/agent/components/general/handlers.py  # 通用对话接古籍 RAG（领域门控 + 6.5s 预算）
backend/app/src/agent/tcm_states.py                   # TCMQueryType 补 "tcm-image"
backend/tests/test_vector_rag.py                      # 22 条 unittest（基础链路 + 集成）
backend/tests/test_general_rag.py                     # 12 条 unittest（通用对话 RAG + tcm-image）
backend/tests/test_rag_rerank.py                      # 13 条 unittest（rerank/多查询/缓存）
docs/vector-rag.md                                    # 本文档
```

回滚方式（按侵入性从小到大）：

1. `RAG_RERANK=0` / `RAG_MULTIQUERY=0` / `RAG_CACHE=0` —— 逐项关闭增强，保留向量检索；
2. 调用方传 `mode="keyword"` / `classics_mode="keyword"` —— 立即回到旧 ILIKE 行为；
3. 删除/停用 Qdrant 集合 —— 语义检索自动降级（返回 `[]`），无需改代码；
4. 清空 `OPENAI_API_KEY` / `LLM_DEFAULT_API_KEY` —— embedding/rerank 直接跳过（不发请求）；
5. 还原上述 5 个后端源码文件到改动前版本。

数据安全：本改动**只读** PostgreSQL / Qdrant，不写任何业务表、不删任何数据；
Redis 只写 `tcm:rag:*` 命名空间（可随时 `redis-cli --scan --pattern 'tcm:rag:*' | xargs del` 清理）；
向量重建脚本的 `--recreate` 只影响 Qdrant 集合，不影响 PostgreSQL 事实源。

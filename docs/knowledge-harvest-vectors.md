# 知识采集条目增量向量化（task-90）

> 为 P3 每日知识采集（task-89 staging → apply）提供**增量向量化**能力：
> `apply_vectors(items)` 把 staging 条目写入 Qdrant（bge-m3 / 1024d），与既有
> 「病证/西医/临床」集合共用同一套 embedding 与 Qdrant 配置。
>
> 约束：不新增依赖；不改 Lead 文件/前端；UTF-8；pydantic 可选；docker cp + unittest，不重启。

---

## 1. 接口（与 task-89 的约定）

```python
from app.src.knowledge_harvest.vector_apply import apply_vectors

result = apply_vectors(items)  # items: list[dict]，staging 条目
```

- **同步函数**：task-89 的 `apply.py` 在 apply 成功后直接调用；失败会被捕获降级，不阻塞采集主流程；
- 在 **async 上下文**中调用也安全（检测到运行中的事件循环时，自动放到独立线程执行 `asyncio.run`）；
- 空列表 → 立即返回（不发网络请求）；
- 返回结构：

```json
{
  "collection": "mixed",              // 单集合名 / mixed / none
  "collections": {
    "western_medical": {"upserted": 1, "skipped": 0, "failed": 0},
    "western_topics":  {"upserted": 2, "skipped": 1, "failed": 0}
  },
  "upserted": 3,
  "skipped": 1,
  "errors": [{"index": 4, "source": "...", "external_id": "...", "error": "..."}],
  "total": 5, "prepared": 4, "embedded": 4,
  "degraded": false,
  "started_at": "2026-11-21T11:30:00", "finished_at": "2026-11-21T11:30:03"
}
```

### 1.1 输入条目（staging dict，兼容常见键名）

| 字段 | 说明 |
|---|---|
| `source` | 来源 ID（openfda_drug_labels / who_fact_sheets / natcm_policies…） |
| `content_type` | `drug_label` / `topic` / `guideline` / `factsheet` / …（决定集合） |
| `external_id` / `set_id` / `id` | 来源内唯一 ID（缺省时用 source+title+url 生成 `auto-<hash>`） |
| `title` / `summary` | 文本主字段（也接受 payload 内同名键） |
| `url` / `license` / `license_risk` / `risk` / `status` | 写入 payload |
| `dedup_hash` / `content_hash` | 去重 hash（缺省由 source+external_id+title+summary 生成） |
| `payload` | 原始结构化 payload；drug label 的 `indications_and_usage`、`dosage_and_administration` 等会拼进文本 |

---

## 2. 集合映射

| content_type | Qdrant 集合 | 说明 |
|---|---|---|
| `drug_label` / `drug` / `drug_product` | `western_medical` | openFDA 药品说明书/产品 |
| `topic` / `health_topic` / `factsheet` / `guideline` / `policy` | `western_topics` | WHO 事实清单、指南/规范（本期 WHO/NATCM 采集结果） |
| `tcm` / `tcm_text` / `classic` / `herb` / `formula` | `tcm_classics` | 中医文本（可选；本期 openFDA/WHO/NATCM 不产生该类型） |
| 其他 | — | 跳过并记录 `errors`（不静默写入错误集合） |

> 说明：task-89 本期采集源为 openFDA（drug_label）、WHO（topic）、NATCM（policy/guideline），
> 因此实际只写 `western_medical` / `western_topics`；TCM 映射保留给后续采集源。

---

## 3. 幂等与 payload

### 3.1 point id（uuid5）

```python
HARVEST_NAMESPACE = uuid5(NAMESPACE_URL, "https://zhongyi/knowledge-harvest/vector")
point_id = uuid5(HARVEST_NAMESPACE, f"{source}|{external_id}|{dedup_hash}")
```

- 同一来源 + external_id + dedup_hash → 永远同一 id；重复 apply 不会产生重复 point（Qdrant upsert 幂等）；
- `dedup_hash` 缺省 = sha256(source|external_id|title|summary)；
- **追加前存在性检查**：Qdrant `points/scroll` + `has_id` 过滤已存在的 id → 计入 `skipped`；
  该检查失败（网络/权限）自动降级为直接 upsert（仍幂等）。

### 3.2 payload 字段

`source` / `external_id` / `dedup_hash` / `content_type` / `title` / `url` /
`license` / `risk` / `status` / `ingested_at` / `content`（截断文本）/ `harvest=true` / `point_id`。

- `ingested_at`：ISO8601（秒），缺省取当前时间；
- `license`/`risk` 来自 staging 的 license/risk 字段（A/B/C 分级）；
- `content` 与 embedding 文本一致（≤2000 字符）。

### 3.3 文本构造

`标题 + 摘要 + drug label 适应症/用法片段`，整体截断 **2000 字符**：

```
Lipitor (atorvastatin calcium)
HMG-CoA reductase inhibitor for hyperlipidemia
indications_and_usage: Indicated to reduce LDL cholesterol. dosage_and_administration: 10-80 mg once daily.
```

---

## 4. 批量 embedding / 重试 / 降级

| 环节 | 行为 |
|---|---|
| embedding 客户端 | 复用 `knowledge_service`：`EMBEDDING_MODEL=bge-m3`、APIYI key/base_url、进程级单例 httpx 客户端 |
| 批量 | 默认 16 条/批（`RAG_HARVEST_EMBED_BATCH`），跨集合统一批处理减少 API 往返 |
| 重试 | 失败重试 **2 次**（`RAG_HARVEST_RETRIES`，指数退避 0.2/0.4s），3 次仍失败 → 该批条目写 errors |
| embedding 失败 | 单批失败不阻断其它批；`degraded=true`，返回已成功部分 |
| Qdrant upsert | REST `PUT /collections/{c}/points?wait=true`，每批 32 点；集合不存在自动创建（cosine, 1024） |
| upsert 失败 | 只记录对应批 errors，`degraded=true`，不抛异常 |
| 意外异常 | `apply_vectors` 顶层捕获，返回 `collection=none` + errors + `degraded=true` |

环境变量：

| env | 默认 | 说明 |
|---|---|---|
| `EMBEDDING_MODEL` / `EMBEDDING_DIM` | bge-m3 / 1024 | 与 knowledge_service 共用 |
| `RAG_HARVEST_EMBED_BATCH` | 16 | embedding 批大小（1-64） |
| `RAG_HARVEST_RETRIES` | 2 | 失败重试次数（0-5） |

---

## 5. 实测（mock upsert）

```text
输入：openFDA drug_label + WHO topic + WHO guideline + 未知 content_type（4 条）
mock：embedding 返回向量、存在性检查把第一条判为已存在、upsert 记录调用
输出：
  collection = "mixed"
  western_medical: {upserted: 0, skipped: 1}
  western_topics:  {upserted: 1, skipped: 1}
  upserted=1, skipped=3, prepared=3, degraded=false
  errors=[{"index":3,"error":"不支持的 content_type: unknown"}]
  UPSERT western_topics points=1
```

说明：已存在的 drug_label point 被跳过（幂等），未知类型不写入；其余正常 upsert。

---

## 6. 测试

```bash
docker cp backend/app/src/knowledge_harvest/vector_apply.py zhongyi-backend:/app/app/src/knowledge_harvest/
docker cp backend/app/src/knowledge_harvest/__init__.py zhongyi-backend:/app/app/src/knowledge_harvest/
docker cp backend/tests/test_knowledge_vector_apply.py zhongyi-backend:/app/tests/
docker exec zhongyi-backend sh -c \
  'cd /app && /app/.venv/bin/python -m unittest tests.test_knowledge_vector_apply -v'
```

`test_knowledge_vector_apply.py` **24 条**：

- 集合映射（drug_label/topic/guideline/未知）、content_type 归一化；
- uuid5 幂等（同条目稳定、source/external_id/dedup_hash 变化 id 变化）；
- 文本构造（标题+摘要、drug label 适应症/用法、≤2000 截断）；payload 字段/ingested_at；
- 空列表快速返回、批量 embedding 批大小、重试 2 次后成功、embedding 失败降级；
- 已存在 point 跳过、upsert 调用/计数、upsert 失败降级、混合集合、重复条目去重、
  运行中事件循环调用（线程路径）、意外异常降级。

实测：`Ran 24 tests ... OK`（容器内）。

---

## 7. 局限

1. **同步包装**：内部用 `asyncio.run`（非 async 上下) 或独立线程（async 上下文）；每次调用独立事件循环，
   共享 httpx 客户端仍是进程级单例（连接可复用）；
2. **存在性检查额外请求**：每次 apply 每个集合一次 scroll；数据量很大时可关闭（环境/代码开关未暴露，
   失败会自动降级为直接 upsert）；
3. **TCM 集合映射为预留**：本期 openFDA/WHO/NATCM 不产生 TCM 类型；`tcm_classics` 与既有古籍集合
   共用，写入前需确认 payload 约定（classic_id 等）与既有文档一致，否则可能影响古籍检索排序；
4. **不写 PostgreSQL**：本模块只负责 Qdrant 向量；staging → DrugLabel/health_topics 的落库由 task-89
   `apply.py` 负责；
5. **embedding 失败不重试单条**：批失败整批记 errors，不做逐条重试（避免放大外部 API 压力），
   后续 run 会因幂等 id 自然重试；
6. **payload 为扁平字段**：不含完整长正文（仅 `content` 截断文本），需要全文请回源 URL 或 task-89 staging。

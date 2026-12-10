# 向量增强：近邻去重 + 按 point id 回滚（task-94）

> 在 task-90 `knowledge_harvest/vector_apply.py` 基础上**追加**两个能力（保持既有函数签名兼容）：
>
> 1. `find_near_duplicates(text, threshold=0.92, limit=3)` —— 写入前查近邻，减少重复入库；
> 2. `rollback_vectors(point_ids, collections=None)` —— 按 point id 回滚已写入向量；
> 3. `apply_vectors` 返回增加 `point_ids`（用于回滚），旧字段全部保留。
>
> 约束：不新增依赖；不改 Lead 文件/前端；UTF-8；docker cp + unittest，不重启。

---

## 1. 近邻去重 `find_near_duplicates`

```python
from app.src.knowledge_harvest.vector_apply import find_near_duplicates

dups = find_near_duplicates("高血压是什么病", threshold=0.92, limit=3)
# [{"id": "...", "score": 0.97, "collection": "western_topics",
#   "title": "Hypertension", "source": "who_fact_sheets",
#   "content_type": "topic", "url": "...", "ingested_at": "..."}]
```

- **embedding**：复用 `knowledge_service`（bge-m3 / 1024d / APIYI key / 共享 httpx 客户端）；
- **检索集合**：默认 `western_medical` + `western_topics`，可用
  `RAG_HARVEST_DUP_COLLECTIONS="a,b"` 覆盖；
- **阈值**：入参 `threshold`，env `RAG_HARVEST_DUP_THRESHOLD` **优先**（如运营想统一调高/调低）；
  范围 0-1，默认 0.92；
- **limit**：1-20，默认 3；合并两集合结果后按 `score` 降序截断；
- **返回字段**：`id / score / collection / title / source / content_type / url / ingested_at`；
- **失败降级**：文本为空 → `[]`（不 embed）；embedding/Qdrant 单个集合失败 → 该集合跳过，
  其他集合结果保留；整体异常 → `[]`，不抛出；
- 在 async 上下文中调用安全（独立线程 `asyncio.run`）。

### 1.1 与 task-89 的配合

task-89 在写入 staging / apply 前调用：

```python
dups = find_near_duplicates(title + " " + summary)
if dups and dups[0]["score"] >= 0.92:
    # 记录重复（staging 标记 duplicate / 跳过 apply），避免重复向量
```

本轮只提供能力，是否拦截由 task-89 pipeline 决策（文档不强制改变其流程）。

### 1.2 mock 实测

```text
DUP: [
  {"id":"ba038a64-...","score":0.97,"collection":"western_medical","title":"Hypertension","source":"who_fact_sheets"},
  {"id":"63b2ad0a-...","score":0.97,"collection":"western_topics","title":"Hypertension","source":"who_fact_sheets"}
]
```

---

## 2. 回滚 `rollback_vectors`

```python
from app.src.knowledge_harvest.vector_apply import rollback_vectors

result = rollback_vectors(point_ids, collections=["western_medical", "western_topics"])
# {"deleted": 4, "requested": 2, "errors": [], "degraded": false,
#  "collections": {"western_medical": {"requested": 2, "deleted": 2, "error": null}, ...}}
```

- **默认集合**：`western_medical` / `western_topics` / `tcm_classics`（可用 `collections` 覆盖）；
- **point id 校验**：只接受 uuid 格式（与 task-90 uuid5 一致）；非法 id 记入 `errors`，不发起删除；
  重复 id 自动去重；
- **删除**：Qdrant REST `POST /collections/{c}/points/delete?wait=true`，按 id 删除；
  不存在的 id 为幂等 no-op；
- **失败降级**：单集合失败 → 该集合 `error` + `degraded=true` + `errors`，其他集合继续；
  空列表直接返回；顶层异常也会返回降级结果（不抛出）；
- **返回**：`{deleted, requested, errors, collections, degraded, started_at, finished_at}`。

### 2.1 mock 实测

```text
ROLLBACK: {
  "deleted": 4, "requested": 2,
  "collections": {
    "western_medical": {"requested": 2, "deleted": 2, "error": null},
    "western_topics":  {"requested": 2, "deleted": 2, "error": null}
  },
  "degraded": false, "errors": []
}
```

> `deleted` 为各集合成功提交删除的 id 次数之和；Qdrant 删除不存在的 id 不报错，因此它表示
> "已成功提交删除的条数"，不是严格的物理删除数。

---

## 3. `apply_vectors` 返回 `point_ids`（兼容旧字段）

```python
result = apply_vectors(items)
result["point_ids"]   # 本次成功 upsert 的 point id 列表（可直接传给 rollback_vectors）
result["upserted"]    # 仍保留
result["skipped"]     # 仍保留
result["errors"]      # 仍保留
result["collection"]  # 仍保留
```

- 仅**本次实际 upsert**（新建/覆盖）的点计入 `point_ids`；
- 已存在被跳过的点、embedding 失败的条目不在 `point_ids` 中（不会误删已有数据）；
- 空列表返回 `point_ids: []`；顶层降级也返回空 `point_ids`。

### 3.1 mock 实测

```text
APPLY point_ids: 1  upserted: 1  compat: True
```

---

## 4. 幂等与语义

| 场景 | 语义 |
|---|---|
| 同一采集条目重复 apply | uuid5 相同 → 存在性检查跳过 / upsert 幂等覆盖，不产生重复 point |
| 先 `find_near_duplicates` 再决定是否 apply | 近邻是"相似"（向量相似度），不是完全重复；由调用方按阈值决策 |
| rollback 指定 id | 按 uuid 精确删除；不存在 id 为 no-op，可重复执行 |
| rollback 默认三集合 | 兼容 task-90 的集合映射（western_medical/western_topics/tcm_classics） |
| 部分失败 | 不抛异常；`errors`/`degraded` 标识，调用方可重试失败集合 |

环境变量：

| env | 默认 | 说明 |
|---|---|---|
| `RAG_HARVEST_DUP_THRESHOLD` | 0.92 | 近邻去重阈值（优先于函数入参） |
| `RAG_HARVEST_DUP_COLLECTIONS` | western_medical,western_topics | 近邻检索集合 |

---

## 5. 测试

```bash
docker cp backend/app/src/knowledge_harvest/vector_apply.py zhongyi-backend:/app/app/src/knowledge_harvest/
docker cp backend/tests/test_knowledge_vector_p4.py zhongyi-backend:/app/tests/
docker exec zhongyi-backend sh -c \
  'cd /app && /app/.venv/bin/python -m unittest tests.test_knowledge_vector_p4 -v'
```

`test_knowledge_vector_p4.py` **23 条**：

- 近邻去重：空文本不 embedding、默认/环境变量集合范围、默认/环境变量阈值覆盖、limit 边界、
  结果排序截断、返回字段、embedding 失败返回空、单集合失败保留其他集合、async 上下文调用；
- 回滚：空列表、非法 id、默认三集合、自定义集合、重复 id 去重、部分集合失败降级、
  全部失败、顶层异常降级、async 上下文调用；
- apply 返回：新点 `point_ids`、已存在点不进入 `point_ids`、空列表 `point_ids: []`、旧字段兼容。

实测：`Ran 23 tests ... OK`（容器内）；task-90 的 24 条测试仍全部通过（合计 47 条）。

---

## 6. 局限

1. **近邻阈值是经验值**：0.92 为默认，不同集合/模型的分数分布不同，建议结合抽样评估调整
   `RAG_HARVEST_DUP_THRESHOLD`；
2. **近邻只查两个集合**：默认不查 `tcm_classics`（TCM 文本语义差异大，易误判重复），如需可
   通过 env 增加；
3. **回滚计数非物理精确**：`deleted` 为提交成功的 id 数（Qdrant 删除不存在 id 也返回成功），
   如需精确核对可回查 `points/scroll`；
4. **同步包装开销**：async 上下文中经独立线程 + `asyncio.run`，每次调用多一个线程创建开销，
   批量调用建议由 task-89 在单线程/单批中聚合；
5. **不处理 PostgreSQL staging 状态**：回滚只删 Qdrant 向量；staging 记录是否回滚由 task-89 负责。

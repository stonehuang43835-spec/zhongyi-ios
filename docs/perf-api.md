# API 性能优化：数据集/采集统计缓存 + DB 索引

> 任务：task-99｜范围：后端指定 service/controller + prosgresql_config + tests + 本文档。
> 约束：docker cp 到容器，**不重启 backend**；不新增依赖；不改前端/Lead 文件。

---

## 1. 数据集统计缓存（`tongue_dataset_service.dataset_stats`）

- 进程内 TTL 缓存，默认 **60s**，环境变量 `TONGUE_STATS_CACHE_TTL`（秒，正数；非法/0 回退/关闭）；
- key：无参 = `all`，指定 dataset = dataset 名；
- 命中时 `copy.deepcopy` 返回，调用方修改不会污染缓存；写入缓存前也深拷贝；
- `invalidate_dataset_stats_cache(dataset=None)`：数据导入后可调用清缓存；
- `last_stats_cache_hit()` / `stats_cache_info()` 供 controller/诊断使用；
- controller `/api/v1/tongue/datasets/stats` 新增响应头 **`X-Data-Cache: hit|miss`**（不破坏 Data 契约）。

涉及文件：
- `backend/app/src/service/tongue_dataset_service.py`
- `backend/app/src/controller/tongue_dataset_controller.py`

---

## 2. 采集统计缓存（`knowledge_harvest_controller`）

- `/api/v1/admin/knowledge-harvest/stats` 查询全表 count/group by，管理端轮询频繁；
- 新增进程内 TTL 缓存，默认 **30s**，环境变量 `HARVEST_STATS_CACHE_TTL`；
- 命中返回深拷贝；同样返回 `X-Data-Cache: hit|miss`；
- `invalidate_harvest_stats_cache()` 可供采集/审核后主动失效；
- 原查询逻辑抽为 `_build_harvest_stats()`，便于测试/复用。

---

## 3. DB 索引

### 已确认/迁移的四个复合索引

| 表 | 索引 | 列 |
| --- | --- | --- |
| `knowledge_staging` | `idx_knowledge_staging_status` | `(status, created_at)` |
| `clinical_audit_events` | `idx_clinical_audit_user_time` | `(user_id, created_at)` |
| `clinical_escalations` | `idx_clinical_escalations_status` | `(status, created_at)` |
| `clinical_consultations` | `idx_clinical_consultations_user` | `(user_id, created_at)` |

- 当前容器库四个索引均已存在（`pg_indexes` 确认）；
- 在 `prosgresql_config.create_db_tables()` 启动迁移中新增 `PERF_INDEX_STATEMENTS`，逐条执行
  `CREATE INDEX IF NOT EXISTS`，历史/新库缺失时自动补齐（幂等，已用 psql 验证 NOTICE skipping）；
- 不改变已有表结构/数据。

### EXPLAIN 前后对比（knowledge_staging，43 行；模拟缺索引 vs 索引）

| 场景 | 计划 | Execution | Buffers |
| --- | --- | --- | --- |
| 有索引（当前/迁移后） | `Index Scan Backward using idx_knowledge_staging_status` | 0.035 ms | 1 |
| 无索引模拟（`enable_indexscan=off, enable_bitmapscan=off`） | `Seq Scan + Sort` | 0.073 ms | 12 |

> 小表差异绝对值小，但计划从 Seq Scan+Sort 变为 Index Scan；数据量增长后差距线性扩大。
> 其余索引查询计划（如 audit user_id+created_at）已确认走索引/可用。

### 启动迁移片段

```python
PERF_INDEX_STATEMENTS = (
    "CREATE INDEX IF NOT EXISTS idx_knowledge_staging_status ON knowledge_staging (status, created_at)",
    "CREATE INDEX IF NOT EXISTS idx_clinical_audit_user_time ON clinical_audit_events (user_id, created_at)",
    "CREATE INDEX IF NOT EXISTS idx_clinical_escalations_status ON clinical_escalations (status, created_at)",
    "CREATE INDEX IF NOT EXISTS idx_clinical_consultations_user ON clinical_consultations (user_id, created_at)",
)
# create_db_tables(): for statement in PERF_INDEX_STATEMENTS: await conn.execute(text(statement))
```

---

## 4. 实测耗时

### 4.1 数据集 stats（13,839 条样本 / 7 数据集）

| 场景 | 耗时 |
| --- | --- |
| 改造前 live（旧进程，5 次） | 644.6 / 618.7 / 815.8 / 584.0 / 1323.2 ms（均值 ≈ 797 ms） |
| 新代码（容器内 TestClient，首次 miss） | **909.1 ms** |
| 新代码（第二次 hit） | **3.81 ms** |
| 新代码（第三次 hit） | **2.18 ms** |
| 缓存命中提升 | 约 **99.6%**（909ms → 3.8ms） |

### 4.2 harvest stats

| 场景 | 耗时 |
| --- | --- |
| 改造前 live（旧进程，3 次） | 583.1 / 611.9 / 76.9 ms |
| 新代码（容器内 TestClient，首次 miss） | **183.5 ms** |
| 新代码（第二次 hit） | **4.37 ms** |
| 新代码（第三次 hit） | **4.83 ms** |

> 说明：按要求**未重启 backend**，live 进程仍运行旧代码；上述"新代码"测量是在容器内用独立 FastAPI
> TestClient 挂载新 controller/service（真实 DB）完成；下次 backend 重启后 live API 自动生效。
> 首次 miss 包含 1.4 万样本扫描+聚合/管理统计多条 count，命中后为内存深拷贝 + JSON 序列化。

---

## 5. 测试

文件：`backend/tests/test_perf_api_cache.py`（unittest；缓存纯函数/API 头/索引 SQL/DB 索引计划）。

```bash
docker cp backend/app/src/service/tongue_dataset_service.py zhongyi-backend:/app/app/src/service/tongue_dataset_service.py
docker cp backend/app/src/controller/tongue_dataset_controller.py zhongyi-backend:/app/app/src/controller/tongue_dataset_controller.py
docker cp backend/app/src/controller/knowledge_harvest_controller.py zhongyi-backend:/app/app/src/controller/knowledge_harvest_controller.py
docker cp backend/app/src/common/config/prosgresql_config.py zhongyi-backend:/app/app/src/common/config/prosgresql_config.py
docker cp backend/tests/test_perf_api_cache.py zhongyi-backend:/app/tests/test_perf_api_cache.py
docker exec -e RUN_PERF_DB_TESTS=1 zhongyi-backend sh -c "cd /app && .venv/bin/python -m unittest tests.test_perf_api_cache -v"
```

实测：**Ran 17 tests — OK（17/17 通过，含 1 个容器 DB 索引/EXPLAIN 测试）**：
- dataset 缓存命中/失效/TTL/过期/env 解析/深拷贝/key 隔离/缓存信息；
- harvest 缓存 hit/miss/TTL 关闭/失效/深拷贝；
- API `X-Data-Cache` hit/miss；
- 迁移常量四个索引 + 列组合；
- DB 索引存在且 EXPLAIN 使用复合索引。

---

## 6. 限制与注意事项

1. **进程内缓存**：多 worker/多实例部署时各进程独立缓存，命中率不共享；如需分布式可换 Redis（本期不新增依赖）。
2. **TTL 内数据可能陈旧**：导入/采集/审核后如要求立即刷新，请调用 `invalidate_dataset_stats_cache()` / `invalidate_harvest_stats_cache()`；当前导入脚本可选调用。
3. **未重启 backend**：新代码已 docker cp 并通过独立测试，live 进程待下次重启生效。
4. **索引创建成本**：`CREATE INDEX` 在大表上可能锁写；当前表规模小，启动期间执行可接受；超大表生产需改为 CONCURRENTLY + 独立迁移。
5. **harvest stats 缓存失效**：审核/回滚操作后最多 30s 陈旧；本轮未在全部 mutation 端点自动 invalidate，可后续按需补。
6. **X-Data-Cache** 仅用于诊断/优化验证，不影响既有 Data 契约。

---

## 7. 改动文件

```
backend/app/src/service/tongue_dataset_service.py          # dataset_stats TTL 缓存/深拷贝/invalidate
backend/app/src/controller/tongue_dataset_controller.py    # X-Data-Cache
backend/app/src/controller/knowledge_harvest_controller.py # harvest stats 30s 缓存 + X-Data-Cache
backend/app/src/common/config/prosgresql_config.py         # PERF_INDEX_STATEMENTS 启动幂等索引迁移
backend/tests/test_perf_api_cache.py
docs/perf-api.md
```

未改前端/Lead 文件/compose；未新增依赖；未重启 backend。

# 每日知识自动采集（P3）

> 包：`backend/app/src/knowledge_harvest/`；API：`/api/v1/admin/knowledge-harvest`；
> 调度：Celery beat 每日 03:00；CLI：`backend/scripts/run_knowledge_harvest.py`。
> 测试：`backend/tests/test_knowledge_harvest.py`（34 用例，离线 fixture，容器内全绿）。

## 1. 结论与实测（2026-11-21 容器内 dry-run / 一次真实批次）

| 来源 | 类型 | 分级 | 许可 | auto_apply | dry-run 抓取/新增 | 真实批次结果 |
|---|---|---|---|---|---|---|
| `openfda_drug_labels` | openFDA drug label API | A（low） | public-domain | ✅ 自动 | 10 / 10 | 5 新增自动 apply → drug_labels，0 失败 |
| `who_fact_sheets` | WHO fact sheets 列表页 | B（medium） | CC BY-NC-SA 3.0 IGO | ❌ 待审 | 10 / 10 | 5 新增 → staging pending |
| `natcm_policies` | 国家中医药管理局列表页 | C（high） | gov-site（版权归原站） | ❌ 待审 | 10 / 10 | 5 新增 → staging pending |
| 合计 | — | — | — | — | **30 / 30，0 错误** | 15 新增：5 applied + 10 pending |

- 真实批次：`batch_id=harvest-20261121-031905-d4db71`，run 状态 `success`，staging：`openfda_drug_labels=applied 5`、`who= pending 5`、`natcm= pending 5`；`knowledge_harvest_cursors` 三个来源游标均已写入。
- 去重实测：同参数再次 dry-run → `fetched 15 / new 0 / duplicates 15`（staging 内 dedup_hash 命中）。
- 失败隔离实测：首次 openFDA 日期区间返回 500 时自动降级为「无日期过滤」查询并成功（错误/降级路径均有测试覆盖）。
- API/controller 由聚合器 `clinical_safety_router.py` 的 `_DOMAIN_MODULES` 预留加载（模块存在即注册），本轮按约定未重启后端，因此**路由在下次后端重启后生效**；测试用独立 FastAPI include 验证了 401/403/200 与审核生命周期。

## 2. 来源与版权边界

1. **openFDA drug labels（A 级，自动应用）**
   - 端点：`GET https://api.fda.gov/drug/label.json`，参数 `search=effective_time:[起+TO+止]&sort=effective_time:desc&limit=N`；日期区间 500 时自动退化为仅 `sort/limit`。
   - 解析：`set_id / effective_time / openfda.generic_name|brand_name|manufacturer_name / indications_and_usage / dosage_and_administration / warnings / adverse_reactions / contraindications / drug_interactions`。
   - 入库：`drug_labels`（source=openfda，按 `source+label_id` upsert），`content_type=drug_label`。
   - 许可：美国联邦政府作品，public domain；仍需保留来源与 set_id。
2. **WHO fact sheets（B 级，人工审核）**
   - 端点：`GET https://www.who.int/news-room/fact-sheets`，只解析标题/链接/slug；**不抓正文**（避免全文版权风险）。
   - 入库（审核通过后）：`health_topics`（source=`WHO-harvest`，topic_type=`factsheet`，content 仅摘要/标题，url 指回 WHO）。
   - 许可：CC BY-NC-SA 3.0 IGO（署名-非商业-相同方式共享）；审核通过时保留原链接与署名。
3. **NATCM 政策（C 级，仅标题/链接/摘要片段）**
   - 端点：`GET http://www.natcm.gov.cn/`，解析列表页中含「政策/通知/公告/办法/意见/规划/标准/条例/规定/方案/解读」的标题、链接、日期、摘要片段。
   - 入库：仅 `knowledge_staging` 标记 `approved/review_only`（`applied_target=review_only`），**不落业务表**；引用/转载须按版权归原站处理。
   - 许可：gov-site，版权归原站；仅存元数据与链接，不抓全文。

## 3. 流水线

`run_harvest(sources=None, dry_run=False, max_items_per_source=50, triggered_by="api", fetcher=None)`

1. 读取 `knowledge_harvest_cursors`（每源增量游标）与 `knowledge_staging.dedup_hash`（历史去重集合）；
2. 逐源抓取（httpx：超时 20s、重试 3 次、请求间限速 0.5s），解析为 `HarvestItem`；
3. 去重：`sha256(source:external_id)`，无 external_id 时退化为 `source:归一标题`；批内 + 历史 staging 双重去重；
4. 分级写入 staging：A 级 `auto_approved` → 立即 apply；B/C 级 `pending` 等待人工审核；
5. A 级 apply 成功后可选用 `vector_apply.apply_vectors`（task-90；模块缺失/返回非 awaitable/失败均降级不阻塞）；
6. 写 `knowledge_harvest_runs`（batch/status/stats/source_results/errors）、更新 cursor；
7. 单源失败只记 `errors`，其余来源继续（status: success/partial/failed）。

`dry_run=True` 时只读取游标/去重集合与抓取解析，**不写 staging/run/cursor**，返回同样的报告结构。

## 4. API（管理员）

prefix `/api/v1/admin/knowledge-harvest`；鉴权 Bearer JWT + `accounts.account_type == admin`（未登录 401，非管理员 403）。

| 方法 | 路径 | 说明 |
|---|---|---|
| POST | `/run` | `{sources?, dry_run?, max_items}` 立即采集 |
| GET | `/runs` | 批次历史（limit/offset） |
| GET | `/staging` | 暂存条目（status/source/limit/offset） |
| POST | `/staging/{id}/approve` | `{reviewer,notes}` 审核通过并 apply（B/C 级） |
| POST | `/staging/{id}/reject` | 拒绝 |
| GET | `/stats` | 来源/状态/run 统计 + 游标 |

统一响应信封（`success_200/not_found_404/internal_error_500`）；控制器由 `clinical_safety_router._DOMAIN_MODULES` 自动聚合，**后端重启后生效**。

## 5. Celery 定时任务

- `app.src.worker.tasks.harvest_knowledge_task`：同步入口，`asyncio.run(run_harvest(...))`，`triggered_by=scheduler`；
- `register_beat_schedule()` 新增 `harvest-knowledge-daily`：每日 **03:00**（`HARVEST_HOUR/HARVEST_MINUTE` 可覆盖，timezone Asia/Shanghai）；
- 启动：`celery -A app.src.worker.celery_app worker` + `celery -A app.src.worker.celery_app beat`；
- 手动：`celery -A app.src.worker.celery_app call app.src.worker.tasks.harvest_knowledge_task`。

## 6. CLI / 运行方式

```powershell
# 只验证抓取/去重（不写库）
docker exec zhongyi-backend bash -c "cd /app && PYTHONPATH=/app /app/.venv/bin/python scripts/run_knowledge_harvest.py --dry-run --max-items 20"

# 真实采集（A 级自动应用，B/C 进入待审）
docker exec zhongyi-backend bash -c "cd /app && PYTHONPATH=/app /app/.venv/bin/python scripts/run_knowledge_harvest.py --sources openfda_drug_labels,who_fact_sheets --max-items 50"

# 报告落文件
... --dry-run --json /tmp/harvest-report.json
```

## 7. 测试

```powershell
docker cp backend/app/src/knowledge_harvest zhongyi-backend:/app/app/src/
docker cp backend/app/src/controller/knowledge_harvest_controller.py zhongyi-backend:/app/app/src/controller/
docker cp backend/tests/test_knowledge_harvest.py zhongyi-backend:/app/tests/
docker exec zhongyi-backend bash -c "cd /app && /app/.venv/bin/python -m unittest tests.test_knowledge_harvest -v"
```

覆盖：openFDA JSON 解析（字段/数组/空响应/hash）、WHO 列表解析（锚点/去重/绝对 URL）、NATCM 列表（政策过滤/日期/去重）、标题归一/HTML 去标签、来源注册表与分级/auto_apply、游标提取、pipeline dry-run（计数/批内去重/单源失败隔离/全失败/报告结构）、apply 降级（NATCM review_only/未知来源/向量导入缺失）、API 401/403/200 与审核生命周期（fake session）、Celery beat 注册与任务存在。

## 8. 局限与后续

1. **只存公开元数据/摘要**：WHO/NATCM 不抓正文；NATCM 不落业务表（版权边界）。临床指南必须人工审核后才可应用。
2. **B/C 审核工作台**：当前 API 提供 approve/reject；前端审核页由其他任务（P3 前端）接入。
3. **openFDA 日期区间 500**：已自动降级为无日期过滤查询（并记录在 run errors 之外的降级路径）；后续可改为「最近 N 天」多段窗口。
4. **增量游标**：WHO/NATCM 列表页无稳定时间戳时以「批次日期/外部 id」为游标；若站点改版需调整解析器（fixture 测试已锁定当前结构）。
5. **不可用依赖**：向量导入依赖 task-90 的 `vector_apply`；缺失时自动降级（日志 info）。

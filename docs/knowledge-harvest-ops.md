# 每日知识采集运维（knowledge harvest ops）

- 适用项目：`D:\DSH\zhongyi`（「灵动云医」）
- 验证脚本：`scripts\knowledge-harvest-verify.ps1`（PASS/FAIL/SKIP + 证据）
- 报告：`docs\knowledge-harvest-verify-report.md` / `.txt`
- 后端接口（task-89）：`/api/v1/admin/knowledge-harvest/*`（管理员角色）

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\knowledge-harvest-verify.ps1
```

## 1. 数据源与许可

| source_id | 内容 | license / risk | 自动应用 |
|---|---|---|---|
| `openfda_drug_labels` | FDA 药品说明书（公开数据） | public-domain / A 级 | 是（auto_approved → apply） |
| `who_fact_sheets` | WHO 事实清单标题+摘要+链接 | CC BY-NC-SA / B 级 | 否（人工审核） |
| `natcm_policies` | 国家中医药管理局政策标题+链接+摘要 | gov-site 版权归原站 / C 级 | 否（人工审核，仅 review_only） |

原则：只存**公开摘要与链接**，不整篇转载受版权保护的正文；B/C 级必须人工审核后 apply；NATCM 无匹配表时 `applied_target=review_only`（仅登记审核结论）。

## 2. 每日调度

- Celery beat 每日 **03:00（Asia/Shanghai）** 触发 `harvest_knowledge_task`；`HARVEST_HOUR` / `HARVEST_MINUTE` 可覆盖；
- 需单独运行 beat：`celery -A app.src.worker.celery_app beat`；worker 消费队列即可；
- 调度检查：`knowledge-harvest-verify.ps1` 在容器内 import `app.src.worker.tasks` 并断言 `beat_schedule` 含 harvest 任务（缺失记 FAIL）。

## 3. 手动运行

```bash
# 容器内 dry-run（不落库），验证抓取与去重
docker exec zhongyi-backend sh -c "cd /app && /app/.venv/bin/python scripts/run_knowledge_harvest.py --dry-run --max-items 5"
# 指定来源正式运行
docker exec zhongyi-backend sh -c "cd /app && /app/.venv/bin/python scripts/run_knowledge_harvest.py --sources openfda_drug_labels who_fact_sheets"
```

API：

```
POST /api/v1/admin/knowledge-harvest/run  {sources?, dry_run?, max_items?}
GET  /api/v1/admin/knowledge-harvest/runs
GET  /api/v1/admin/knowledge-harvest/staging?status=&source=&limit=&offset=
POST /api/v1/admin/knowledge-harvest/staging/{id}/approve {reviewer, notes}
POST /api/v1/admin/knowledge-harvest/staging/{id}/reject  {reviewer, notes}
GET  /api/v1/admin/knowledge-harvest/stats
```

## 4. 审核流程

1. 每日运行后查看 `GET /staging?status=pending`；
2. A 级（openFDA）自动 approved 并 apply 到 `drug_labels`（可选向量 upsert）；
3. B/C 级（WHO/NATCM）人工审核：
   - approve → apply（WHO → `health_topics` source=WHO-harvest；NATCM → review_only）；
   - reject → 状态 rejected，不进入知识库；
4. 审核动作带 reviewer/notes，可追溯；审核记录与 staging 生命周期可查。

## 5. 监控指标

- `GET /stats`：runs 数、staging 总数/待审数、各来源新增/去重/错误；
- 每日 run 记录（`knowledge_harvest_runs`）：fetched / new / duplicates / errors / duration；
- 告警建议：连续 2 天 run 失败或 errors>0、pending 积压 >500、单源 0 新增超 3 天。

## 6. 回滚

- **staging 未应用**：直接 reject；
- **已 auto-apply（openFDA）**：按 `set_id` 删除/回退对应 `drug_labels` 记录（脚本/dry-run 预览后执行），向量按 point id 删除；
- **WHO/NATCM 已审核应用**：按 staging 记录 `applied_target`/external_id 定点删除；
- 所有回滚操作应写审计事件，保留 staging 记录（不硬删）。

## 7. 盘点与验证

- `scripts/data-inventory.ps1`：统计 `knowledge_harvest_runs` / `knowledge_staging` / `knowledge_harvest_cursors` 行数与按 source 分布；
- `scripts/smoke-test.ps1`：新增 harvest stats/staging 探针（admin token；未部署 INFO skip）；
- `scripts/ci.ps1`：probes `harvest=ok/skip`；
- `scripts/knowledge-harvest-verify.ps1`：管理员登录、stats、dry-run 抓取数、runs 含 batch、staging 过滤、approve/reject、非管理员 401/403、beat 配置、临床 recall 回归、前端页面。

## 8. 局限

- 采集为确定性解析 + 增量去重，不是完整爬虫；站点改版或限流会导致单源失败（不影响其他源）；
- WHO/NATCM 只存摘要与链接，不能替代原文阅读；
- 自动应用仅限 A 级公开数据；任何临床指南必须人工审核；
- 评测/回归只保证规则集与既有能力不被破坏，不代表内容临床有效性。

## 9. 实测结果（2026-11-21 11:25，P3 后端部署后）

```
12 passed, 0 failed, 0 skipped, 12 checks -> Knowledge harvest: PASS (exit 0)
```

| 检查 | 实测证据 |
|---|---|
| admin login | 200（token 209） |
| harvest stats | 200，keys=sources/staging/runs/cursors |
| dry-run | batch=harvest-20261121-032455-586158，**fetched=15 / new=0**（全部去重命中已有 staging） |
| runs 列表 | 200，包含真实 run batch=harvest-20261121-032507-92adcf（dry-run 不持久化，脚本补一次 max_items=1 的真实 openFDA 采集验证） |
| staging 列表/过滤 | items=15、pending=9；`?status=pending&source=openfda_drug_labels` 200 |
| approve | 200（NATCM 条目 → review_only/applied） |
| reject | 200（条目 → rejected） |
| 非管理员 | demo token 访问 stats → **403** |
| Celery beat | worker/tasks.py 含 harvest-knowledge-daily 配置（BEAT_KEYS 检查通过；beat 服务随下次重建启动） |
| 临床 recall 回归 | triage emergency recall=1.0（≥0.95，未下降） |
| 前端 | /admin/knowledge-harvest 200 |

配套：
- `smoke-test.ps1` **44/44 PASS**（新增 harvest stats/staging 探针，admin token）；
- `ci.ps1 -NoBuild` **6/6 PASS**（container unittest 1628 OK skipped=10；probes 含 `harvest=ok`）；
- `data-inventory.ps1`：`knowledge_harvest_runs=3`、`knowledge_staging=15`、`knowledge_harvest_cursors=3`，并按 source 输出 staging 分布；
- 报告：`docs/knowledge-harvest-verify-report.md/.txt`。

### 9.1 契约适配记录

- approve/reject 路径参数为 `{item_id}`（不是 {staging_id}），脚本按 OpenAPI 模板动态替换；
- **dry-run 不写入 runs 历史**：为满足「runs 列表包含该 batch」，脚本在 dry-run 后补一次 `sources=[openfda_drug_labels], max_items=1` 的真实采集（A 级公开数据，去重后通常 0 新增），再用其 batch 验证 runs 列表；
- stats 返回 keys=sources/staging/runs/cursors（脚本记录原始 keys 作为证据）；
- 非管理员返回 403（脚本同时接受 401/403）。

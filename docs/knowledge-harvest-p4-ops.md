# P4 知识采集运维增强（新源 / 冲突 / SLA / 回滚）

- 适用项目：`D:\DSH\zhongyi`（「灵动云医」）
- 验证脚本：`scripts\knowledge-harvest-verify.ps1`（P4 扩展；PASS/FAIL/SKIP + 证据）
- 报告：`docs\knowledge-harvest-p4-verify-report.md` / `.txt`（同内容副本：`docs\knowledge-harvest-verify-report.*`）
- 后端：`/api/v1/admin/knowledge-harvest/*`（管理员角色）；P4 由 task-93 提供

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\knowledge-harvest-verify.ps1
```

## 1. P4 新增来源

| source_id | 内容 | license / risk | 审核策略 |
|---|---|---|---|
| `pubmed_recent` | PubMed 近期文献（标题/摘要/链接，E-utilities） | PubMed/NLM metadata+abstract，需署名 / medium | B 级，人工审核后 apply |
| `clinicaltrials_gov` | ClinicalTrials.gov 研究（NCTId/标题/状态/干预/更新日期） | public-domain / low | B 级，人工审核 |
| `medlineplus_whatsnew` | MedlinePlus 健康新闻（标题/链接/日期） | public-domain / low | B 级；健康新闻默认不作为自动知识，避免噪声 |

原有源：`openfda_drug_labels`（A 级自动）、`who_fact_sheets`（B 级）、`natcm_policies`（C 级）。

## 2. 去重与冲突

- **重复**：标题归一化 Jaccard ≥0.8 或 dedup_hash 命中 → `status=duplicate`、`duplicate_of` 记录被重复条目，不重复入库；
- **疑似冲突**：同 `source+external_id` 但内容 hash 变化，或同标题不同来源且推荐口径相反（推荐/不推荐/禁用/可用）→ `conflict_status=suspected`，`conflict_detail` 记录差异摘要，必须人工审核；
- 可选向量近邻（`find_near_duplicates`）存在时辅助判定，失败降级不影响主流程。

## 3. 审核 SLA

- pending 条目写 `review_due_at`：B 级 +48h、C 级 +72h（`HARVEST_REVIEW_SLA_B_HOURS` / `HARVEST_REVIEW_SLA_C_HOURS` 可覆盖）；
- `GET /staging?overdue=true` 查询逾期待审；`GET /stats` 返回 `overdue_pending` 与 `conflicts`；
- 建议告警：逾期 > 20 条或冲突 > 50 条时通知管理员。

## 4. 失败告警

- `HARVEST_ALERT_WEBHOOK` 配置时：run 状态为 failed/partial 或 errors 非空 → POST JSON（batch/status/errors/stats）；
- 未配置 webhook → 写日志与审计事件；
- 单源失败隔离：其他源继续执行，run 记录 per-source errors。

## 5. 回滚

- apply 成功时写 `rollback_payload`（目标表/主键/旧值/是否新建）与 `applied_version`；
- `POST /staging/{id}/rollback`：删除新建记录或恢复旧值，可选调用 `rollback_vectors(point_ids)` 删除向量，写审计 `harvest.rollback`，状态置 `rolled_back`；
- 回滚后该条目不再作为知识使用；如需重新应用，需重新审核/采集；
- 权限：仅管理员；非管理员返回 401/403。

## 6. 监控指标

- `GET /stats`：`overdue_pending`、`conflicts`、按源 pending、today_new/today_auto_applied、last_run_*、cursors；
- `data-inventory.ps1`：`knowledge_staging` 按 status / conflict_status 分布、overdue 数、duplicate 数；
- `runs` 历史：每源 fetched/parsed/new/duplicates/pending/auto_applied/applied/failed；
- 告警建议：单源连续 3 天 0 新增、run failed、overdue 积压、conflicts 突增。

## 7. 许可与边界

- PubMed 仅存 metadata+abstract（需署名，不整篇转载）；ClinicalTrials.gov 与 MedlinePlus 为 public-domain，但仍遵守来源条款；
- WHO（CC BY-NC-SA）与 NATCM（gov-site）只存摘要与链接，人工审核后按 target 应用；
- 所有采集内容为参考信息，不是诊疗标准；临床决策需医生判断。

## 8. 验证命令

```powershell
# 全量（含原 12 项 + P4 项）
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\knowledge-harvest-verify.ps1
# 单独 dry-run 指定新源
docker exec zhongyi-backend sh -c "cd /app && /app/.venv/bin/python scripts/run_knowledge_harvest.py --sources pubmed_recent clinicaltrials_gov medlineplus_whatsnew --dry-run --max-items 3"
```

## 9. 实测结果（2026-11-21 12:04，P4 后端部署后稳定窗口）

```
19 passed, 0 failed, 2 skipped, 21 checks -> Knowledge harvest: PASS (exit 0)
报告：docs/knowledge-harvest-p4-verify-report.md/.txt（同时写 knowledge-harvest-verify-report.*）
```

| P4 检查 | 实测证据 |
|---|---|
| stats P4 字段 | 200，keys 含 `overdue_pending`、`conflicts`、`conflicts_confirmed`、`pending_by_source`、`today_new`、`last_run_*` |
| 新源 pubmed_recent | dry-run HTTP 200，**fetched=3**，无 errors |
| 新源 clinicaltrials_gov | dry-run HTTP 200，**fetched=3**，无 errors |
| 新源 medlineplus_whatsnew | dry-run HTTP 200，**fetched=3**，无 errors |
| 全源 dry-run | batch=harvest-20261121-040336-1b6edc，**fetched=30 / new=12** |
| staging overdue 过滤 | `?overdue=true` 200 |
| staging conflict 过滤 | `?conflict_status=suspected` 200 |
| rollback | openFDA applied 条目 POST rollback → 200，`status=rolled_back`、`target=drug_labels`、`vector_rolled_back=0` |
| rollback 非管理员 | demo token → **403** |
| staging 列表 | items=20、pending=0 → approve/reject 记 SKIP（无可审条目；dry-run 不落库） |
| runs 列表 | 200，包含真实 run batch=harvest-20261121-040420-8b0f63 |
| 非管理员 stats | 403 |
| Celery beat | worker/tasks.py 含 harvest-knowledge-daily 配置（beat 服务随下次重建启动） |
| 临床 recall 回归 | triage emergency recall=1.0（≥0.95，未下降） |
| 前端 | /admin/knowledge-harvest 200（source_hint=false：新源名称在前端 bundle 中，SPA 首屏 HTML 不含；页面由 CDP 验收） |

配套：
- `smoke-test.ps1` **46/46 PASS**（新增 harvest stats P4 字段 + staging P4 过滤探针）；
- `ci.ps1 -NoBuild` **6/6 PASS**（container unittest **1695 OK (skipped=46)**、smoke 46/46、probes 含 `harvest=ok`、`harvest-p4=ok`）；
- `data-inventory.ps1`：`knowledge_harvest_runs=13`、`knowledge_staging=42`、`knowledge_harvest_cursors=5`、**staging_duplicates=11**、**staging_overdue=0**，并按 status/conflict_status/source 输出分布。

### 9.1 契约适配与说明

- rollback 只能作用于带 `rollback_payload` 的 **applied** 条目：历史 applied 条目（P4 修复前产生）无 payload，无法回滚；脚本按 applied 列表逐个尝试，并补一次 `openfda_drug_labels max_items=20` 真实采集（A 级自动 apply 会写 payload），成功后回滚该新条目（干净回收，不残留）；
- `approve/reject` 在 pending=0 时按设计 SKIP（dry-run 不落库）；Lead 侧实测 approve NATCM→review_only 已通过；
- `medlineplus_whatsnew` 健康新闻为 B 级待审，不会自动进入知识库（避免噪声）；
- 前端 source_hint 在首屏 HTML 为 false，属 SPA 资源分离；页面可访问性由 CDP 截图验收。

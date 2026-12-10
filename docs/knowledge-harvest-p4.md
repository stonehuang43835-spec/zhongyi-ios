# 每日知识采集增强（P4）

> 在 P3 `docs/knowledge-harvest.md` 基础上的增强：3 个新来源、Jaccard/冲突检测、审核 SLA、
> 失败告警、apply 回滚、可选 LLM 抽取、API 过滤/统计扩展。
> 代码：`backend/app/src/knowledge_harvest/`；API `/api/v1/admin/knowledge-harvest`；
> 测试：`backend/tests/test_knowledge_harvest_p4.py`（44 用例；P3 34 用例回归通过）。

## 1. 真实 dry-run（backend 容器，2026-11-21，不写库）

`--sources pubmed_recent,clinicaltrials_gov,medlineplus_whatsnew --dry-run --max-items 8`

| 来源 | 抓取 | 新增 | 去重 | 说明 |
|---|---|---|---|---|
| `pubmed_recent` | 8 | 7 | 1 | esearch + esummary；1 条与历史标题 Jaccard≥0.8 判重 |
| `clinicaltrials_gov` | 8 | 8 | 0 | API v2 studies，按 LastUpdatePostDate 倒序 |
| `medlineplus_whatsnew` | 8 | 8 | 0 | What's New 列表标题/链接/日期 |
| 合计 | **24** | **23** | **1** | status=success，errors=0，alert 未触发（无错误） |

同时验证了 task-94 的向量近邻去重：dry-run 中 `find_near_duplicates` 正常调用（Qdrant 200）。

## 2. 新增来源（均 B 级待审，不自动入库）

| source_id | 端点/解析 | 许可 | 风险 | 内容 |
|---|---|---|---|---|
| `pubmed_recent` | E-utilities `esearch.fcgi` + `esummary.fcgi`；解析 pmid/title/pubdate/journal/authors/doi | PubMed/NLM（metadata+abstract，署名） | medium | 仅标题/摘要/链接，不抓全文，不自动入库 |
| `clinicaltrials_gov` | `https://clinicaltrials.gov/api/v2/studies?query.term=&pageSize=&sort=LastUpdatePostDate:desc`；解析 NCTId/title/status/conditions/interventions/lastUpdate/phase | public-domain | low→medium（B 级审核） | 试验信息需人工确认 |
| `medlineplus_whatsnew` | `https://medlineplus.gov/whatsnew/` 列表；标题/链接/日期 | public-domain | low→medium（B 级） | 健康新闻不自动入库，避免噪声 |

- 增量：cursor 由 payload 的 `last_update/date/pubdate` 或 citations 日期提取；每源独立游标，失败隔离。
- 环境变量：`HARVEST_PUBMED_TERM`（默认重点疾病+治疗/指南）、`HARVEST_CT_TERM`（默认传统中医药）。

## 3. 去重 / 冲突 / SLA

- **去重**：`dedup_hash = sha256(source:external_id)` 命中 → duplicate；否则标题归一后 **Jaccard≥0.8** 判重；
  重复项写 `knowledge_staging` 且 `status=duplicate`、`duplicate_of=<原记录 id/hash>`，不应用、不计数为新。
  可选向量近邻：`vector_apply.find_near_duplicates(text, threshold)` 存在则调用，失败降级。
- **冲突**：
  - 同 source+external_id 且已应用版本内容指纹变化 → `conflict_status=suspected`，`conflict_detail.type=update`；
  - 跨源标题相近（Jaccard≥0.6）但推荐/禁用表述相反（推荐/可用/有效 vs 不推荐/禁用/避免…）→
    `conflict_detail.type=recommendation_conflict`，需人工审核；
  - 其余 `conflict_status=none`。
- **SLA**：pending 条目写 `review_due_at` = 创建时间 + **B 48h / C 72h**；
  env `HARVEST_REVIEW_SLA_B_HOURS`/`HARVEST_REVIEW_SLA_C_HOURS` 覆盖；A 级自动无 SLA。
- **统计**：run report 与 `/stats` 增加 `conflicts`、`overdue_pending`；staging 支持
  `?overdue=true&conflict_status=suspected&status=pending`。

## 4. 失败告警

`HARVEST_ALERT_WEBHOOK` 配置时，run `status=failed/partial` 或 errors 非空 → POST JSON
`{event,batch_id,status,stats,errors,finished_at}`；未配置时写 WARNING 日志（审计）。告警失败不阻塞采集。

## 5. apply / 回滚

- apply 成功时写 `rollback_payload = {target, pk, created, old, applied_version, vector_point_ids}`
  与 `applied_version`（内容指纹前 16 位）；新建记录可回滚删除，更新记录回滚恢复旧字段。
- `POST /api/v1/admin/knowledge-harvest/staging/{id}/rollback`：按 rollback_payload 删除/恢复 PG 记录，
  可选调用 `vector_apply.rollback_vectors(point_ids)` 回滚向量点（缺失/失败降级），
  staging `status=rolled_back`，审计日志 `audit action=harvest.rollback`。
- 各新来源（pubmed/clinicaltrials/medlineplus）与 NATCM 同属「人工审核后才可应用」：
  审核通过时 `applied_target=review_only`（不落业务表），与 P3 口径一致。

## 6. 可选 LLM 抽取（默认关闭）

- 仅 `HARVEST_LLM_EXTRACT=true` 时启用；调用 OpenAI 兼容接口（`HARVEST_LLM_BASE_URL/API_KEY/MODEL`）；
- 只允许抽取 `{category,keywords,evidence_quote}`，**禁止生成结论**；
- `evidence_quote` 必须能在原文（标题+摘要+payload 文本）中匹配（忽略空白/大小写），否则整条丢弃；
- 失败/未配置 → 返回 skipped 并降级到确定性解析。

## 7. API 扩展

| 方法 | 路径 | 变化 |
|---|---|---|
| GET | `/staging` | 新增 `overdue`、`conflict_status` 过滤；返回 `review_due_at/conflict_status/conflict_detail/duplicate_of/applied_version/rollback_payload` |
| GET | `/stats` | 新增 `overdue_pending`、`conflicts`（保留 P3 的 sources/staging/runs/cursors/today 指标） |
| POST | `/staging/{id}/rollback` | 回滚已应用条目（PG 删除/恢复 + 可选向量回滚） |

控制器仍由 `clinical_safety_router._DOMAIN_MODULES` 自动加载，**后端重启后生效**；测试用独立 FastAPI include。

## 8. 测试

```powershell
docker exec zhongyi-backend bash -c "cd /app && /app/.venv/bin/python -m unittest tests.test_knowledge_harvest_p4 -v"
# 44 tests OK（三源 fixture 解析、Jaccard、冲突、SLA/env、告警 mock、pipeline dry-run、rollback、LLM 引用校验、API 401/200）
docker exec zhongyi-backend bash -c "cd /app && /app/.venv/bin/python -m unittest tests.test_knowledge_harvest -v"
# P3 34 tests OK（回归）
```

## 9. 局限

1. 新来源只存公开元数据/摘要/链接，不抓全文；PubMed 摘要需遵守 NLM 署名要求。
2. Jaccard 对短标题/中文标题有阈值敏感性（默认 0.8；跨源冲突检测用 0.6），误报需人工审核确认。
3. 回滚只覆盖本系统 apply 的记录；外部站点更新/删除不回滚。
4. LLM 抽取默认关闭，未接入业务默认链路。
5. 向量近邻/回滚依赖 task-94 的 `vector_apply` 新函数；缺失时自动降级。

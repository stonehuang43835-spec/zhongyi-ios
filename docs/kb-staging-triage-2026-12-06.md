# 知识库 overdue staging 分诊清单（2026-12-06）

## 总览

- 初始 overdue pending：**139 条**
- 三轮保守分诊拒绝：**51 条**
- 当前剩余：**88 条**

| 来源 | 剩余 | 摘要 <100 字 | 处理建议 |
|---|---:|---:|---|
| `pubmed_recent` | 65 | 0 | 保留 staging，按 10% 抽检后再决定是否入库；不做批量自动上线 |
| `pubmed_case_reports` | 20 | 0 | 保留 staging；病例报告只作研究/学习材料，不能当普适证据 |
| `who_fact_sheets` | 3 | 3 | 保留 staging；补齐摘要/链接后再审，WHO 内容需保留署名与许可 |

## 已拒绝的 51 条

- 17 条 `natcm_policies`：政策/新闻，不是临床或康养知识，不进入公共医学库；
- 25 条 `pubmed_recent`：摘要 <100 字或社论/勘误，缺乏可审核实质信息；
- 9 条 `pubmed_case_reports`：摘要 <100 字，仅标题不足以审核。

## 分诊规则

1. 政策/新闻/社论/勘误：拒绝；
2. 摘要 <100 字且无实质内容：拒绝；
3. 病例报告：保留但标注“个案，不作普适证据”；
4. WHO：保留，必须带署名/许可；
5. 任何条目不得无来源、无许可证、营销软文、伪科学、个体化诊断/处方、个人数据；
6. 不无差别 reject，保留研究价值。

## 复核方式

```sql
SELECT source, count(*), count(*) FILTER (WHERE length(summary)<100) AS thin
FROM knowledge_staging
WHERE status='pending' AND review_due_at < now()
GROUP BY source ORDER BY 2 DESC;
```

管理 API：`GET /api/v1/admin/knowledge-harvest/staging?status=pending&overdue=true`。

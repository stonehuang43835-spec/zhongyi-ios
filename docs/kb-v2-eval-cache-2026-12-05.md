# 知识库“快准”优化记录（2026-12-05）

## 1. 生产索引评测基线

脚本：`backend/scripts/eval_kb_v2_prod.py`  
方法：只读生产索引，从 `docs` 抽样 498 篇（classic/topic/case），用 title + heading + 正文前 24–30 字生成查询；关闭 dense/rerank/cache，测**词法 + 快路径**基线。

```
docs       500
hit@1      0.9780
hit@5      0.9980
MRR        0.9873
citation_coverage  1.0000
expected_cited     0.9980
p50        101.98 ms
p95        411.37 ms
```

> 同一脚本连续运行时 p95 在 179–411ms 间波动（宿主负载/FTS 冷页），hit 指标稳定；
> 引用覆盖 100%，期望文档被正确引用 99.8%。

未命中样本：1 条 case（`TCMCPD-Visit000055`）被拒答；整体 0.2% miss。

> 这是“生产索引分布”的自动生成查询，不是真实用户问题集；真实分布仍需另建 500 题人工集。

## 2. Redis 跨进程缓存

- 位置：`knowledge_service.search_classics_v2/search_medical_v2/search_knowledge_v2`
- key：kind + query + collections/kinds/limit/space/member + `index_version`
- TTL：300s；命中返回 `debug.cache="redis"`
- 失效：索引版本变化自动失效；Redis 不可用自动跳过
- 实测（容器内）：
  - 首次 `太阳病提纲`：263.1ms（miss）
  - 第二次：**0.48ms**（redis）
  - 返回标题一致

## 3. 真实问询运营基线

脚本：`backend/scripts/eval_kb_v2_real.py`  
数据：从生产 `messages` 抽样 **500 条真实 user 问询**（不落原文/PII，只输出聚合），走 generic 词法+实体快路径，关闭 dense/rerank/cache。

```
n            500
empty        16 (3.2%)
abstained    16 (3.2%)
citation_coverage 1.0
p50          41.34 ms
p95         180.53 ms
top kinds    classic 1383, case 643, syndrome 84, topic 65, disease 35
```

> 这是**运营基线**，不是相关性准确率：真实问询没有人工标注，因此这里只看空结果/拒答/引用覆盖/延迟。
> 500 条中有部分是个人化问题，generic 路径不代表完整聊天链路。

## 4. 首次 medical 冷查询预热

- `life_span` 启动后台任务 `warmup_kb_v2_common()`，不阻塞启动；
- 预热 5 个高频医学查询，进进程内 + Redis 缓存；
- Redis v2 TTL 从 300s 提高到 1800s（索引版本变化仍自动失效）；
- 实测重启后：
  - `消渴有哪些证型`（collections=tcm_diseases）：首次 **3.27ms**（`cache=redis`），第二次 0.35ms；
  - 之前的冷首次约 463.6ms–1.9s；预热命中后降到毫秒级。
- 说明：预热只覆盖 5 个固定高频词，其他首次 medical 查询仍可能走 dense/rerank。

## 5. rerank 尾延迟 A/B

脚本：`_scratch/kb_docx/diag_rerank_ab.py`（20 条病证标题查询，启用 dense+rerank）

| 方案 | hit@1 | hit@5 | p50 | p95 | 跳过 rerank |
|---|---:|---:|---:|---:|---:|
| 全部 rerank | 0.95 | 1.0 | 2066.9ms | 2432.0ms | 0 |
| 实体 top 高置信跳过 | 1.0 | 1.0 | 41.7ms | 1132.3ms | 15/20 |

策略：`KB_V2_RERANK_SKIP_ENTITY_TOP=true`，要求 fused top1 是实体、与第二名相对 margin ≥0.25；否则仍走原 rerank。
生产 `消渴有哪些证型`：rerank 0ms，总 463.6ms，top1 疾病卡不变。

> 这是 20 条合成病证查询，不是真实用户集；默认开启后仍需真实长尾/多跳复核。

## 6. 公共 contextual chunk 离线 A/B

脚本：`backend/scripts/eval_public_context_ab.py`  
方法：抽样 300 篇 topic/case/disease，在 `/tmp` 建 320 字子块 + 标题/章节上下文的临时 FTS；对比整篇 FTS，不写生产索引。

| 查询方式 | chunk hit@1 | chunk hit@5 | chunk MRR | full hit@1 | full hit@5 | full MRR |
|---|---:|---:|---:|---:|---:|---:|
| 标题+章节+摘要 | 0.9767 | 1.0 | 0.9864 | 0.9933 | 1.0 | 0.9961 |
| 仅正文片段 | 0.2600 | 0.4100 | 0.3112 | 0.9767 | 1.0 | 0.9878 |

**结论：不默认上线公共 parent-child/contextual chunk。**  
在正文片段查询上，320 字子块召回显著低于整篇 FTS（hit@5 0.41 vs 1.0）；整篇文档保留上下文，更适合当前古籍/专题/医案。  
如果后续要做，必须先解决“子块聚合/父块回填”的召回策略，不能只切块。

## 7. L1 parent-child

- 子块约 320 字召回，父块约 900 字返回；
- `private_knowledge_chunks.parent_text` 保存父块；
- 查询结果 120s LRU 缓存，保存/删除自动失效；
- 实测 2000+ 字笔记 → 9 个子块，检索返回 900 字父块；
- 纯函数测试 6 条通过。

## 8. 本轮未做/边界

- **公共库仍是整篇文档级索引**，没有 320/900 分块；公共 parent-child 需要新增 chunk 表和重建索引，留到评测证明需要时再做。
- **没有本地 reranker 权重**；已用“高置信实体 top 跳过”减少尾延迟，但非实体查询仍走外部 bge-reranker（约 1.2s）。
- 真实用户问题集、端到端引用正确率、多轮/多跳仍未评测。
- Android 私库页 i18n 已覆盖中文字面量，但未做真机验证。

## 9. 下一步

1. 用真实用户问题建 500 题集，比较缓存前后/快路径开关；
2. 有本地 cross-encoder 后做 top 20 rerank A/B；
3. 评测通过后再决定公共 contextual/parent-child；
4. Redis 命中率、P95 接入监控。

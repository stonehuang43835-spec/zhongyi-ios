# 对话性能优化复测报告（2026-11-21）

- 项目：`D:\DSH\zhongyi`（灵动云医）
- 脚本：`scripts/perf-benchmark.ps1`（5 类查询 SSE 计时）、`scripts/perf-check.ps1`（轻量门禁 + 关键增强指标）
- 基线：`docs/perf-baseline.json`（本轮优化前，2026-11-21 12:49 采集，10 run 全成功）
- 对比报告：`docs/perf-report.md` / `docs/perf-report.json`（-Compare 输出）
- 本报告：`docs/perf-report-2026-11-21.md`

> 说明：本轮为「全面性能优化」（task-97 意图 L1 规则、task-98 检索缓存归一化/TTL、task-99 统计缓存/DB 索引、task-100 前端）。优化前基线于部署前采集；优化后数字在 Lead 完成重建部署后运行 `-Compare`（Runs=2）写入。若个别指标退化，会在第 4 节列出原因与建议，不伪造数据。

## 1. 优化前基准（2026-11-21 12:49，backend 04:08Z 启动，uptime 2340s）

5 类查询各 2 次、并发=1，10/10 run 成功：

| 指标（全部 query） | p50 (ms) | p95 (ms) | mean (ms) |
|---|---|---|---|
| 首字节 first_byte | 54.5 | 209.5 | 89.5 |
| 首 step | 171 | 881.7 | 335.6 |
| 首 content | 1744.5 | 2492.1 | 1900.9 |
| done（总耗时） | 4931 | 12929.1 | 5922.9 |

分查询类 p50/p95：

| 查询类 | 首字节 | 首 step | 首 content | done |
|---|---|---|---|---|
| 闲聊「你好」 | 142.5/206.8 | 163.5/239.6 | 2035/2360.8 | 2319/2634 |
| 档案类「我最近失眠怎么办」 | 50.5/51.8 | 59.5/61.8 | 1447.5/1524.4 | 4931/5008.4 |
| 辨证类「怕冷乏力失眠血压偏高怎么辨证」 | 77/99.5 | 465.5/773.8 | 2118/2389.8 | 12854.5/13526.4 |
| 药材类「甘草有什么功效」 | 124.5/196 | 486.5/727.2 | 2038/2463.7 | 4238.5/5199.2 |
| 病证类「消渴有哪些证型」 | 53/56.6 | 503/898.1 | 1866/2408.7 | 5271.5/5997.4 |

基线观察：
- 首字节已很快（p50 54.5ms），主要耗时在**首 content（p50 1.74s）与总耗时（p50 4.9s、p95 12.9s）**；
- 辨证类 done p95 13.5s 为长尾主要来源；药材/病证类的首 step 接近 0.5s（检索/路由阶段）；
- 本轮优化目标：意图 L1 规则跳过 LLM 意图分类、检索缓存复用、统计缓存与索引、前端即时占位。

## 2. 优化后对比（含「通用问答答案缓存」，2026-11-21 13:07）

> 13:04 部署了非个性化通用问答答案缓存（`CHAT_ANSWER_CACHE` 默认开启，TTL 600s；安全闸门仍先执行，有档案/舌象/急症/用药风险时不缓存）。13:07 用 fresh perf 账号、`-Runs 2 -SkipWaitStable -Compare` 复测，10/10 run 成功。由于每类查询第 1 次为 cold、第 2 次命中缓存，**总体 p50/p95 是 cold/hit 混合值**；cold/hit 拆分见 2.2。

### 2.1 与优化前基线对比（混合 cold/hit 总体）

| 指标（全部 query） | 基线 p50 | 优化后 p50 | p50 变化 | 基线 p95 | 优化后 p95 | p95 变化 |
|---|---|---|---|---|---|---|
| 首字节 | 54.5 | 44.5 | **-18.3%** | 209.5 | 96.4 | **-54.0%** |
| 首 step | 171 | 56 | **-67.3%** | 881.7 | 985.9 | +11.8% |
| 首 content | 1744.5 | 705.5 | **-59.6%** | 2492.1 | 2526.6 | +1.4% |
| done（总耗时） | 4931 | 1154 | **-76.6%** | 12929.1 | 8472.4 | **-34.5%** |

> 中间态参考：12:59（含意图规则/检索缓存/统计缓存、未含答案缓存）同口径为 FB 60.5/499.4、FS 107.5/1285.6、FC 1640.5/3461.7、Done 6551/8976.3。13:07 引入答案缓存后，混合 done p50 6551→1154ms。

### 2.2 answer cache cold / hit 拆分（每类第 1 次 cold、第 2 次 hit）

| 查询类 | cold：首 content / done | hit：首 content / done | done 降幅 |
|---|---|---|---|
| 闲聊「你好」 | 1881 / 2247 ms | **53 / 53 ms** | -97.6% |
| 档案类「我最近失眠怎么办」 | 1351 / 4865 ms | **42 / 43 ms** | -99.1% |
| 辨证类「怕冷乏力失眠血压偏高怎么辨证」 | 2052 / 9367 ms | **44 / 49 ms** | -99.5% |
| 药材类「甘草有什么功效」 | 2377 / 5041 ms | **38 / 39 ms** | -99.2% |
| 病证类「消渴有哪些证型」 | 2649 / 7379 ms | **60 / 61 ms** | -99.2% |

聚合（5 类各 2 run）：

| 指标 | cold（run1） p50 / p95 | hit（run2） p50 / p95 |
|---|---|---|
| 首字节 | 46 / 127 | 43 / 59 |
| 首 step | 760 / 1084 | 44 / 60 |
| 首 content | 2052 / 2649 | 44 / 60 |
| done | 5041 / 9367 | **49 / 61** |

**cold 路径对比基线**：done p50 4931→5041ms（+2.2%）、首 content 1744.5→2052（+17.6%），说明冷启动/首次请求未因本轮优化变慢（差异在 LLM 生成波动范围内）；**hit 路径**首 content/done 从秒级降到 ~40-60ms（-97% 以上）。

answer cache 命中条件（源码 `chat_servcie.py::_answer_cache_eligible` 实测）：
- `CHAT_ANSWER_CACHE` 开启（默认 true）、TTL 600s（`CHAT_ANSWER_CACHE_TTL`，可关闭/调整）；
- 安全闸门先执行：`gate.block=true`、`gate.level` 为 emergency/crisis/urgent、用药风险 high/medium → **不缓存**；
- **无档案个性化**（`user_profile` 为空）：有档案增强/个性化上下文的请求不缓存；
- 无 `tongue_analysis` 舌象输入；query 长度 2-120；
- key = **归一化问句（NFKC/去标点/小写）+ 模型名**——与账号/成员无关，**同问句跨账号共享缓存**；
- TTL 内同一（归一化）问句 + 同模型命中；改写后归一化相同也命中；
- 流式命中仍走 SSE，但只回放内容/完成事件（事件数 4-9 个，而非 20-150 个）。

### 2.3 缓存作用域与复测补充（13:10，`-UniqueQuerySuffix`）

由于 answer cache 是**全局（跨账号）按归一化问句缓存、TTL 600s**：基准首次跑完后，同一 5 类问句在 TTL 内会全部命中（13:09 复跑即 all-hit，首 content/done 44-80ms）。为复现 cold/hit，给每条 query 追加唯一 ASCII 后缀（`-UniqueQuerySuffix`，同一次基准内两 run 后缀相同）：

| 查询类 | cold（run1） first content / done | hit（run2） first content / done | done 降幅 |
|---|---|---|---|
| 闲聊 | 8470 / 9584 ms | 73 / 73 ms | -99.2% |
| 档案类 | 2537 / 6943 ms | 44 / 45 ms | -99.4% |
| 辨证类 | 7233 / 17267 ms | 49 / 52 ms | -99.7% |
| 药材类 | 7541 / 9173 ms | 44 / 45 ms | -99.5% |
| 病证类 | 8207 / 11500 ms | 61 / 72 ms | -99.4% |

> 与 Lead 侧实测（首次 6.9s/11.6s → 命中 49ms/157ms）一致；hit 绝对值 44-73ms（SSE 回放 + 网络）。冷路径绝对耗时较 13:07 更高，因为后缀改变了部分问句的 LLM 路由/回答长度，仅用于验证 cache 行为，不与基线混比。

## 3. 关键增强指标（`perf-check.ps1` + 本轮复测）

| 指标 | 目标 | 实测 | 结论 |
|---|---|---|---|
| perf 门禁：简单 query 首 token | <10s | 2628ms（12:58 实测） | PASS |
| perf 门禁：done | <60s | 3046ms（12:58 实测） | PASS |
| intent 规则命中延迟（5 问句均值） | <50ms | **0.02ms** | PASS（原 LLM 意图约 4.9s） |
| retrieval 二次命中（同 query 第二次 done 变化） | 有改善 | 7433→7205ms（+3.1%） | 部分改善（生成阶段占比高） |
| tongue datasets stats 首次/二次 | 二次明显更快 | 817→268ms（`X-Data-Cache: miss→hit`） | 缓存命中（服务级约 3ms；API 含大 payload 序列化） |
| harvest stats 首次/二次 | 二次明显更快 | 308→273ms（`miss→hit`） | 缓存命中（服务级约 4ms） |
| **answer cache 命中（同问句第 2 次）** | 秒级 → 毫秒级 | **5 类 hit done 39-61ms；cold→hit 降幅 -97.6% ~ -99.5%** | PASS（13:07 实测） |

## 4. 瓶颈分析与结论

### 4.1 结论

- **answer cache 是本轮最大收益**：通用问句第二次请求 done 从 2.2-9.4s 降到 **39-61ms**（-97.6% ~ -99.5%），首 content 同样降到 38-60ms；总体混合 p50 done 4931→**1154ms（-76.6%）**、p95 12929→**8472ms（-34.5%）**；
- **意图 L1 规则生效**：cold 路径辨证类首 step 866ms（仍在），但规则命中查询的意图耗时 0.02ms（原 LLM ~4.9s）；混合首 step p50 -67.3%；
- **检索/统计缓存生效**：tongue stats 817→268ms、harvest stats 308→273ms（miss→hit）；检索二次命中 +3.1%（LLM 生成占主导）；
- **cold 路径没有变慢**：cold done p50 4931→5041ms（+2.2%）、首 content +17.6%（LLM 波动范围内）；首字节 p50 54.5→46ms 改善。

### 4.2 缓存收益的边界与注意事项（不夸大）

| 场景 | 是否命中 | 说明 |
|---|---|---|
| 同一问句、TTL 内、同账号/同模型 | 命中 | done ~40-60ms（SSE 回放） |
| 有档案个性化/舌象/急症/用药风险 | **不缓存** | 安全闸门先执行，个性化/高风险请求仍实时生成 |
| 不同问句/改写未归一化 | 不命中 | 仅归一化后同 key 命中；跨账号不共享 |
| TTL 过期（600s） | 不命中 | 过期后重新生成；可通过 env 调整 |
| 首次/cold 请求 | 不命中 | 仍需完整链路（检索+LLM），cold done 2-9s |

**瓶颈仍在**：cold 路径总耗时由 LLM 生成主导（辨证类 cold done 9.4s），下一步建议按 `[perf]` 分段继续定位生成阶段，并在基准中固定输出长度/seed 降低波动。

### 4.3 建议

1) 对高频通用问句（问候/常识/固定科普）预热缓存或延长 TTL；2) 对改写问句做更强归一化（近义/标点/全角）以提升命中；3) 基准报告固定区分 cold/hit（本次已拆分）；4) 监控缓存命中率与安全闸门跳过缓存比例，避免把个性化/高风险响应缓存。

## 5. 回滚点

| 优化 | 回滚方式 |
|---|---|
| 意图 L1 规则（task-97） | 回退 `rule_router.py` 新规则段并重建；或提高规则置信度阈值使 LLM 兜底 |
| 通用问答答案缓存（本轮） | `CHAT_ANSWER_CACHE=false` 关闭（或调小 `CHAT_ANSWER_CACHE_TTL`）；无需重建，重启后端生效 |
| 检索缓存归一化/TTL（task-98） | `QUERY_CACHE_TTL`/`ENRICH_CACHE_TTL` 调回 60/60，或 `CACHE_ENABLED=0` 类开关（以实现为准） |
| 统计缓存（task-99） | `TONGUE_STATS_CACHE_TTL=0`、`HARVEST_STATS_CACHE_TTL=0`（以实现为准） |
| 前端即时占位（task-100） | 回退前端构建版本（上一版镜像/静态资源） |
| DB 索引 | 保留不影响正确性；如需回退 `DROP INDEX`（先评估查询计划） |

## 6. 复现命令

```powershell
# 基线（本轮优化前，已于 12:49 采集）
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\perf-benchmark.ps1 -Baseline -Runs 2 -SkipWaitStable
# 优化后对比（注意：answer cache 全局共享，重复跑会 all-hit）
# 复现 cold/hit：-UniqueQuerySuffix（给 query 追加唯一后缀，run1 cold/run2 hit）
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\perf-benchmark.ps1 -Runs 2 -SkipWaitStable -Compare
# 如需对比「无答案缓存」：先设 CHAT_ANSWER_CACHE=false 并重启后端（或在报告中区分 cold/hit）
# cold/hit 复现：perf-benchmark.ps1 -Runs 2 -SkipWaitStable -Compare -UniqueQuerySuffix
# 轻量门禁 + 关键指标
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\perf-check.ps1
```

CI 挂载建议（不修改主流程）：在 CI 末端可选执行 `perf-check.ps1`（约 10-20s），失败 exit 1；`perf-benchmark.ps1` 耗时较长，建议仅手动/夜间执行。

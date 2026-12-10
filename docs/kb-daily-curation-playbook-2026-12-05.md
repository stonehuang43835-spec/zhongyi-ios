# 康养知识库每日采集与审核 Playbook（2026-12-05）

## 目标

每日向公共知识库补充**可追溯、可审核、可回滚**的康养/医学/护理知识；不追求“抓得最多”，优先补安全底线和覆盖缺口。  
“网络第一康养知识库”是长期目标，不是一次抓取；不得用未授权/不可信内容充数。

## 最高优先级：空白/严重不足先补

用户 2026-12-05 明确：**空白或严重不全的领域要第一时间补全**，不能按周慢慢等，也不能重复已有古籍。

- 每日至少推进一个空白/严重不足领域；
- 优先顺序：护理/居家照护、急症红旗、用药安全、现代指南、检验参考区间/危急值、中成药、膳食营养、运动康复、睡眠心理、妇儿老年、民族医药、中药安全；
- 能安全入库的当天入库；需审核的当天建好来源/摘要/待审 staging；来源不足的当天写清阻塞，不硬凑；
- 周主题只是补充，遇到空白领域可随时插队。

## 每次运行必须读

1. `docs/kb-coverage-gaps-2026-12-05.md`
2. `docs/kb-source-registry-2026-12-05.md`
2. 本 Playbook
3. `docs/kb-v2-2026-12-04.md`（索引与检索约束）
4. `AGENTS.md`、`zhongyi-agentic/AGENTS.md`（发布/审查/安全规则）

## 可用基础设施

- 采集/暂存/审核：`knowledge_harvest_runs`、`knowledge_staging`、`knowledge_harvest_cursors`
- CLI：`backend/scripts/run_knowledge_harvest.py`
- 现有来源：openFDA、WHO Fact Sheets、NATCM（只标题/链接）、PubMed、ClinicalTrials.gov、MedlinePlus
- 索引重建：`backend/scripts/build_kb_v2_index.py`
- 健康检查：`https://tend.ldityun.com/api/v1/knowledge/health`
- 生产部署：`_scratch/deploy_backend_fix.py` / `_scratch/deploy_private.py`（密码只用 `DEPLOY_PASS`，不落盘）

## 每日流程（最长 45 分钟）

### 1. 盘点（5 分钟）

- 查生产 health：docs/entities/relations、index_version；
- 查 harvest 最近批次：成功/失败/待审数量；
- 选 **1 个主缺口 + 1 个护理/安全小项**，不贪多。

### 2. 采集（15 分钟）

- 只选有明确许可/公开领域的来源；
- 先 `--dry-run --max-items 20`，检查标题/来源/许可/去重；
- 正式跑 `run_knowledge_harvest.py --once --max-items 30 --sources ...`；
- 记录 batch_id、source、新增/重复/拒绝数；
- 不抓付费墙、不绕 robots/登录/验证码；B/C 级只存标题/摘要/链接。

### 3. 审核与入库（10 分钟）

- A 级（openFDA/公开领域 API）可自动通过，但必须抽样 10% 核对；
- B/C 级进入 `knowledge_staging`，**不自动上线**；有医师/药师审核才 apply；
- 护理操作/药物剂量/急症红旗必须人工复核，不得由模型单独批准；
- 每条必须有 `source/url/license/retrieved_at/dedup_hash`；
- 拒绝：无来源、许可证不明、营销软文、伪科学、个体化诊断/处方、涉个人数据。

### 4. 索引与回归（10 分钟）

- 如 apply 了新数据：按现有流程重建 `kb_v2` 索引；
- 健康检查 200，docs 不异常下降；
- 跑 `eval_kb_v2_prod.py` 或至少 20 条冒烟；空结果/引用不退化；
- 失败立即回滚，不把半成品留在生产。

### 5. 报告（5 分钟）

写入 `docs/kb-daily/YYYY-MM-DD.md`：

- 今日主题/来源/batch_id；
- 新增/重复/待审/拒绝/上线数量；
- 抽检结论、风险与回滚点；
- 明日优先缺口；
- 未做/阻塞，不写“已验证”除非真的验过。

## 护理知识质量门槛

每条护理知识必须包含：

1. 适用场景/人群；
2. 可执行步骤（但高风险操作注明由专业人员执行）；
3. 禁忌/停止条件；
4. **何时必须就医/呼叫 120**；
5. 来源、许可证、更新日期；
6. 不替代医生诊疗的边界说明。

优先补：跌倒、误吸/噎食、压疮、导管、给药核对、感染、失禁、失智走失、临终/哀伤、照护者负担。

## Token 成本控制（2026-12-07 实测）

每日批次最大的成本不是“生成本身”，而是**翻译调用次数 + 推理模型隐藏 reasoning tokens**。实测（`deepseek-v4-flash`，同一中文主题）：

| 调用 | prompt | completion | 其中 reasoning | 合计 |
|---|---:|---:|---:|---:|
| 生成 3 条中文主题（未关 thinking） | 305 | 2,581 | **1,881** | 2,886 |
| 生成 3 条中文主题（`thinking: disabled`） | 279 | 751 | **0** | 1,030 |
| 翻译 1 条→英文（关 thinking） | 329 | 325 | 0 | 654 |
| `qwen-mt-plus` 翻译 1 条→英文 | 352 | 350 | 0 | 702 |
| `gpt-4.1-mini` 翻译 1 条→英文 | 423 | 312 | 0 | 735 |
| `qwen3.5-flash` 翻译 1 条→英文 | 334 | 5,980 | **5,649** | 6,314 |

结论与硬规则：

1. **所有批量生成/翻译请求必须显式 `thinking: {"type": "disabled"}`**；不关 thinking 时 reasoning 可占 completion 的 70%+。
2. 生成用 `deepseek-v4-flash` + 关 thinking 即可，不必换更贵模型；`qwen3.5-flash` 这类默认推理模型不适合批量翻译。
3. 翻译优先 `deepseek-v4-flash`；`qwen-mt-plus` 用量接近，是否更便宜需按网关单价确认，未确认前不盲切。
4. **按语言分层，不追求每天 9 语种全量**：新主题每天 en/th/vi；id/ms/fil 每周一次；km/lo/my 每月小批次（20–30 条）。已有全量覆盖不重复翻译。
5. 低资源语种可只翻 title/summary，content 回退中文（API 已支持回退），等有真实用户请求再补全文。
6. 每次调用打印 `LLM_USAGE`（prompt/completion/reasoning），日报记录当日 token 总量；设 `BULK_LIMIT` / `TRANSLATE_LIMIT` 硬上限。
7. 同一主题不重复翻译：按 `(topic_id, language)` 去重；内容变更才重译。

## 周主题轮换

- 周一：急症红旗 / 护理安全
- 周二：现代指南 / 慢病管理
- 周三：营养 / 膳食 / 食养
- 周四：运动 / 康复 / 睡眠 / 心理
- 周五：用药安全 / 中药安全 / 药物相互作用
- 周六：民族医药 / 古籍医案补缺
- 周日：质量复盘 / 去重 / 版本治理 / 评测

## 合规红线

- 不把付费期刊、未授权教材、医院内部规范全文入库；
- 不伪造来源、DOI、指南编号、统计百分比；
- 不采集用户私库/个人健康数据；
- 不生成诊断、处方、停药/换药指令；
- 不擅自发布 APK/HAP，不改线上清单；发布必须用户明确批准并走门禁；
- 不写密码/token/密钥到文件或报告。

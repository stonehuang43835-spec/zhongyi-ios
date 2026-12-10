# 临床检索扩展：古籍向量续跑 + 医案 / 指南 / 中成药

> 目标：在已完成的「病证/西医」检索之外，继续把三类临床知识接进对话：
> **TCMCPD 医案**、**WHO 指南**、**CPM 中成药**；同时修复古籍大扩容后**剩余约 1.8 万段
> 古籍未能向量化**的问题，使 `tcm_classics` 从 25,034 提升到约 43k。
>
> 约束：只改脚本/`knowledge_service`/工具/handler/tests/docs；不改前端、compose；不重建镜像。

---

## 1. 一句话结论

| 问题 | 结论 |
|---|---|
| 古籍向量为什么停在 25k | `import_ancient_books.py` 先 `ordered[:vector_limit]` 再过滤已存在 point → 每轮取到的都是前 2 万条（已全部存在）→ 永远 0 新增 |
| 修复 | 先 scroll 出已存在 point_id → 在**未向量化候选**上应用 `--vector-offset/--vector-limit` → 单轮 `--vector-limit 0` 即可续跑剩余全部 |
| 新集合 | `tcm_cases`（医案）、`western_guidelines`（指南）、`cpm`（中成药），bge-m3 1024 维 Cosine，幂等 uuid5 |
| 新工具 | `tcm_case_lookup(query)`、`guideline_lookup(query)`、`cpm_lookup(name)`（只读，加入 `MEDICAL_TOOLS`） |
| 对话接入 | 命中 医案/指南/中成药 意图词 → 检索并注入 system prompt；steps 标注 `医案检索: 命中N` / `指南检索: 命中N` / `中成药检索: 命中N` |
| 降级 | 表/集合未就绪、embedding/rerank 失败、无结果 → steps 降级 + 普通回答继续，不报错 |

---

## 2. 古籍向量续跑修复

### 2.1 问题

```python
# 旧逻辑（错误）：
candidates = ordered[:vector_limit]        # 永远取前 20000 条
todo = [row for row in candidates if point_id(row) not in existing_ids]
# 前 20000 条已全部向量化 → todo 恒为空 → vectors_upserted=0
```

### 2.2 修复（`select_vector_candidates` 纯函数）

```python
todo_all = [row for row in ordered if point_id(row["id"]) not in existing_ids]  # 先排除已存在
remaining = todo_all[offset:]                                                   # 再 offset
todo = remaining[:limit] if limit > 0 else remaining                            # 再 limit
```

- 新增 `--vector-offset N`（在未向量化候选中跳过前 N 条，便于分段跑）；
- `--vector-limit 0` 表示本轮处理全部剩余（旧默认 20000 保留）；
- 统计新增 `vectors_available` / `vectors_offset`；`vectors_skipped_existing` 只统计本源候选；
- 逐批 upsert，容器重启后重复执行自动从剩余段落续跑（幂等 point id）。

### 2.3 续跑命令

```bash
docker cp backend/scripts/import_ancient_books.py zhongyi-backend:/app/scripts/
docker exec -e PYTHONPATH=/app -w /app zhongyi-backend /app/.venv/bin/python \
  scripts/import_ancient_books.py --vector-only --vector-limit 0 \
  --pg-dsn postgresql://zhongyi:zhongyi_2026@postgres:5432/zhongyi_db --no-register

# 分段跑（可选）：
#   --vector-limit 5000 --vector-offset 0 / 5000 / 10000 ...
```

真实数据：优先级典籍候选 **38,156 段**，其中已存在 **20,005 段**，剩余 **18,151 段**；
续跑后 `tcm_classics` 最终点数见 §9 实测（目标 ~43k）。

---

## 3. 新集合与 schema

### 3.1 `tcm_cases`（医案，来源 `medical_records`）

| payload | 说明 |
|---|---|
| `type` | `case` |
| `name` | `case_title`（无则 case_code/id） |
| `content` | `医案：标题；用户：58岁、女；主诉：…；现病史：…；症状：…；舌脉：…；辨证：…；治法：…；方药：…；结果：…；来源：…` |
| `case_id` / `syndrome` / `prescription` | 结构化字段（便于后续过滤） |

### 3.2 `western_guidelines`（指南，来源 `guideline_docs`）

| payload | 说明 |
|---|---|
| `type` | `guideline` |
| `name` | `title` |
| `content` | `指南：标题；机构：WHO；年份：2021；主题：hypertension；摘要：…；推荐：…` |
| `organization` / `year` / `topic` / `url` | 结构化字段 |

### 3.3 `cpm`（中成药，来源 `cpm_medicines`）

| payload | 说明 |
|---|---|
| `type` | `cpm_medicine` |
| `name` | 中成药名 |
| `content` | `中成药：六味地黄丸；分类：补益剂；成分：…；功能主治：…；用法用量：…；禁忌：…；注意：…；批准文号：…` |
| `category` / `approval_number` | 结构化字段 |

- 向量：bge-m3 1024 维 Cosine；
- point id：`uuid5(NS, "collection|type|name")`，幂等；
- payload 索引：`type` / `name`（keyword）。

---

## 4. 构建 / 增量

脚本：`backend/scripts/import_clinical_vectors.py`（复用 `import_medical_vectors.py` 的
embedding / upsert / `--skip-existing` 能力）。

```bash
docker cp backend/scripts/import_medical_vectors.py zhongyi-backend:/app/scripts/
docker cp backend/scripts/import_clinical_vectors.py zhongyi-backend:/app/scripts/

# 全量（前置数据就绪后）
docker exec -e PYTHONPATH=/app -w /app zhongyi-backend /app/.venv/bin/python \
  scripts/import_clinical_vectors.py \
  --pg-dsn postgresql://zhongyi:zhongyi_2026@postgres:5432/zhongyi_db --only all

# 单集合 / 续跑 / 预览
... --only cases --limit 500
... --only all --skip-existing
... --only all --dry-run
```

参数：`--only all|cases|guidelines|cpm`、`--limit`、`--batch-size`、`--concurrency`、
`--rebuild`、`--skip-existing`、`--dry-run`；表不存在会打印 `[skip]` 并继续。

---

## 5. 检索与对话接入

`knowledge_service.search_medical_terms(collections=[...])` **无需改动**即可检索新集合
（集合名由调用方传入）；默认集合仍为 `tcm_diseases + western_medical`，
新增常量 `CLINICAL_COLLECTIONS = ("tcm_cases", "western_guidelines", "cpm")`。

general handler 意图门控（`_medical_retrieval_targets`）：

| 意图词（节选） | 集合 | steps 标签 |
|---|---|---|
| 医案 / 病例 / 案例 / 病案 / 相似病例 / 验案 | `tcm_cases` | `医案检索: 命中 N 条（来源: Qdrant tcm_cases）` |
| 指南 / 临床指南 / 推荐 / 共识 / 规范 / 标准治疗 | `western_guidelines` | `指南检索: 命中 N 条（来源: Qdrant western_guidelines）` |
| 中成药 / 中成 / 丸 / 颗粒 / 口服液 / 胶囊 / 糖浆 / 膏方 | `cpm` | `中成药检索: 命中 N 条（来源: Qdrant cpm）` |

- 多意图问题会同时检索多个集合（如「眩晕的医案、指南推荐和中成药」）；
- 检索结果按集合分节注入 system prompt，并标注来源与免责声明；
- 医案/指南/中成药均为文献或公开资料摘要，**不构成诊疗建议**；
- 同时命中工具意图时，还可由 tool-calling 调用对应工具进一步查结构化记录。

---

## 6. 工具（medical_tools.py）

| 工具 | 输入 | 数据源 | 返回 |
|---|---|---|---|
| `tcm_case_lookup` | `query`（症状/证型/标题） | `medical_records`（只读 SELECT） | `items[{case_title, chief_complaint, symptoms, syndrome, prescription, outcome, source}]` |
| `guideline_lookup` | `query`（疾病/主题） | `guideline_docs`（只读） | `items[{title, organization, year, topic, summary, recommendations, url}]` |
| `cpm_lookup` | `name` | `cpm_medicines`（只读） | `items[{name, category, ingredients, functions, indications, dosage, contraindications, warnings, approval_number}]` |

- 只读，不写库；表不存在/DB 异常 → `{"ok": false, "error": "...尚未导入..."}`；
- 未命中 → `{"ok": true, "found": false, "count": 0, "hint": ...}`；
- `cpm_lookup` 支持「向量集合 → 标准名 → PG」兜底（中成药别名/简称）；
- 工具执行前后通过 `on_step` 实时 SSE 展示（见 `docs/tool-streaming.md`）。

---

## 7. 降级矩阵

| 故障点 | 行为 |
|---|---|
| 医案/指南/中成药表尚未导入（task-54/55 未完成） | import 脚本 `[skip]`；检索未命中 → steps 降级；工具返回 `ok=false` 说明未导入 |
| Qdrant 集合不存在（404） | 该集合返回空，其他集合结果照常 |
| embedding/rerank 失败/超时 | 返回 `[]` 或回落向量分；steps 标注降级，普通回答继续 |
| 医学检索超时（`RAG_MEDICAL_TIMEOUT` 6.5s） | 取消检索，steps 降级 |
| 工具 DB 异常 | 结构化错误 ToolMessage，tool-calling 继续 |
| 古籍续跑中容器重启 | 重复执行 `--vector-only` 自动跳过已存在 point 续跑 |

---

## 8. 测试

```bash
docker cp backend/tests/test_clinical_retrieval.py zhongyi-backend:/app/tests/
docker cp backend/tests/test_medical_tools.py zhongyi-backend:/app/tests/
docker exec zhongyi-backend sh -c \
  'cd /app && /app/.venv/bin/python -m unittest tests.test_clinical_retrieval tests.test_medical_tools -v'
```

- `test_clinical_retrieval.py`（21 条）：古籍续跑候选选择（回归/offset/limit/all-existing）、
  三类文档构建、新集合检索（命中/404 降级）、handler 意图门控与 steps（医案/指南/中成药/
  多意图/空结果/异常/非临床）、工具注册；
- `test_medical_tools.py`（41 条）扩展：三个新工具的成功/未命中/表缺失/向量兜底路径。

实测：`Ran 62 tests ... OK`（两文件合计）。

---

## 9. 实测证据

### 9.1 古籍向量续跑结果

```
修复前：tcm_classics = 25,034 点（前 20,000 段已向量化，剩余全部跳过）
修复后：tcm_classics = 43,190 点  （新增 18,156 点 = 38,156 优先级候选 - 20,000 已存在）
最后一轮统计：
  vectors_available = 38,156
  vectors_skipped_existing = 32,229
  vectors_upserted = 5,927
  collection_points = 43,190
  vectors_skipped_sensitive = 0
```

多轮续跑期间容器被其他任务重启，重跑 `--vector-only` 自动从剩余段落继续（幂等 point id），
最终达到目标 ~43k。

### 9.2 新集合点数

| 集合 | 点数 | 来源 |
|---|---|---|
| `tcm_cases` | **12,900** | medical_records（TCMCPD 1.29 万就诊，task-54） |
| `western_guidelines` | **12** | guideline_docs（WHO IRIS，task-55） |
| `cpm` | **10** | cpm_medicines（CPM 样本，task-54） |

### 9.3 三问实测（用户账号，POST /api/v1/chat/generate stream=false）

**问：** `医案知识库里的记录能按证型检索吗，比如脾胃虚弱`

```
steps（节选）:
  医学病证库检索: 命中 3 条（来源: Qdrant tcm_diseases）
  医案检索: 命中 2 条（来源: Qdrant tcm_cases）
  工具调用: tcm_case_lookup(脾胃虚弱) -> 5 条
  工具 Agent 回答完成
回答（节选）:
  检索到 5 条医案：Visit000002（脾胃虚弱、食积不化，治则健脾和胃…）、
  Visit000066（肝肾阴虚、脾胃虚弱…）… 来源：中医医案库（TCMCPD v1.0），仅供学习参考。
```

**问：** `高血压指南有什么推荐`

```
steps（节选）:
  指南检索: 命中 1 条（来源: Qdrant western_guidelines）
  工具调用: guideline_lookup(高血压 指南 成人 治疗 推荐) -> 1 条
  工具 Agent 回答完成
回答（节选）:
  查到 WHO 2021 年《成人高血压药物治疗指南》：医生结合血压水平、心血管风险与检查结果
  判断何时开始药物治疗；生活方式管理（减盐/运动/体重/戒烟限酒）也重要；
  摘要未给出具体阈值，不替指南补数字；来源类型：指南，仅供参考。
```

**问：** `中成药知识库里有哪些颗粒剂？它们的禁忌是什么`

```
steps（节选）:
  中成药检索: 命中 5 条（来源: Qdrant cpm）
  工具调用: cpm_lookup(颗粒剂) -> 1 条
  工具 Agent 回答完成
回答（节选）:
  样本库返回清肺排毒颗粒：对本品或成分过敏者禁用；孕妇、哺乳期妇女、婴幼儿禁用；
  来源：中成药说明书样本库，仅供阅读参考。
```

> 注：tcm-diagnose 路由的「相似医案」还会复用 task-54 的辨证集成
> （steps: `已加载相似医案 N 例（TCMCPD 医案库）`），与本任务的通用对话检索互为补充。

---

## 10. 局限与后续

1. **数据依赖**：医案（TCMCPD 1.29 万就诊）、指南（WHO IRIS）、中成药（CPM 样本）由
   task-54/55 并行导入；数据未就绪时检索恒为空（steps 会标注降级），工具如实返回未导入。
2. **指南为英文 WHO 资料**：`western_guidelines` 内容以英文为主，中文提问依赖多语言
   embedding/rerank；且 WHO 指南不等同于中国本土诊疗指南，仅作参考。
3. **中成药为样本库**：CPM 完整库需向作者申请；当前 `cpm` 集合规模小，覆盖面有限。
4. **医案为文献抽取**：TCMCPD 来源 CC-BY-4.0，案例为文献记载，不代表当前临床标准。
5. **古籍追加向量仍走 APIYI embedding**：单轮 1.8 万段需数分钟至十几分钟；容器重启会中断，
   重跑自动续跑（幂等）。如遇内容安全拒绝会跳过并在 `vectors_skipped_sensitive` 统计。
6. **候选池**：新集合文档量远小于 ICD（万级），`search_medical_terms` 默认每集合取
   `max(top_n*6, 30)` 候选再 rerank，足够覆盖；后续数据量增大时可再调。

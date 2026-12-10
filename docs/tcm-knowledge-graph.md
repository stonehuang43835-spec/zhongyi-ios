# 中医知识图谱（Neo4j）

> 状态：已构建并接入检索。Neo4j 5.26 社区版（`zhongyi-neo4j`，bolt 7687 / 宿主 7644）；
> 全量 **7523 节点 / 12023 关系**；幂等重跑计数不变；只读 graph API 与 Agent handlers 已实测。

## 1. 数据来源与规模

| 来源（PostgreSQL `zhongyi_db`） | 行数 | 入图节点 |
| --- | --- | --- |
| `herbs` | 614 | `:Herb` 614（另有 20 个安全规则占位药材） |
| `prescriptions` | 1855 | `:Prescription` 1855 |
| `classic_texts` | 5034（伤寒论/金匮要略/温病条辨/神农本草经/脉经/黄帝内经-素问） | `:ClassicText` 5034 |
| safety engine 十八反/十九畏 | 6 组 + 12 组（72 对药） | `:Herb-[:INCOMPATIBLE_WITH]->:Herb` 144（双向） |

实测统计（构建脚本 `graph` 输出）：

```json
{
  "nodes": {"ClassicText": 5034, "Prescription": 1855, "Herb": 634},
  "relationships": {
    "CONTAINS": 8518, "MENTIONS": 3347,
    "INCOMPATIBLE_WITH": 144, "FROM_CLASSIC": 14
  },
  "node_total": 7523,
  "relationship_total": 12023
}
```

## 2. Schema

### 2.1 节点

| 标签 | 属性 | 唯一键 |
| --- | --- | --- |
| `:Herb` | `name, id(PG uuid), pinyin, nature, flavor, meridian, category, placeholder, origin?` | `name`（唯一约束） |
| `:Prescription` | `name, id(PG uuid), source, indication, category, syndrome` | `name`（唯一约束） |
| `:ClassicText` | `id(PG uuid), title, chapter, article_number, snippet(≤300字), snippet_key` | `id`（唯一）+ `(title, snippet_key)`（唯一） |
| `:Symptom` / `:Syndrome` | 若 PG 表有数据则建（当前为空，脚本自动跳过） | — |

> **为什么不用 `(title, article_number)` 做唯一约束**：`classic_texts.article_number`
> 绝大多数为空，Neo4j 唯一约束对 `null` 不生效，按该组合 MERGE 会导致每次构建重复建节点。
> 因此以 PG uuid 作为稳定键，另加 `(title, content哈希)` 唯一约束防重复。

### 2.2 关系

| 关系 | 方向 | 属性 | 说明 |
| --- | --- | --- | --- |
| `CONTAINS` | `(:Prescription)->(:Herb)` | `dosage` | 来自 `composition` JSON；只保留 herbs 表中真实存在的药名 |
| `FROM_CLASSIC` | `(:Prescription)->(:ClassicText)` | — | 方剂 `source` 匹配古籍 `title`，连到该书**代表性条文**（id 字典序最小，确定性） |
| `MENTIONS` | `(:ClassicText)->(:Herb)` | `count` | 条文内容包含药名（名称包含匹配） |
| `INCOMPATIBLE_WITH` | `(:Herb)->(:Herb)` | `rule`（十八反/十九畏）、`basis` | 来自 `tcm_safety_engine`，**双向各存一条** |

### 2.3 约束与索引（脚本自动创建，`IF NOT EXISTS`）

```cypher
CREATE CONSTRAINT herb_name_unique IF NOT EXISTS FOR (h:Herb) REQUIRE h.name IS UNIQUE;
CREATE CONSTRAINT prescription_name_unique IF NOT EXISTS FOR (p:Prescription) REQUIRE p.name IS UNIQUE;
CREATE CONSTRAINT classic_id_unique IF NOT EXISTS FOR (c:ClassicText) REQUIRE c.id IS UNIQUE;
CREATE CONSTRAINT classic_snippet_unique IF NOT EXISTS FOR (c:ClassicText)
  REQUIRE (c.title, c.snippet_key) IS UNIQUE;
CREATE INDEX classic_title_index IF NOT EXISTS FOR (c:ClassicText) ON (c.title);
```

## 3. 构建（幂等 MERGE）

脚本：`backend/scripts/build_tcm_kg.py`

```bash
# 只读计划（不连 Neo4j、不写入）
docker exec -w /app zhongyi-backend /app/.venv/bin/python scripts/build_tcm_kg.py --dry-run

# 全量构建（约 3–9s）
docker exec -w /app zhongyi-backend /app/.venv/bin/python scripts/build_tcm_kg.py

# 调试/抽样：每类主数据限 50 条、跳过 MENTIONS、调大批次
docker exec -w /app zhongyi-backend /app/.venv/bin/python scripts/build_tcm_kg.py \
  --limit 50 --no-mentions --batch-size 1000 --json
```

参数：

| 参数 | 说明 |
| --- | --- |
| `--dry-run` | 只读取 PG 并输出计划统计（herbs/prescriptions/classic_texts/CONTAINS/…） |
| `--limit N` | 每类主数据最多读取 N 条（0=全部，调试用） |
| `--batch-size N` | 每批 UNWIND 行数（默认 500） |
| `--no-mentions` | 跳过 `ClassicText-MENTIONS-Herb`（最耗时的一步） |
| `--json` | 只输出 JSON 统计（便于 CI/脚本消费） |

环境变量：`NEO4J_URI`（容器内 `bolt://neo4j:7687`）、`NEO4J_USER`、`NEO4J_PASSWORD`、
`NEO4J_DB`（默认 `neo4j`）；PG 连接复用后端 `POSTGRESQL_*` 配置。

### 3.1 dry-run 输出（实测）

```json
{
  "source": {"herbs": 614, "prescriptions": 1855, "classic_texts": 5034},
  "planned": {
    "herb_nodes": 614, "prescription_nodes": 1855, "classic_text_nodes": 5034,
    "contains": 8518, "from_classic": 14, "mentions": 3347,
    "incompatible_with": 144, "skipped_unknown_composition": 3519
  },
  "elapsed_seconds": 1.84
}
```

- `contains`：9537 条组成项中 **8518** 条命中 herbs 表；**3519** 条为脏数据
  （如「上三十一味」「为佐」「丁子香」等非标准药名/别名），已跳过并计数；
- `from_classic`：1855 首方剂中只有 **14** 首的 `source` 命中 6 部古籍书名
  （伤寒论 12、金匮要略 2），其余 source（备急千金要方/太平惠民和剂局方等）不在古籍库；
- `mentions`：5034 条条文中命中 3347 个「条文-药材」对；
- `incompatible_with`：72 对禁忌 × 2（双向）。

### 3.2 幂等性验证（实测）

| 次数 | 节点总数 | 关系总数 | 耗时 |
| --- | --- | --- | --- |
| 第 1 次 | 7523 | 12023 | 8.72s |
| 第 2 次（重跑） | 7523 | 12023 | 3.30s |

重跑不翻倍（MERGE 命中唯一约束），第二次更快（索引已建立）。

## 4. 检索工具 `kg_query.py`

文件：`backend/app/src/agent/kg_query.py`（只读 MATCH，无写操作）。

| 接口 | 说明 | 返回要点 |
| --- | --- | --- |
| `get_herb_relations(name, limit=10)` | 药材关联方剂 / 禁忌 / 古籍提及 | `herb, prescriptions[], incompatible[], classics[], counts{total}` |
| `get_prescription_detail(name, limit=20)` | 方剂组成药材 / 出处古籍 / 组成内禁忌 | `prescription, herbs[], classics[], conflicts[], counts{total}` |
| `get_incompatible(name, limit=20)` | 十八反/十九畏（双向存储的药材） | `items[{name, rule, basis}], counts{total}` |
| `graph_search(query, limit=10)` | 名称/别名匹配药材/方剂/古籍（打分排序） | `herbs[], prescriptions[], classics[], counts{total}` |
| `health(timeout=2.0)` | 图谱可用性/规模 | `{available, nodes, relationships, uri, database, error}` |

- **超时 3s**：`asyncio.to_thread` + `asyncio.wait_for`；超时/异常返回 `available=False`
  的空结构并写 WARNING（调用方无需 try/except）；
- **名称归一**：复用 `tcm_safety_engine.normalize_herb`（生甘草→甘草、制川乌→川乌…），
  药材未命中时自动用归一名再查一次；
- **纯函数**（可单测）：`normalize_name / match_score / rank_by_match /
  format_herb_context / format_prescription_context / relation_count`。

## 5. 只读 graph API（统一信封）

| 接口 | 说明 |
| --- | --- |
| `GET /api/v1/knowledge/graph/herb/{name}?limit=10` | 药材图谱关系 |
| `GET /api/v1/knowledge/graph/prescription/{name}?limit=20` | 方剂图谱关系 |
| `GET /api/v1/knowledge/graph/incompatible/{name}?limit=20` | 药材配伍禁忌 |

- 统一响应信封（`Code/Message/Data/Success`）；
- Neo4j 不可用/查询失败时**降级返回 200 + `Data.available=false`**，不阻断前端；
- 图谱未收录时返回 `available=true, herb/prescription=null`，message 提示未收录。

实测（`:7640`）：

```text
GET /api/v1/knowledge/graph/herb/甘草          -> HTTP 200 「甘草」图谱关系 14 条
  counts: {"prescriptions": 5, "incompatible": 4, "classics": 5, "total": 14}
  incompatible: 甘草反大戟 / 甘草反海藻 / 甘草反甘遂 / 甘草反芫花
GET /api/v1/knowledge/graph/prescription/桂枝汤 -> HTTP 200 「桂枝汤」图谱关系 5 条
  counts: {"herbs": 4, "classics": 1, "conflicts": 0, "total": 5}
  herbs: 大枣3枚 / 桂枝9g / 甘草6g / 生姜9g
GET /api/v1/knowledge/graph/incompatible/甘草   -> HTTP 200 「甘草」配伍禁忌 4 条
```

## 6. Agent 接入（herb / prescription handlers）

```text
用户提问 -> 意图实体 -> PG 只读检索 -> 古籍条文补充
        -> Neo4j 知识图谱关联（只读、3s 超时、失败降级）
        -> 图谱关系文本注入 LLM prompt（【Neo4j 知识图谱关联（只读交叉参考）】）
        -> LLM 组织回答（不可用时结构化知识输出，仍包含 KG 关联段落）
```

- herb handler：对命中药材 Top2（或实体药名）调 `get_herb_relations`；
  steps 追加 `Neo4j 知识图谱: 关联 N 条（方剂/禁忌/古籍提及）`；
- prescription handler：对 Top1 方剂调 `get_prescription_detail`；
  steps 追加 `Neo4j 知识图谱: 关联 N 条（组成/出处/禁忌）`，有组成内禁忌时再追加一条；
- 图谱查询异常：steps 标注 `Neo4j 知识图谱: 查询失败已降级（…）`，不影响原 PG/LLM 链路。

实测（容器内直接调用 handler，LLM 因环境 Key 缺失而走降级）：

```text
=== HERB steps ===
 - 药材知识检索: 命中 1 条（来源: PostgreSQL herbs 表）
 - 命中药材: 甘草
 - 古籍条文参考: 命中 5 条（来源: Qdrant 向量检索；伤寒论、神农本草经、金匮要略）
 - Neo4j 知识图谱: 关联 14 条（方剂/禁忌/古籍提及）
 - LLM 不可用，已降级为结构化知识输出: ...
answer contains KG section: True | 含「甘草反甘遂」: True

=== PRESCRIPTION steps ===
 - 方剂知识检索: 命中 3 条（来源: PostgreSQL prescriptions 表）
 - 命中方剂: 桂枝汤、乌头桂枝汤、枳实薤白桂枝汤
 - 古籍条文参考: 命中 5 条（来源: Qdrant 向量检索；伤寒论、金匮要略）
 - Neo4j 知识图谱: 关联 5 条（组成/出处/禁忌）
 - LLM 不可用，已降级为结构化知识输出: ...
answer contains KG section: True
```

## 7. 测试

`backend/tests/test_kg.py`（26 个测试，容器内全绿）：

- 构建脚本纯函数：`composition` 解析（list/dict/JSON/脏数据/去重）、十八反十九畏双向
  关系与总数为偶数、MENTIONS 计算、书名匹配、代表性条文确定性、计划统计；
- `kg_query` 纯函数：名称归一（别名/炮制名）、匹配打分（100/95/80/0）、排序截断、
  Prompt 格式化、关系计数；
- `kg_query` mock（patch `_run`，不连 Neo4j）：herb/prescription/incompatible/
  graph_search/health 正常路径、未收录、别名兜底、超时/异常降级；
- graph API（TestClient）：统一信封、关系数据（图谱可用时断言真实关系）、未知药材降级；
- 集成（Neo4j 不可达或未构建时 **skip**）：图谱规模 ≥1000、甘草关系（含甘草反甘遂）、
  桂枝汤组成 ≥4 味、graph_search 命中。

```bash
docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_kg -v
# Ran 26 tests ... OK
```

## 8. 性能与限制

**性能**

| 操作 | 实测 |
| --- | --- |
| 全量构建（首次） | ≈8.7s（PG 读取 1.8s + 13 批写入） |
| 全量构建（幂等重跑） | ≈3.3s |
| 单次 graph API 查询 | 毫秒级（甘草 4 类关系 < 100ms） |
| 检索超时 | 3s（超时降级为空，不影响回答） |

**限制与数据质量**

1. `composition` 脏数据 3519 条被跳过（非标准药名），未做别名/OCR 纠错；
2. `FROM_CLASSIC` 仅 14 条（多数方剂 source 不在 6 部古籍标题内），且连的是
   **代表性条文**而非精确出处条文（`article_number` 多为空，无法精确定位）；
3. `MENTIONS` 使用**名称包含**匹配，存在误报可能（如短药名出现在无关词中）；
   未做分词/同义词扩展，图谱药材节点也未合并 safety engine 的别名；
4. 图谱仅含 Herb/Prescription/ClassicText 三类节点（Symptom/Syndrome 表为空，
   `TREATS` 关系无数据可建）；
5. Neo4j 为社区版单机，无集群/备份策略；数据可随时重建；
6. 图谱为**知识关联/交叉参考**，不替代医生四诊合参与处方审核。

## 9. 重建与回滚

```bash
# 重建：直接重跑脚本（幂等；如需从头再来先清空）
docker exec -w /app zhongyi-backend /app/.venv/bin/python scripts/build_tcm_kg.py

# 清空图谱（保留约束；破坏性操作，按需手动执行）
# docker exec zhongyi-neo4j cypher-shell -u neo4j -p "$NEO4J_PASSWORD" \
#   "MATCH (n) DETACH DELETE n"
```

- 构建脚本与 `kg_query` 均为**只读 PG + 构建写 Neo4j**，不修改 PostgreSQL 数据、
  不改后端数据库 schema、不改 frontend/compose；
- 回滚：清空 Neo4j 图谱即可；Agent 与 API 会自动降级为空（`available=false`），
  不影响原有 PG/LLM 链路。

## 10. 排障

| 现象 | 排查 |
| --- | --- |
| graph API `available=false` | Neo4j 容器/端口；`NEO4J_*` 环境变量；msg 中 error |
| steps 显示「未命中关联（已降级为空）」 | 图谱是否已构建（`health()` 节点数 >0） |
| 构建脚本连不上 PG | 需在 backend 容器内运行（复用 `POSTGRESQL_*` 与网络） |
| `herbs` 节点多于 614 | 正常：安全规则里有 20 个不在 herbs 表的药材（如犀角/水牛角/朴硝），
以 `placeholder=true, origin='safety_rules'` 占位 |

# 西医知识①：MedlinePlus 健康主题 + WHO 疾病事实清单

> 目标：在中医知识库之外补西医科普层（健康主题/疾病事实清单），支撑「云医 = 中医 + 西医」的问答与检索。
> 脚本：`backend/scripts/import_western_topics.py`；服务/API：`backend/app/src/service/health_topic_service.py` + `backend/app/src/controller/knowledge_controller.py`。
> 模型：`backend/app/src/model/medical_models.py::HealthTopic`（表 `health_topics`）。

---

## 1. 结论速览（实测，2026-11-20）

| 来源 | 入库条数 | topic_type | 许可 | 风险 |
|---|---|---|---|---|
| MedlinePlus（NIH/NLM） | **2,033** | condition / wellness | Public Domain | low |
| WHO Fact sheets | **241** | factsheet | WHO 版权（CC BY-NC-SA 3.0 IGO） | medium |
| 合计 | **2,274** | — | — | — |

- data_sources 新增 2 条：`MedlinePlus 健康主题（NIH/NLM）`（dataset=topics, low, 2033）、`WHO Fact sheets（疾病事实清单）`（dataset=topics, medium, 241）。
- 幂等重跑：`inserted=0 / skipped=2033 / skipped=241`（content_hash 未变）。
- 正文规模：MedlinePlus 平均 2,252 字符（max 8,341）；WHO 平均 8,258 字符（max 15,001，234/241 含 Key facts）。

验证 SQL：

```sql
SELECT source, count(*) FROM health_topics GROUP BY source;      -- medlineplus 2033 / who 241
```

---

## 2. 数据源与许可

### 2.1 MedlinePlus（NIH/NLM）

- 入口：`https://medlineplus.gov/xml.html`（页面每天更新，最新压缩包形如
  `https://medlineplus.gov/xml/mplus_topics_compressed_YYYY-MM-DD.zip`，约 4.6MB）。
- 结构：根节点 `health-topics`（本次 `total=2033`），每个 `health-topic` 属性：
  `title / url / id / language / meta-desc`；子节点：`also-called`、`full-summary`（HTML）、
  `group`（可多个）、`see-reference`、`related-topic`、`mesh-heading`、`site` 等。
- 许可：**Public Domain**（NIH/NLM 美国联邦政府作品），可自由使用；仍建议标注来源。
- 内容：英文健康科普（疾病、症状、检查、治疗、健康生活），**非临床指南**。

### 2.2 WHO Fact sheets

- 入口：`https://www.who.int/news-room/fact-sheets`，索引页解析 `/news-room/fact-sheets/detail/<slug>` 详情页（本次 243 个链接，抓取成功率 242/242）。
- 详情页：`<h1>` 标题、`<meta name="description">` 摘要、`<h2>Key facts</h2>` 要点列表、`<h2>Overview</h2>` 概述、（部分）`WHO response`。
- 许可：WHO 内容版权（常见为 CC BY-NC-SA 3.0 IGO），**需署名、非商业**；商用前需授权。
- 内容：全球疾病/公共卫生事实清单，英文。

---

## 3. 字段映射（HealthTopic）

| health_topics 列 | MedlinePlus | WHO |
|---|---|---|
| `title` | `health-topic@title` | `<h1>`（回退 `<title>`/slug） |
| `category` | 第一个 `<group>` | `WHO fact sheet` |
| `topic_type` | group 含 wellness/lifestyle/nutrition/fitness 等 → `wellness`，否则 `condition` | `factsheet` |
| `summary` | `@meta-desc`（回退正文前 400 字，≤2000） | `meta description`（回退 Overview 前 400 字） |
| `content` | `<full-summary>` 去标签，≤20,000 字符 | `Key facts` + `Overview` + `WHO response`，≤15,000 字符 |
| `url` | `health-topic@url` | 详情页 URL |
| `language` | `en` | `en` |
| `source` | `medlineplus` | `who` |
| `related_terms` | `{also_called, see_reference, related_topics, mesh_heading, groups, external_id}` | `{slug, sections}` |
| `content_hash` | `sha256(source|url|title|content)` | 同左 |
| `created_at` | 导入时刻 | 导入时刻 |

---

## 4. 导入方式（幂等 / 缓存）

```powershell
# 容器内运行（worker 稳定；backend 容器可被其它任务重启）
docker cp backend/scripts/import_western_topics.py zhongyi-worker:/tmp/
docker exec zhongyi-worker /app/.venv/bin/python -u /tmp/import_western_topics.py `
  --source all `
  --pg-dsn postgresql://zhongyi:zhongyi_2026@postgres:5432/zhongyi_db

# 仅使用本地缓存（不联网；缓存目录默认 /tmp/western_topics_cache）
docker exec zhongyi-worker /app/.venv/bin/python -u /tmp/import_western_topics.py `
  --source all --skip-fetch --cache-dir /tmp/western_topics_cache `
  --pg-dsn postgresql://zhongyi:zhongyi_2026@postgres:5432/zhongyi_db

# 小样本预演
... --limit 20 --dry-run
```

参数：`--source medlineplus|who|all`、`--limit`、`--skip-fetch`、`--dry-run`、`--no-register`、
`--cache-dir`、`--workers`（WHO 并发，默认 8）、`--who-max-pages`。

缓存结构（`--skip-fetch` 使用）：
```
<cache>/medlineplus_topics.xml     # 从最新 zip 解出的 XML
<cache>/who_index.html             # WHO 索引页
<cache>/who_details/<slug>.html    # 每个 fact sheet 详情页
```

幂等键：`(source, url)`；`content_hash` 相同 → skipped，不同 → UPDATE；可重复执行。
网络：MedlinePlus 包 4.8MB 秒级；WHO 详情页并发 8 抓取 242 页约 53s；全部失败重试 4 次并支持 IncompleteRead 部分回退。

---

## 5. API（统一信封 + 免责声明）

| 接口 | 说明 |
|---|---|
| `GET /api/v1/knowledge/topics/search?q=&category=&source=&limit=` | 按标题/摘要/正文检索；可按 category/source 过滤 |
| `GET /api/v1/knowledge/topics/{topic_id}` | 按 UUID 返回详情（含正文/URL/related_terms）；非法 UUID→400、不存在→404 |

实测示例：

```bash
GET /api/v1/knowledge/topics/search?q=diabetes&limit=2
→ items: A1C / Diabetes ...（source=medlineplus）

GET /api/v1/knowledge/topics/search?source=who&limit=3
→ items: Abortion / Abuse of older people / Adolescent and young adult health（topic_type=factsheet）

GET /api/v1/knowledge/topics/{id}
→ Data = {title, category, topic_type, summary, content, url, language, source, related_terms, disclaimer}
```

所有响应 `Data.disclaimer`：**英文健康科普/事实清单，仅供健康教育参考，不构成诊断/治疗/用药建议**。

---

## 6. 测试

`backend/tests/test_health_topics.py`（容器内全绿）：

```powershell
docker cp backend/tests/test_health_topics.py zhongyi-worker:/app/tests/
docker exec zhongyi-worker /app/.venv/bin/python -m unittest tests.test_health_topics -v
```

覆盖：最新 zip 链接解析、MedlinePlus XML 解析（含空 title 跳过、wellness/condition 推断、also-called/see-reference）、
HTML 去标签/脚本清理、截断、WHO 索引解析去重、WHO 详情页 Key facts/Overview 解析、短页面拒绝、
content_hash 稳定性、data_sources 记录（许可/风险/计数）、统计汇总、service 纯函数、API 冒烟（搜索/详情/非法 UUID/来源过滤）。

---

## 7. 局限与后续

1. **英文内容**：术语与正文为英文，中文问答需前端/LLM 翻译或后续补充中文摘要；未做机器翻译入库（避免翻译版权/准确性问题）。
2. **科普非指南**：MedlinePlus/WHO fact sheet 是面向公众的科普，不能替代临床指南/诊疗标准；已在 API 与 data_sources 中标注。
3. **WHO 许可**：CC BY-NC-SA 3.0 IGO（非商业、署名、相同方式共享）；商用需向 WHO 申请授权。
4. **更新节奏**：MedlinePlus 每日更新包、WHO 事实清单不定期更新；脚本以 `(source,url)+content_hash` 幂等 upsert，可定期重跑（建议每周）。
5. **未做**：主题与中医证型/方剂的实体对齐、向量化（可按 `health_topics` 摘要建 Qdrant 集合并复用 embedding 脚本）。

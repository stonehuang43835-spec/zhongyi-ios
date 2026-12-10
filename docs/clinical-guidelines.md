# 现代临床指南库（clinical-guidelines）

> 深挖 ⑧：把 **WHO IRIS**（世卫组织机构知识库，DSpace 7）的公开指南/规范引入知识层，
> 用 pypdf 抽取正文摘要与推荐要点，提供只读检索 API，供问诊 Agent 引用"现代医学指南依据"。
>
> 代码：
> - 导入脚本 `zhongyi-agentic/backend/scripts/import_who_guidelines.py`
> - 服务 `backend/app/src/service/guideline_service.py`
> - API `backend/app/src/controller/knowledge_controller.py`（`/knowledge/guidelines/*`）
> - 测试 `backend/tests/test_guidelines.py`（31 条）
> - 模型 `GuidelineDoc(guideline_docs)`（`app/src/model/medical_models.py`）

- [1. 数据源](#1-数据源)
- [2. 抽取流程](#2-抽取流程)
- [3. 字段与入库规则](#3-字段与入库规则)
- [4. API](#4-api)
- [5. 导入命令](#5-导入命令)
- [6. 实测](#6-实测)
- [7. 局限](#7-局限)

---

## 1. 数据源

**WHO IRIS**：<https://iris.who.int/>（DSpace 7，公开检索与全文下载）。

- 检索：`GET /server/api/discover/search/objects?query=...&dsoType=ITEM&size=N` → 条目 UUID；
- 结构：`GET /server/api/core/items/{uuid}/bundles` → ORIGINAL / TEXT / THUMBNAIL bundle；
- 文件：`GET /server/api/core/bundles/{uuid}/bitstreams` → bitstream（PDF/TXT）；
- 内容：`GET /server/api/core/bitstreams/{uuid}/content` → 文件内容。

内置 **20 个主题**（每主题默认取 1-2 条）：

```
hypertension, diabetes, cardiovascular, tuberculosis, HIV, malaria,
maternal health, child health, obesity, tobacco, mental health, hepatitis,
antimicrobial resistance, immunization, nutrition, physical activity,
air quality, road safety, COVID-19, cancer
```

入库 `organization = World Health Organization`、`source = who`、`language = en`。

---

## 2. 抽取流程

```
主题查询 → IRIS discover search（guideline 关键词过滤，无结果自动放宽）
        → item UUID → bundles（ORIGINAL / TEXT）
        → bitstreams：优先 PDF（≤4.5MB）；PDF 过大/缺失时回退 TEXT bundle 的纯文本
        → 下载（/tmp/who_cache 缓存、超时 180s、2 次重试，允许部分失败）
        → pypdf 抽取前 20 页文本（失败时回退 TEXT bundle）
        → 截断 30,000 字符 → content_hash 幂等 → guideline_docs
```

- **pypdf 版本**：`pypdf==5.1.0`，由 Dockerfile 在 `uv sync` 之后安装（固定版本、不改 `uv.lock`）；
- **摘要**：优先 `dc.description.abstract`（IRIS 元数据），否则取正文前 2,000 字符；
- **推荐要点**：从全文中抽取含 `recommends/recommended/should/must/advised` 的句子，
  去重后截断 5,000 字符；
- **缓存**：`/tmp/who_cache`（按 bitstream UUID 命名），重复执行命中缓存即可秒级复跑；
  `--skip-fetch` 只用缓存、不访问网络；
- **容错**：单主题/单条目失败只计入 `failed`，不中断整批；`--time-budget` 控制总耗时。

---

## 3. 字段与入库规则

| 字段 | 说明 |
|---|---|
| `title` | IRIS `dc.title` / item name（≤400） |
| `organization` | `World Health Organization` |
| `year` | `dc.date.issued` 年份（1900-2100 校验） |
| `topic` | 20 主题之一（英文小写，如 `hypertension`） |
| `guideline_type` | `dc.type` 首值（如 Guidelines / Technical documents），缺省 "WHO guideline" |
| `summary` | 摘要（≤2,000 字符） |
| `recommendations` | 抽出的推荐要点（≤5,000 字符） |
| `url` | IRIS handle/条目 URL |
| `language` | `en` |
| `source` | `who` |
| `content_hash` | `sha256(title|text[:20000])`，64 位十六进制 |

**幂等**：按 `content_hash` 去重；重复导入同一文档 → `skipped`，不产生重复行。
`data_sources` 登记一条：`WHO IRIS Guidelines (DSpace 7)`（dataset=`guidelines`，risk=medium）。

---

## 4. API

统一响应信封；只读、无需登录。

### 4.1 `GET /api/v1/knowledge/guidelines/search?q=&topic=&limit=`

- `q`：标题/摘要/推荐要点/主题/机构模糊检索（≤200 字符）；
- `topic`：主题过滤（如 `hypertension`）；
- `limit`：1-100，默认 10。

```json
{
  "RequestId": "…", "Code": "Success", "Success": true,
  "Data": {
    "items": [
      {
        "id": "…", "title": "WHO guideline on …", "organization": "World Health Organization",
        "year": 2024, "topic": "hypertension", "guideline_type": "Guidelines",
        "url": "https://iris.who.int/…", "language": "en", "source": "who",
        "content_hash": "…", "summary_preview": "…"
      }
    ],
    "total": 1,
    "disclaimer": "指南摘要，仅供检索与参考，非诊疗标准；临床决策请以完整指南原文与医生意见为准。"
  }
}
```

### 4.2 `GET /api/v1/knowledge/guidelines/{id}`

按 UUID 返回详情（含 `summary`、`recommendations`、`disclaimer`）；未知 ID 返回
HTTP 200 + `Code=NotFound`（项目统一信封约定）；非法 `limit` 由 FastAPI 返回 422。

---

## 5. 导入命令

```bash
# 镜像需含 pypdf；Lead 重建镜像后生效
docker build -t zhongyi-agentic-backend:latest .

# 20 主题 × 每主题 1-2 条（默认 --limit 20 / --per-topic 2 / --time-budget 900s）
docker exec -w /app -e PYTHONPATH=/app zhongyi-backend \
  /app/.venv/bin/python scripts/import_who_guidelines.py --all

# 单主题 / 限量 / 复跑（不联网，只用缓存）
docker exec ... scripts/import_who_guidelines.py --topic hypertension --limit 2
docker exec ... scripts/import_who_guidelines.py --skip-fetch
docker exec ... scripts/import_who_guidelines.py --dry-run --topic diabetes
```

参数：`--topic`、`--limit`、`--per-topic`、`--search-size`、`--time-budget`、
`--download-timeout`、`--skip-fetch`、`--dry-run`。脚本输出 JSON 统计：
`fetched/downloaded/inserted/skipped/failed/elapsed_seconds/docs/errors`。

> 若当前运行中的容器未重建镜像：可临时 `uv pip install --python /app/.venv/bin/python
> --no-cache-dir "pypdf==5.1.0"`（仅容器内生效，最终由 Lead 重建镜像持久化）。

---

## 6. 实测

### 6.1 导入统计（2026-11-20 实测）

| 项 | 结果 |
|---|---|
| 导入文档数 | **12 条 / 12 个主题**（hiv/obesity/malaria/hypertension/diabetes/tuberculosis/maternal health/child health/mental health/hepatitis/tobacco/cardiovascular） |
| 抓取耗时 | `fetched=...`（20 主题候选）、`elapsed_seconds=956`（约 16 分钟，WHO 国际链路慢） |
| 抽取方式 | pypdf 11 篇（PDF 前 20 页）+ dspace-text 1 篇（TEXT bundle 回退） |
| 文本量 | 多数 30,000 字符（截断上限），TEXT bundle 回退 29,998 |
| data_sources | `WHO IRIS Guidelines (DSpace 7)` 一条，`record_count=12` |
| 幂等复跑 | 再次执行 `inserted=0 / skipped=12`（content_hash 命中）；`--skip-fetch` 可用缓存快速复跑 |

样例（API 返回）：
`Consolidated HIV guidelines: service delivery`（2026）、`WHO guidelines for malaria, 10 September 2026`、
`Guideline for the pharmacological treatment of hypertension in adults`（2021）等。

> 注：少数文档（如 `Cardiovascular disease`）PDF 正文很短/摘要缺失，`summary` 为标题兜底；
> `tobacco` 文档摘要由推荐要点补齐。WHO 部分 PDF 为大文件，脚本按 4.5MB 上限优先选小 PDF，
> 过大时回退 TEXT bundle，保证一次可导入 ≥10 条。

### 6.2 测试

```text
docker exec -w /app zhongyi-backend /app/.venv/bin/python -m unittest tests.test_guidelines
→ Ran 31 tests ... OK
```

覆盖：搜索 URL/年份解析/指南粗筛、DSpace search/bundles/bitstreams 解析、
PDF/TEXT 媒体选择、pypdf 抽取（mock reader/单页失败/非法 PDF）、截断 30k、
推荐要点抽取与去重、content_hash 稳定性、行构造、序列化、服务层检索/详情/主题、
2 个 API（信封/免责声明/topic 过滤/NotFound/limit 422）。

---

## 7. 局限

1. **英文 WHO 指南，非中国本土指南**：IRIS 为 WHO 出版物，与中国临床指南/诊疗规范
   （中华医学会等）在人群、药物可及性、诊疗路径上存在差异；不能直接作为国内诊疗依据。
2. **摘要而非全文**：仅抽取前 20 页并截断 30k 字符；推荐要点为关键词句抽取（非结构化推荐
   分级/证据等级），可能遗漏表格与图片中的关键信息。
3. **覆盖随机**：检索结果受 IRIS 索引与关键词影响；部分条目是"指南相关文献"而非指南本身
   （脚本用 guideline/technical/recommendation 关键词粗筛+排序，未做人工审核）；
   个别 PDF 正文过短会导致摘要/推荐要点偏少（已用标题/推荐要点兜底，建议查看原文）。
4. **未做中文翻译**：`summary/recommendations` 保留英文原文；前端/Agent 引用时需翻译或摘要。
5. **版权**：WHO 出版物多为 CC BY-NC-SA 3.0 IGO 等许可，转载/再分发需遵守各文档版权页；
   `data_sources.risk_level=medium`，仅内部检索展示。
6. **下载受网络影响**：IRIS 国际链路较慢（实测 PDF ~20KB/s），脚本有缓存/重试/时间预算，
   允许部分失败；如需全量可分批多次执行（幂等）。
7. **非诊疗标准**：所有 API 返回 `disclaimer`；指南摘要只作参考，临床决策以完整原文与医生意见为准。

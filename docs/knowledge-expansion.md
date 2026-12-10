# 中医古籍大扩容（TCM-Ancient-Books）

> 目标：在已有 6 部公版古籍（LingYi 版，5034 条）基础上，尽量全面引入中医古籍文本，形成可检索、可向量化的知识底座。
> 实现脚本：`backend/scripts/import_ancient_books.py`（导入 + 向量化 + provenance 登记）
> 数据来源：GitHub [`xiaopangxia/TCM-Ancient-Books`](https://github.com/xiaopangxia/TCM-Ancient-Books)（约 701 部古本整理文本）

---

## 1. 结论速览

| 项目 | 结果 |
|---|---|
| 仓库 .txt 文件 | **701 部** |
| 跳过（已由 LingYi 导入的 6 部及异名文件） | **11 个文件** |
| 本次新增书籍 | **690 部**（见 §4 实测统计） |
| 新增 `classic_texts` 条文 | 见 §4（每 200~800 字一条，按 title+md5 去重） |
| 重点典籍向量化 | 本草纲目/医宗金鉴/景岳全书/难经/针灸甲乙经 等名称匹配，上限 20000 段/轮，写入 Qdrant `tcm_classics` |
| data_sources 登记 | dataset=classics，risk=**high**（仓库无 LICENSE，不可直接商用） |

---

## 2. 数据源与许可风险

- 仓库 `xiaopangxia/TCM-Ancient-Books` 收录约 700 部中医古籍整理文本（`NNN-书名.txt`，GBK/GB18030 编码，部分文件带 `<篇名>/<目录>/内容` 结构标记）。
- **仓库没有 LICENSE 文件**（默认保留所有权利）：文本整理成果的再分发/商用授权不明确，按项目风险政策登记为 **high**（与 jobkoko/tcm-database 同级）。
- 古籍原文本身多为公版，但**民间整理版的点校、断句、OCR 校正可能产生新的汇编/整理权利**；且文本质量参差（错字、断句、缺页）。
- 使用边界：**仅用于内部研发/评测/演示**；商用前必须替换为可授权点校本或取得授权，并由执业中医师复核关键条文；不得作为临床诊疗唯一依据。

---

## 3. 处理流程

```
GitHub Contents API 列 .txt（缓存 repo_listing.json）
  └─ 下载到 cache_dir（线程池 6 并发，失败重试；已缓存非空跳过）
      └─ 解码（utf-8-sig → gb18030 → gbk，再失败用替换模式）
          └─ 解析：<目录>（卷/部） + <篇名>（篇/药名） + 内容：/属性： 正文
              ├─ 清理：GBK 硬换行直接拼接、去 \x 噪声/页码/空行
              ├─ 分条：按句号切分并贪心合并为 200~800 字；单句超长硬切
              └─ 入库 classic_texts（title/chapter/section/content/source_url），
                 500 行/批，按 (title, md5(content)) 去重
重点典籍 → APIYI bge-m3（1024 维）→ Qdrant tcm_classics（幂等 upsert，
           payload 含 title/chapter/content/source_url/source=ancient-books）
data_sources 幂等登记（name+batch），record_count=本源当前总条数
```

字段映射：

| classic_texts 列 | 来源/规则 |
|---|---|
| `title` | 文件名去掉 `NNN-`/`NNN.` 前缀与 `_完整清洗版` |
| `chapter` | 最近的 `<篇名>`（如 人参、桂枝汤方、辨太阳病脉证并治上篇） |
| `section` | 最近的 `<目录>`（如 卷第一·草部；`\` 归一为 `·`） |
| `article_number` | 不生成（源无稳定条文号） |
| `content` | 正文切分（200~800 字/条） |
| `source_url` | `https://raw.githubusercontent.com/xiaopangxia/TCM-Ancient-Books/master/<文件名>`（用于回滚/去重标记） |
| `translation` / `annotation` / `clinical_application` | 无，NULL |
| `is_active` / 时间戳 | true / 导入时刻 |

---

## 4. 实测统计（2026-11-20）

| 指标 | 数值 |
|---|---|
| 仓库 .txt 文件 | 701 |
| 跳过（LingYi 已导入的 6 部及异名：伤寒论/金匮要略/温病条辨/神农本草经/脉经/黄帝内经-素问/黄帝内经/素问/灵枢等） | 11 个文件 |
| 本次导入书籍 | **690 部**（覆盖各科，无 0 条书籍） |
| 生成/去重后条文 | 195,697 生成 → **195,157 条**（同书名内重复 540 条被去重） |
| 本次新增写入 `classic_texts` | **170,877 条**（其余 24,280 条与先前 50 部验证导入重复，按 title+md5 跳过） |
| `classic_texts` 总量 | **200,191 条 / 696 部书**（含 LingYi 6 部 5,034 条） |
| 下载量 | 690 个文件、约 **168 MB**（GBK 编码） |
| 重点典籍候选 | 38,156 段 / 49 部（名称匹配 26 个关键词） |
| 向量化 | 首轮 upsert 10,240 段后 APIYI 对个别段落触发内容安全 403；脚本补充「整批失败→逐条重试→跳过被拒文本」后断点续跑，第二轮 upsert 9,760 段，合计 **20,000 段**（默认上限） |
| Qdrant `tcm_classics` 总点数 | **25,034**（原有 5,034 + 本次新增 20,000） |
| data_sources | 新增 1 条：dataset=classics，risk=high，record_count=195,157（登记表共 9 条） |

条数最多的书：普济方 6414、奇效良方 5427、古今医统大全 4316、验方新编 3438、本草纲目 3318、圣济总录 3255、太平圣惠方 3114、冯氏锦囊秘录 2944、医宗金鉴 2853、证类本草 2226、疡医大全 2041、景岳全书 1960、备急千金要方 1915、医学纲目 1869、千金翼方 1824。

DB 验证 SQL：

```sql
SELECT count(*) AS ancient_rows, count(DISTINCT title) AS ancient_titles
FROM classic_texts
WHERE source_url LIKE 'https://raw.githubusercontent.com/xiaopangxia/%';
-- 195157 | 690
SELECT count(*) AS total, count(DISTINCT title) AS titles FROM classic_texts;
-- 200191 | 696
```

---

## 5. 运行方式（幂等 / 增量 / 断点续跑）

> 容器无挂载，先 `docker cp` 脚本；缓存目录默认 `/tmp/tcm_ancient_books`（容器重启保留，重建容器会丢）。

```powershell
docker cp backend\scripts\import_ancient_books.py zhongyi-backend:/tmp/
docker cp backend\scripts\import_classics_vectors.py zhongyi-backend:/tmp/

# 50 部验证（不向量化、不登记）
docker exec zhongyi-backend /app/.venv/bin/python -u /tmp/import_ancient_books.py `
  --limit 50 --skip-vector --no-register `
  --pg-dsn postgresql://zhongyi:zhongyi_2026@postgres:5432/zhongyi_db

# 全量入库（可重复执行：缓存命中的不重下；DB 按 title+md5 去重）
docker exec zhongyi-backend /app/.venv/bin/python -u /tmp/import_ancient_books.py `
  --skip-vector --pg-dsn postgresql://... --cache-dir /tmp/tcm_ancient_books

# 重点典籍向量化（每轮最多 20000 段；已存在的 point 会跳过，可多轮续跑）
docker exec zhongyi-backend /app/.venv/bin/python -u /tmp/import_ancient_books.py `
  --vector-only --vector-limit 20000 `
  --pg-dsn postgresql://... --qdrant-url http://qdrant:6333

# 指定书补向量（书名片段）
docker exec zhongyi-backend /app/.venv/bin/python -u /tmp/import_ancient_books.py `
  --vector-only --only 本草纲目 --pg-dsn postgresql://...

# 只登记 data_sources（不重跑导入）
docker exec zhongyi-backend /app/.venv/bin/python -u /tmp/import_ancient_books.py `
  --skip-vector --pg-dsn postgresql://...

# 预演（下载+解析统计，不写库）
docker exec zhongyi-backend /app/.venv/bin/python -u /tmp/import_ancient_books.py `
  --dry-run --limit 10 --pg-dsn postgresql://...
```

参数：

| 参数 | 说明 |
|---|---|
| `--limit N` | 最多处理 N 部（0=全部） |
| `--only 关键词` | 只处理书名包含关键词的书 |
| `--skip-vector` | 只入库不向量化 |
| `--vector-only` | 只向量化（跳过下载入库/列表） |
| `--vector-limit` | 本轮最多向量化段数（默认 20000） |
| `--vector-batch-size` / `--vector-concurrency` | embedding 批大小/并发（默认 64 / 4） |
| `--dry-run` | 只下载解析，不写 PG/Qdrant/data_sources |
| `--export-csv PATH` | 导出模式：下载+解析+去重写 CSV（供 psql COPY），不写库 |
| `--export-stats-json PATH` | 导出统计（top books/empty books） |
| `--register-only --stat-books/--stat-rows/--stat-vectors` | 只登记 data_sources |
| `--no-register` | 不写 data_sources |
| `--refresh-list` | 强制刷新 GitHub 文件列表 |
| `--github-token` / `GITHUB_TOKEN` | 避免 GitHub API 限流 |
| `--cache-dir` | 下载缓存目录 |

### 5.1 本次实际执行路径（生产容器被其他任务反复重启）

本任务执行期间 `zhongyi-backend` 被其他并发任务多次重启，长跑的 asyncpg 导入进程会被中断。为保证数据落地，实际采用「宿主机导出 CSV + psql COPY」路径（脚本的 asyncpg 直连路径已用 `--limit 50` 验证可用）：

```powershell
# 1) 宿主机下载（jsDelivr CDN，比 raw.githubusercontent 快 ~10 倍；失败自动回退 raw）
py -3 backend\scripts\import_ancient_books.py --dry-run --limit 5   # 验证
py -3 backend\scripts\import_ancient_books.py `
  --export-csv D:\DSH\zhongyi\_scratch\ancient_books_rows.csv `
  --export-stats-json D:\DSH\zhongyi\_scratch\ancient_books_stats.json `
  --cache-dir D:\DSH\zhongyi\_scratch\tcm_cache_full

# 2) CSV + SQL 拷入 postgres 容器，COPY 入库（事务内去重）
docker cp ancient_books_rows.csv zhongyi-postgres:/tmp/ancient_books_rows.csv
docker cp import_ancient_books.sql zhongyi-postgres:/tmp/import_ancient_books.sql
docker exec zhongyi-postgres psql -U zhongyi -d zhongyi_db -f /tmp/import_ancient_books.sql

# 3) 向量化放在 zhongyi-worker 容器（依赖齐全、不被后端重启影响；已存在的 point 自动跳过）
docker cp backend\scripts\import_ancient_books.py zhongyi-worker:/tmp/
docker cp backend\scripts\import_classics_vectors.py zhongyi-worker:/tmp/
docker exec -d zhongyi-worker /app/.venv/bin/python -u /tmp/import_ancient_books.py `
  --vector-only --vector-limit 20000 --vector-batch-size 32 --vector-concurrency 4 `
  --pg-dsn postgresql://zhongyi:zhongyi_2026@postgres:5432/zhongyi_db --qdrant-url http://qdrant:6333

# 4) data_sources 登记（--vector-only 完成后自动登记；也可单独跑）
docker exec zhongyi-worker /app/.venv/bin/python -u /tmp/import_ancient_books.py --register-only `
  --stat-books 690 --stat-rows 170877 --stat-vectors 20000 `
  --pg-dsn postgresql://zhongyi:zhongyi_2026@postgres:5432/zhongyi_db
```

> 也可完全在 backend 容器内用脚本默认 asyncpg 路径导入（`--limit 50` 已验证），但需避免与其他任务的重启冲突。

幂等键：
- 下载：缓存文件（非空即命中）；
- PostgreSQL：`(title, md5(content))`，同一条文重复导入会跳过；
- Qdrant：point id = `uuid5(固定命名空间, "lingyi://classic/<classic_texts.id>")`，同一段重复 upsert 不产生重复点；
- data_sources：`(name, batch)`。

回滚（只删本来源数据，不影响 LingYi 6 部）：

```sql
-- 按来源 URL 删除古籍条文（先在测试库演练）
DELETE FROM classic_texts
WHERE source_url LIKE 'https://raw.githubusercontent.com/xiaopangxia/TCM-Ancient-Books/%';
-- Qdrant 对应 point 需按 payload.source_url 过滤删除（或 --recreate 重建集合并重跑向量化）
```

---

## 6. 单元测试

```powershell
docker cp backend\tests\test_ancient_books_import.py zhongyi-backend:/app/tests/
docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_ancient_books_import -v
```

覆盖 20 个用例：文件名解析、跳过 6 部、GBK/UTF-8 解码、`<篇名>/<目录>` 解析、纯文本兜底、
硬换行拼接与噪声清理、200~800 分条、超长句硬切、去重键、重点典籍匹配/优先级、
data_sources 高风险记录、统计汇总、`--only/--limit` 选择、仓库列表缓存解析。

---

## 7. 覆盖范围与缺口

- **覆盖**：690 部新增古本，覆盖本草、方书、医经、伤寒金匮注本、诊法、针灸、医案、养生、儿科/妇科等。
- **向量化范围**：仅重点典籍（约 25 个关键词命中，含本草纲目、医宗金鉴、景岳全书、难经各版本、针灸甲乙经、外台秘要、太平圣惠方等），默认上限 20000 段；其余书只入库不向量化（成本/收益权衡，可按需 `--vector-only --only 书名` 补）。
- **缺口**：
  - 文本无现代译文/注释/临床应用字段；
  - 民间整理版存在 OCR 错字、断句错误、内容重复（已按 md5 去重）；
  - 同一书存在多个版本（如《难经》6 个版本、《本草纲目》拾遗/别名录），检索时按 title 区分；
  - 部分书籍可能无结构化 `<篇名>` 标记，则整篇切分、chapter 为空；
  - 向量化时 APIYI 内容安全策略会误判个别医学段落（如涉及血/毒/性描述）返回 403，脚本已做逐条重试并跳过（`vectors_skipped_sensitive` 统计），可换 embedding 模型补；
  - 未做本体/证候/方剂实体抽取，与 `prescriptions`/`herbs` 表的实体对齐需后续 NLP 工作。

---

## 8. 实测记录（命令与输出摘要）

```text
# 仓库与选择
仓库 .txt 文件 701 个
跳过已导入 6 部：11；本次选中 690 部

# 宿主机下载（jsDelivr CDN；690 文件、168MB、0 失败）
download done {'downloaded': 690, 'cached': 0, 'bytes': 168005653} elapsed 377.2s

# CSV 导出（宿主机解析+切分+去重）
books_parsed=690  books_imported=690
rows_generated=195697  rows_inserted=195157  rows_skipped_dup=540  errors=0
CSV 大小约 250.6 MB

# psql COPY 入库（zhongyi-postgres 容器内，约 9.7s）
staged_rows=195157
INSERT 0 170877        -- 与先前 50 部验证导入重复的 24280 条被 title+md5 跳过
ancient_rows=195157  ancient_titles=690
classic_total=200191  all_titles=696

# 校验
with_chapter=188564 (96.6%)  with_section=182600 (93.6%)  no_chapter=6593
dup_title_content=0
content 长度 min=1 / avg=390 / max=800（<20 字碎片 345 条，占 0.18%，为断句碎片，可后续清理）

# 向量化（zhongyi-worker 容器，Qdrant tcm_classics）
候选 20000 段（重点典籍 38,156 段 / 49 部的上限内），bge-m3 1024 维
第 1 轮：upsert 10,240 段后，APIYI 对个别医学文本返回 403（内容安全误判）
        脚本改为「整批失败→逐条重试→跳过被拒文本」，断点续跑
第 2 轮：vectors_skipped_existing=10240，vectors_upserted=9760，耗时 275s
合计新增 20,000 点；Qdrant tcm_classics 总点数 = 25,034
```

数据来源登记（`data_sources`，幂等 name+batch）：

```sql
SELECT name, dataset, risk_level, record_count, batch
FROM data_sources WHERE name LIKE 'TCM-Ancient-Books%';
-- TCM-Ancient-Books 古本扩容（700 部） | classics | high | 195157 | ancient-books-2026-11
```

> 说明：指标中的“新增写入”= CSV 中首次入库的 170,877 条；“来源总条数”=195,157 条（含先前 50 部验证导入），登记脚本 `record_count` 记录的是后者（便于统计该来源在库内的真实规模）。

---

## 9. 后续建议

1. **向量覆盖**：当前只向量化重点典籍（上限 2 万段）；其余 19 万段可按需 `--vector-only --only <书名>` 增量补，或降低优先级批量跑。
2. **数据质量**：对 345 条 <20 字断句碎片做清理/合并；对重点典籍抽样与权威点校本比对（尤其本草纲目/医宗金鉴）。
3. **实体对齐**：将古籍条文与 `herbs`/`prescriptions`/`syndromes` 做实体链接（药名/方名/证型），支撑更精准的 RAG。
4. **许可合规**：本数据源无 LICENSE，商用前必须替换（见 `docs/data-provenance.md`）。
5. **API 限流**：APIYI embedding 在长文本+高并发下会 429，脚本已做退避重试；大批量建议低并发（4）分批跑。

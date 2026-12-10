# 中医知识库导入（LingYi -> PostgreSQL）与 Qdrant 向量化评估

> 任务：把 LingYi（Apache-2.0）的结构化中医知识导入本系统 PostgreSQL，并评估古籍段落向量化入 Qdrant 的可行性。
> 范围：只导入 `herbs` / `prescriptions` / `classic_texts` 三张知识表；**未修改任何业务代码、frontend、docker-compose，未重启容器，未清空既有表**。
> 执行时间：2026-11-19；目标库 `zhongyi_db`（容器 `zhongyi-postgres`，用户 `zhongyi`）。

---

## 1. 结论速览

| 项目 | 结果 |
|---|---|
| `herbs` | **614 行**（源 614 / 614 全量） |
| `prescriptions` | **1855 行**（源 1855 / 1855 全量，`composition` 为 JSON 数组） |
| `classic_texts` | **5034 行**（6 部古籍按章节/条文切段，去重后） |
| 幂等重跑 | herbs 新增 0 / 更新 614；prescriptions 新增 0 / 更新 1855；classic_texts 新增 0 / 跳过 5034 |
| Qdrant | **可用**：APIYI `bge-m3`（1024 维）embedding 调用成功；新建独立集合 `tcm_classics`，完成 **5034 条**古籍段落 upsert，`points_count=5034`，检索自测命中《伤寒论·辨太阳病脉证并治法上》 |
| 业务影响 | 未改业务代码。`app/src/agent/components/herb|prescription/handlers.py` 仍是空实现，导入数据需等知识接线完成后才能进入对话输出 |

---

## 2. 数据来源与许可证风险（商业使用前必读）

### 2.1 来源清单

| 数据 | 本地路径 | 上游 | 说明 |
|---|---|---|---|
| 本草 614 条、方剂 1855 条 | `D:\DSH\lingyi-src\storage\patient_profiles.db`（SQLite，10,448,896 B） | [gstaryu/LingYi](https://github.com/gstaryu/LingYi) `storage/patient_profiles.db` | 表 `herbs`、`formulas`；另有 `contraindications` 38 条本次未导入（字段可并入 herbs，暂留） |
| 古籍 6 部 | `D:\DSH\lingyi-src\TCM_data\*_完整清洗版.txt` | LingYi 仓库内已清洗文本；原文来自 [ctext.org](https://ctext.org) | 伤寒论、金匮要略、温病条辨、神农本草经、脉经、黄帝内经（素问+灵枢）；均属公有领域古籍 |
| 清洗/字段映射参考 | `D:\DSH\lingyi-src\data_pipeline\*.py` | LingYi | 参考 `seed_knowledge.py` 的 schema 与 `cleaners.py` 的清洗逻辑，未直接运行 |

### 2.2 许可与版权风险矩阵

| 数据部分 | 权利状态 | 风险等级 | 商用建议 |
|---|---|---|---|
| LingYi 仓库代码/脚本 | **Apache-2.0** | 低（保留 LICENSE/NOTICE、标注修改） | 可直接参考/复用 |
| 古籍原文（伤寒论、金匮、温病条辨、神农本草经、脉经、素问/灵枢） | **公有领域**（作者逝世远早于版权保护期） | 低 | 可用；建议标注版本/底本与来源 |
| ctext.org 的电子文本整理、标点、校勘注 | 网站 ToS 声明「严禁自动下载/批量抓取」，整理成果可能主张数据库/汇编权利 | **中** | 本任务使用的是 LingYi 已清洗文件，未直接抓取 ctext；商用前确认 LingYi 文件的再分发授权，或改用可授权底本自行点校 |
| 本草/方剂结构化数据（`herbs`/`formulas`） | 上游为 **jobkoko/tcm-database**（GitHub，**无 LICENSE 文件 = 默认保留所有权利**）；内容主要来自 **2015 年版《中国药典》** 与中医教材/网络资料汇编 | **高** | **不可直接商用**。药典正文有版权（国家药典委员会），且无许可的数据库不能默认再分发。商用前必须替换为已授权数据源（药典授权、国家/省级中医药数据中心授权、商业数据库采购），或由持证中医师逐条复核重写 |
| 十八反/十九畏等配伍禁忌派生字段 | 由上述禁忌文本派生 | 随上游 | 同上；且**不能作为临床决策唯一依据** |

> 合规底线：本导入数据仅适合内部研发/演示/评测；对用户输出前必须接入持证医师审核与免责声明。若产品商用，`herbs`/`prescriptions` 需整体替换或获得授权，古籍部分保留公版文本但注明底本与整理来源。

---

## 3. 目标表与字段映射

导入前已 `\d` 核对三张表（均为 0 行，schema 与 `app/src/model/herb_models.py` 一致）：

```
herbs(id uuid PK, name, pinyin, latin_name, category, nature, flavor, meridian,
      effect, indication, usage_dosage, contraindications, incompatibilities,
      processing_method, storage_method, is_active, created_at, updated_at)
prescriptions(id uuid PK, name, source, category, composition json, preparation_method,
      usage_dosage, indication, syndrome_adaptation, contraindications, modifications,
      clinical_notes, is_active, created_at, updated_at)
classic_texts(id uuid PK, title, chapter, section, article_number, content, translation,
      annotation, clinical_application, related_syndromes json, related_prescriptions json,
      source_url, is_active, created_at, updated_at)
```

### 3.1 herbs（源表 `herbs`）

| 目标列 | 源字段 | 转换规则 |
|---|---|---|
| `name` | `name` | 去空白；作为天然键（应用层 upsert） |
| `pinyin` | — | 源无拼音，**留 NULL**，不臆造 |
| `latin_name` | — | 源无拉丁名，留 NULL |
| `category` | — | 源无分类，留 NULL |
| `nature` | `nature_flavor` | 抽取「微/大/甚?寒热温凉平」并归一到单字（如 `甘、微苦，微温` → `温`）；612/614 成功 |
| `flavor` | `nature_flavor` | 取首个出现的五味字（`辛甘酸苦咸`）；因 `Herb` 模型 validator 只允许单字，多味不落库（`甘、淡` → `甘`） |
| `meridian` | `meridians`（JSON 数组） | `"、".join(...)`，如 `["脾","肺","心"]` → `脾、肺、心` |
| `effect` | `efficacy` | 原样 |
| `indication` | `indications`（JSON 数组） | `"；".join(...)` |
| `usage_dosage` | `dosage` | 原样 |
| `contraindications` | `contraindications` | 原样（源仅 33/614 有值） |
| `incompatibilities` | 由 `contraindications` 派生 | 抽取含「十八反/十九畏/不宜与/同用/相反/相畏」的句子；6/614 命中 |
| `processing_method` | `processing` | 原样（源仅 33/614 有值） |
| `storage_method` | — | 源无贮藏字段，留 NULL |
| `is_active` / `created_at` / `updated_at` | — | `true` / 导入时刻 |

### 3.2 prescriptions（源表 `formulas`）

| 目标列 | 源字段 | 转换规则 |
|---|---|---|
| `name` | `name` | 天然键（源 1855 个 name 全唯一） |
| `source` | `source` | 如「伤寒论」「脾胃论」 |
| `category` | `category` | 如「经方」「时方」 |
| `composition` | `composition`（JSON 字符串） | 原样解析为 JSON 数组 `[{"herb":"桂枝","dosage":"9g"}, ...]` 写入 `json` 列；**未改成 dict**，保留 LingYi 行格式 |
| `preparation_method` | — | 源无，NULL |
| `usage_dosage` | — | 源无，NULL |
| `indication` | `indication` | 原样（1750/1855 有值） |
| `syndrome_adaptation` | — | 源无，NULL |
| `contraindications` | `contraindications` | 原样（22/1855 有值） |
| `modifications` | `modifications` | 原样（22/1855 有值） |
| `clinical_notes` | — | 源无，NULL |
| `is_active` / 时间戳 | — | `true` / 导入时刻 |

> 注意：`Prescription` SQLModel 声明 `composition: Optional[Dict[str,str]]`，与源 JSON 数组类型不一致。当前业务代码不读 `prescriptions` 表（只读 Neo4j），故按源格式落库；后续接线时若用 ORM 读取，需要同步调整模型或做转换。

### 3.3 classic_texts（源文件 `TCM_data/*.txt`）

| 目标列 | 来源 | 规则 |
|---|---|---|
| `title` | 文件名 | 去掉 `_完整清洗版.txt`，即 `伤寒论`、`金匮要略`、`温病条辨`、`神农本草经`、`脉经`、`黄帝内经-素问` |
| `chapter` | `### 标题` / 脉经的 `XXX第N》` 过渡行 | 篇/章节名；温病条辨为「卷一·上焦篇」等；神农本草经为上/中/下卷 |
| `section` | 卷级标题 | 脉经的卷（`脈經卷第一`…）、黄帝内经文件中的 `素问`/`灵枢经` 分部 |
| `article_number` | 温病条辨条文号 | 取中文数字（`一`、`二`…）；其他古籍无显式条文编号，**留 NULL 不臆造** |
| `content` | 正文段落 | 过滤 CText 页面导航/版权页/目录/英文区块后按段切分；单条超 1000 字按句号再切；**去重后 5034 段** |
| `translation` / `annotation` / `clinical_application` | — | 本次无译文/注释数据，NULL |
| `related_syndromes` / `related_prescriptions` | — | NULL（json） |
| `source_url` | 生成 | `lingyi://TCM_data/<原文件名>`，作为**回滚/来源标记**（≤255 字符） |
| `is_active` / 时间戳 | — | `true` / 导入时刻 |

切段与清洗要点（脚本内可复现）：

- 丢弃 CText 版式噪音：站点导航、`URN` 之后的版权/防盗页、`### 繁体`/`### English`/`### 英文翻译`/`### 不显示`/`### 显示各种版本` 区块、目录（`1.` 起始至 `URN`）、纯数字页码、书名/作者元数据、讨论区标题。
- 源文件存在**整页重复**（CText 每个卷页重复整本内容、目录再列一遍），按 `(title, md5(content))` 去重；重复项只补全缺失的 `chapter/section`。
- 温病条辨原文被拆成多行（药名/剂量/注文各一行），按「一、二、…」条文标记合并后再切；其余古籍一行即一条。
- 各书实际入库条数：伤寒论 805、金匮要略 842、温病条辨 283、神农本草经 364、脉经 1317、黄帝内经-素问（含灵枢经）1423。

---

## 4. 执行命令（已实测）

> 容器 `zhongyi-backend` **没有挂载宿主机目录**，脚本/数据先用 `docker cp` 拷入 `/tmp`；容器重启后 `/tmp` 内容消失，仓库内的脚本文件才是持久产物。

### 4.1 导入 PostgreSQL

```powershell
# 1) 拷贝脚本与数据进容器
docker cp zhongyi-agentic/backend/scripts/import_lingyi_knowledge.py zhongyi-backend:/tmp/
docker cp D:\DSH\lingyi-src\storage zhongyi-backend:/tmp/lingyi/
docker cp D:\DSH\lingyi-src\TCM_data zhongyi-backend:/tmp/lingyi/

# 2) 干跑（只解析、不写库，可在宿主机 python 直接跑）
docker exec zhongyi-backend /app/.venv/bin/python /tmp/import_lingyi_knowledge.py `
  --sqlite /tmp/lingyi/storage/patient_profiles.db `
  --tcm-dir /tmp/lingyi/TCM_data --dry-run

# 3) 正式导入（幂等，可重复执行）
docker exec zhongyi-backend /app/.venv/bin/python /tmp/import_lingyi_knowledge.py `
  --sqlite /tmp/lingyi/storage/patient_profiles.db `
  --tcm-dir /tmp/lingyi/TCM_data `
  --pg-dsn postgresql://zhongyi:zhongyi_2026@postgres:5432/zhongyi_db
```

脚本用标准库 `sqlite3` 读源库、用容器内 `asyncpg` 写 PG（容器无 psycopg2），单事务写入，逐表打印新增/更新/跳过行数，并抽样 3 味药 + 1 首方剂 + 3 条古籍回显校验。

### 4.2 验证 SQL

```powershell
docker cp _scratch/verify.sql zhongyi-postgres:/tmp/verify.sql   # 或直接在 psql -c 里执行
docker exec zhongyi-postgres psql -U zhongyi -d zhongyi_db -f /tmp/verify.sql
```

核心结果（实际输出）：

```
 herbs | prescriptions | classic_texts
-------+---------------+---------------
   614 |          1855 |          5034

title          | n
黄帝内经-素问  | 1423
脉经           | 1317
金匮要略       |  842
伤寒论         |  805
神农本草经     |  364
温病条辨       |  283
```

中文抽样（psql 原样输出）：

```
herb: 当归 | 温 | 甘 | 肝、心、脾 | 补血活血，调经止痛，润肠通便
herb: 雄黄 | 温 | 辛 | 肝、大肠   | 解毒杀虫，燥湿祛痰，截疟
herb: 硫黄 | 温 | 酸 | 肾、大肠   | 外用解毒杀虫疗疮；内服补火助阳通便

prescription: 桂枝汤 | 伤寒论 | 经方 |
  [{"herb":"桂枝","dosage":"9g"},{"herb":"芍药","dosage":"9g"},{"herb":"甘草","dosage":"6g"},{"herb":"生姜","dosage":"9g"},{"herb":"大枣","dosage":"3枚"}]

classic: 伤寒论 / 辨阳明脉证并治
  「阳明中风，口苦咽干，腹满微喘，发热恶寒，脉浮而紧；若下之，则腹满，小便难也。」
classic: 伤寒论 / 平脉法
  「师曰：脉病人不病，名曰行尸，以无王气，卒眩仆不识人者，短命则死。人病脉不病，名曰内虚，以无谷神，虽困无苦。」
classic: 金匮要略 / 胸痹心痛短气病脉证治
  「右六味，沫之，炼蜜丸如梧子大，酒下，强人初服三丸，日三服；弱者二丸。……」
```

覆盖率：`herbs.nature` 612/614、`meridian` 614/614、`effect` 614/614、`contraindications` 33/614、`incompatibilities` 6/614；`prescriptions.composition` 1855/1855 且全部非空数组、`indication` 1750/1855。

---

## 5. 幂等、冲突策略与回滚

### 5.1 幂等实现（为什么不写 `ON CONFLICT`）

目标表**没有 `name`/`title` 的唯一约束**（只有 uuid 主键），PostgreSQL 的 `ON CONFLICT (name)` 需要唯一索引，直接写会报错。因此脚本用应用层 upsert：

| 表 | 策略 |
|---|---|
| `herbs` | 先 `SELECT id,name FROM herbs` 建 name→id 映射；命中则按 id `UPDATE` 业务字段（等价 `DO UPDATE`），未命中则 `INSERT`（uuid4 主键） |
| `prescriptions` | 同上，按 `name` 去重（源 1855 个 name 唯一） |
| `classic_texts` | 无天然唯一键；按 `(title, md5(content))` 去重：库中已存在的跳过（等价 `DO NOTHING`），新内容 `INSERT`；重复导入只补新增行 |

重跑实测（第二次执行输出）：

```
herbs:        新增 0 / 更新 614
prescriptions:新增 0 / 更新 1855
classic_texts:新增 0 / 已存在跳过 5034（导入前该来源 5034 条）
表内总行数：herbs=614  prescriptions=1855  classic_texts=5034
```

### 5.2 回滚

```powershell
# 只回滚本脚本导入的数据
docker exec zhongyi-backend /app/.venv/bin/python /tmp/import_lingyi_knowledge.py `
  --sqlite /tmp/lingyi/storage/patient_profiles.db `
  --tcm-dir /tmp/lingyi/TCM_data `
  --pg-dsn postgresql://zhongyi:zhongyi_2026@postgres:5432/zhongyi_db --rollback
```

脚本回滚逻辑：
- `classic_texts`：`DELETE ... WHERE source_url LIKE 'lingyi://%'`（只删本脚本来源，安全）；
- `herbs` / `prescriptions`：按 LingYi 源库的 name 列表 `DELETE`；
  **注意**：若后续业务新增了同名本草/方剂，会被一并删除。生产环境执行前请先备份或改为按导入批次/时间戳回滚。

等价 SQL（手工回滚古籍）：

```sql
DELETE FROM classic_texts WHERE source_url LIKE 'lingyi://%';
```

整个过程没有 `TRUNCATE`/`DROP`，`accounts`、`admins`、`doctors` 等既有账号与业务表未触碰。

---

## 6. Qdrant 向量化评估

### 6.1 本系统现有 Qdrant 用法（调研结论）

| 文件 | 现状 |
|---|---|
| `backend/app/src/agent/memory/mem0_config.py` | Qdrant 仅用于 **mem0 记忆库**：`QDRANT_HOST`/`QDRANT_PORT`、集合 `tcm_memories`、embedding 维度默认 1536（OpenAI `text-embedding-3-small`） |
| `backend/app/src/agent/memory/tcm_memory.py` | mem0 + Qdrant 向量记忆 |
| `backend/app/src/agent/components/diagnose/nodes/complex/tools/vector_tools.py` | `from app.src.core.vector_store import ...`，但 **`app/src/core/vector_store.py` 不存在**；调用失败后走 mock 数据。即「医案向量检索」目前是空壳 |
| `backend/app/src/agent/data/embedder.py` | 已有 `OpenAIEmbedder`：读 `OPENAI_API_KEY` / `OPENAI_BASE_URL`（本环境即 APIYI），POST `/v1/embeddings` |
| Qdrant 实例现状 | 调研开始时 `GET /collections` 为空（无任何集合），服务器版本 **1.7.4** |

结论：**系统没有任何「古籍/本草」向量集合或业务查询链路**；古籍向量化需要新建独立集合，不能复用 `tcm_memories`（那是 mem0 的记忆结构）。业务侧暂未接入，本次只做数据侧可行性验证。

### 6.2 APIYI embedding 可用性（实测）

`backend/.env` 的 `OPENAI_BASE_URL=https://api.apiyi.com/v1`、`OPENAI_API_KEY=sk-...`（已配置）。`GET /v1/models` 返回 261 个模型，其中 embedding 相关：`bge-m3`、`text-embedding-3-small`、`text-embedding-3-large`、`multimodal-embedding-v1`、`qwen3-vl-embedding`、`bge-reranker-v2-m3`。

`POST /v1/embeddings` 实测：

| 模型 | 结果 |
|---|---|
| `bge-m3` | ✅ 200，**1024 维**，中文正常 |
| `text-embedding-3-small` | ✅ 200，1536 维 |
| `qwen3-vl-embedding` | ❌ 400（该模型需多模态专用端点，不适配 OpenAI `/embeddings` 文本入参） |

**采用 `bge-m3`（1024 维，中文语义效果好）**，新建集合 `tcm_classics`，与 mem0 的 1536 维 `tcm_memories` 互不影响。

### 6.3 实现与实测

脚本：`zhongyi-agentic/backend/scripts/import_classics_vectors.py`

```powershell
docker cp zhongyi-agentic/backend/scripts/import_classics_vectors.py zhongyi-backend:/tmp/
docker exec zhongyi-backend /app/.venv/bin/python -u /tmp/import_classics_vectors.py `
  --pg-dsn postgresql://zhongyi:zhongyi_2026@postgres:5432/zhongyi_db `
  --limit 0 --batch-size 64 --concurrency 4 --skip-existing `
  --query "太阳病 脉浮 头项强痛"
```

设计要点：
- 从 `classic_texts` 读 `id/title/chapter/section/article_number/content/source_url`；
- 按批调用 APIYI `/v1/embeddings`（失败自动退避重试、批量被拒时逐条重试）；`--batch-size 64 --concurrency 4` 实测约 4–5 s/64 条；
- 集合 `tcm_classics`，`Cosine`，1024 维；payload 含完整正文 + 标题/章节/条文号，便于检索后直接回填上下文；
- point id = `uuid5(固定命名空间, "lingyi://classic/<classic_texts.id>")`，**同一行重复 upsert 不产生重复点**（幂等）；
- `--skip-existing` 先 scroll 出已有点 id 再跳过，支持**断点续跑**（本任务因单次后台命令约 10 分钟上限，分 3 段跑完：1248 → 3808 → 5034，最终无重复）；
- 建 `title`/`chapter` 关键字 payload 索引，支持按书过滤；
- 带 `--query` 时用同一模型做一次相似度检索自测（Qdrant REST `/points/search`，兼容 1.7.4 服务端）。

实测结果：
- `collection tcm_classics` 创建成功，**points_count = 5034**（全部古籍段落），`GET /collections` 可见，状态 green；
- 检索自测「太阳病 脉浮 头项强痛」：Top1 = 《伤寒论·辨太阳病脉证并治法上》「太阳之为病，脉浮，头项强痛而恶寒。」score=0.8645，Top2/Top3 为《脉经》相关条文。

注意事项：
- 容器内 `qdrant-client 1.17.1` 与服务器 `1.7.4` 版本不匹配：客户端 `query_points` 调用 `/points/query`（1.10+ 才有）会 404，客户端 `search()` 方法已移除；脚本检索自测改用 REST `/collections/{name}/points/search`，创建/upsert/scroll 正常，已设 `check_compatibility=False`。长期建议统一版本。
- 业务代码目前**不会**查询 `tcm_classics`；接入需另派知识接线任务（本次按要求未改业务代码）。
- 如果要给本草/方剂也做向量检索，建议单独集合（如 `tcm_herbs`/`tcm_prescriptions`），不要混进古籍集合。

### 6.4 Qdrant 实测输出

```
待向量化古籍段落：5034 条（集合 tcm_classics，模型 bge-m3，维度 1024）
复用已有集合 tcm_classics（现有 5034 点）
--skip-existing：跳过已有点 5034 条，待处理 0 条
全部已存在，集合点数 5034，无需处理

查询：太阳病 脉浮 头项强痛
  1) score=0.8645 《伤寒论》辨太阳病脉证并治法上 条文=-
     太阳之为病，脉浮，头项强痛而恶寒。
  2) score=0.7540 《脉经》病发汗吐下以后证第八 条文=-
     太阳病，脉浮而动数，浮则为风，数则为热，动则为痛，数则为虚。头痛发热，微盗汗出，而反恶寒，其表未解。
  3) score=0.7393 《脉经》病可发汗证第二 条文=-
     太阳病，十日以去，脉浮细，嗜卧，此为外解。设胸满，胁痛，与小柴胡汤。脉浮者，属麻黄汤。
```

Qdrant HTTP 侧证据：

```
GET http://127.0.0.1:7645/collections/tcm_classics
→ {"status":"green","points_count":5034,"vectors_count":5034,
   "config":{"params":{"vectors":{"size":1024,"distance":"Cosine"}}},
   "payload_schema":{"title":{"data_type":"keyword"},"chapter":{"data_type":"keyword"}}}
```

---

## 7. 已知限制与后续建议

1. **本草/方剂数据版权是最大风险**：生产前必须替换或授权（见 §2.2）；古籍公版但底本整理来源需注明。
2. **源字段缺失**：拼音、拉丁名、分类、贮藏、制法、方剂用法用量/证候适应/临床运用等源没有数据，未编造，保持 NULL；如业务必需，需引入第二数据源（如药典/教材授权库）。
3. **模型校验约束**：`herbs.nature`/`flavor` 的 SQLModel validator 只接受单字枚举，因此五味多味被压缩为单字、药性归一到寒热温凉平；完整原文可在 `effect`/`indication` 或源库中回查。
4. **方剂 composition 格式**：按源 JSON 数组落库（`[{"herb","dosage"}]`），与当前 `Prescription` 模型的 `Dict[str,str]` 声明不一致；业务接线时需转换或调整模型。
5. **古籍切段是规则驱动**：CText 清洗文件存在整页重复与目录混排，已按内容哈希去重；`脉经` 的篇章过渡依赖 `XXX第N》` 行式，极端情况下可能有个别章节归属偏差，可通过 `source_url` 与原文行号追溯（当前未保存行号，后续可加）。
6. **未导入的表**：`syndromes`、`symptoms`、`medical_cases`、`contraindications` 源无对应结构化数据（LingYi `contraindications` 38 条可并入 herbs，但字段语义不同，暂未动）；Neo4j 图谱侧也未写入（不在本任务范围）。

---

## 8. 文件与可复现性

| 文件 | 说明 |
|---|---|
| `zhongyi-agentic/backend/scripts/import_lingyi_knowledge.py` | 幂等导入脚本（SQLite -> PostgreSQL），支持 `--dry-run` / `--rollback` |
| `zhongyi-agentic/backend/scripts/import_classics_vectors.py` | 古籍段落 -> APIYI embedding -> Qdrant `tcm_classics`（幂等 upsert） |
| `docs/knowledge-import.md` | 本文件：来源/许可、映射表、命令、幂等与回滚、Qdrant 结论 |

复现顺序：先跑 `import_lingyi_knowledge.py`（PG 有数据），再跑 `import_classics_vectors.py`（从 PG 读古籍段落做向量）。

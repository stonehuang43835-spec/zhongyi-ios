# 灵动云康养知识库 · 五版块改造（2026-12-13）

> 用户规划：把康养知识库拆成 **5 个版块**，合并为「灵动云康养知识库」：
> ① 老人康养（= 现有知识库）② 孕妇康养 ③ 婴少儿康养 ④ 重病康养（重病/绝症群体）⑤ 常人康养（青少年 + 50 岁以下成年人）。
>
> 本文记录：**为什么不能靠现有分类切**、**怎么落地**、**语料从哪来**、**到什么程度可上线**。

---

## 0. 结论先行

| # | 结论 |
|---|---|
| 1 | **5 版块不是把库切成 5 份**。存量 361,940 条里 **98.8%（357,564 条）是跨人群基础层**（古籍 333,079 / 医案 12,900 / 症状 4,104 / 西药 3,269 / 方剂 1,855 / 证型 943 / 中药 614…），它们对所有人群都成立 |
| 2 | 只有约 **206 条** `health_topics` 能按现有 `category` 归属到具体人群（孕产 51 / 婴儿 67 / 老年 88） |
| 3 | 所以设计是 **「基础层 `base` + 5 个人群标签」**：任何人群问询都同时检索 `base` 与本版块，**基础层永不过滤** |
| 4 | 落地方式为 `docs.audience` 新列（**零 DDL、不改 PG 表**），构建期打标、检索期软过滤（本版块加分、非本版块降权**不丢弃**） |
| 5 | 已实现并通过 **69 项新增回归 + 35 项原有 kb_v2 回归（零回归）** |
| 6 | **已于 2026-12-13 17:52 在生产完成索引升级**：`schema_version=2`、`supports_audience=True`、361,940 条全部带版块；检索 P50 **6.8ms（带版块）vs 13.8ms（不带）**，未退化 |
| 7 | **但版块语料严重不均**：`base` 357,875（98.9%）/ `common` 3,707 / `child` 139 / `elder` 92 / `serious` 65 / `maternal` 62 —— 机制已可用，素材待补（见 §8，登记 `KBSEC-004`） |

---

## 1. 五版块定义

| 版块 | `audience` | 覆盖 | 现有可继承 |
|---|---|---|---|
| 老人康养（现有） | `elder` | 60+、失能失智、跌倒压疮、多重用药、安宁疗护 | `老年` 88 + `护理安全` 130（部分） |
| 孕妇康养 | `maternal` | 孕前/孕期/产后/哺乳 | `孕产` 51 + `妇儿老年` 5 |
| 婴少儿康养 | `child` | 0–6 岁婴幼儿 + 7–18 岁儿童青少年 | `婴儿` 67（**幼儿/学龄/青少年空白**） |
| 重病康养 | `serious` | 肿瘤/慢性肾病/心衰/COPD/卒中后/透析/术后（**照护导向**） | **无专属**，只能借指南 93 / 检验 136 |
| 常人康养 | `common` | 青少年 + 50 岁以下成年人常规康养 | `康养` 281 + `营养` 67 + `运动` 57 + `心理` 79 + `用药安全` 76 |
| **基础层** | `base` | 古籍/中药/方剂/证型/症状/医案/检验/西药/中成药/指南 | **357,564 条（98.8%）** |

---

## 2. 落地实现（已写代码）

### 2.1 索引层（`knowledge_v2/`）

| 文件 | 改动 |
|---|---|
| `models.py` | `Doc` 增 `audience` 字段；注释写明空串语义等同 `base`（存量零回归） |
| `builder.py` | `SCHEMA_VERSION` 1→**2**；`docs` 表增 `audience TEXT DEFAULT ''` + `idx_docs_audience(audience,kind)`；**`audience` 纳入 `index_version`**（改人群必须失效缓存）；`infer_audience()` 统一打标；`meta.audience_counts` 输出五版块分布 |
| `store.py` | `search()` / `_search_like()` 增 `audiences` 参数；`_rank_by_audience()` 软加权（本版块 ×1.35，非本版块 ×0.6，`base` ×1.0，**都不丢弃**） |
| `pipeline.py` | `search()` 透传 `audiences`；**`audiences` 进 `cache_key`**（否则孕妇/老人问同一句会串缓存） |
| `cards.py` | `topic_doc()` 透传 `category` 与 `audience`（见 §3 踩坑） |

### 2.2 判定层（新增 `service/kb_audience.py`）

**三级判定，优先级从高到低**：

1. **关键词**（问句问的是谁）——「我妈血压高吗」这类跨成员问句靠它；
2. **成员档案**（年龄/性别/孕产状态）——问句没点名时按本人判断
   （<18 `child` / 18–49 `common` / ≥60 `elder` / 50–59 不判）；
3. **兜底 `common`**——宁可给常人通用知识，也不给错人群的（孕期知识答给老人同样是灾难）。

**特异性排序**：孕妇 > 婴少儿 > 重病 > 老人 > 常人。
理由：「产后抑郁」归孕妇而非重病；「宝宝发烧」归婴少儿而非常人。

### 2.3 接入点

- `voice_controller._voice_kb_context_v2()` —— 语音/文字/ESP 的公共知识库入口，
  已按 `resolve(query)` 带版块检索；
- `dialog_voice_bridge` 复用同一函数，自动继承；
- `knowledge_service.search_classics_v2 / search_medical_v2 / search_knowledge_v2` 三个入口均支持 `audiences`，**且缓存 key 都带 `aud`**。

---

## 3. 踩到的两个真坑（已修，留作警戒）

1. **`audience IN (...)` 把软过滤写成了硬切**。
   初版在 SQL 里加 `AND d.audience IN (wanted + base)`，结果「老人在孕妇版块下检索」
   直接返回空——这不是软过滤，是硬切，违反「基础层永不过滤、非本版块降权不丢弃」。
   **改为不在 SQL 里过滤版块，只在 Python 侧按版块加权**。

2. **`topic_doc()` 不透传 `category`，导致所有 topics 全归 `common`**。
   初版把 `category` 只写进 `heading`（展示用），`infer_audience()` 拿不到
   → 实测 4 条孕产/婴儿/老年主题**全部落到常人版块**。
   修法：`topic_doc` 把原始 `category` 放进 `meta.category` 并允许直传 `audience`；
   `infer_audience` 同时认顶层 `category` 与 `meta.category`。

---

## 4. 语料来源调研结论（决定各版块优先级）

> 调研用 `web_fetch` 逐页核实；以下为**已确认可访问**的来源。
> `web_search` API 密钥失效（401）期间的结论同样适用。

### 4.1 硬结论（改变优先级）

| 结论 | 影响 |
|---|---|
| **WHO 中文内容默认 CC BY-NC-SA 3.0 IGO（禁止商用）** | WHO 内容**不能当 P0 语料**，只能"要点 + 原文链接"或商用前申请授权 |
| **`nhc.gov.cn` 对脚本一律 412 WAF** | 卫健委/国免程序/基本公卫规范**无法程序化获取**，须人工浏览器核验后入库 |
| **CDC（美国联邦政府作品，17 U.S.C. §105）= 公有领域，可商用** | ✅ 与 **NHS（OGL v3.0，署名即可商用）** 构成目前唯一「权威 + 可商用 + 可自译」组合 |
| 中文开源语料中**不存在**「孕产/儿科专用 + 明确可商用」数据集 | cMedQA2(GPL)、Huatuo-26M(无 LICENSE)、PromptCBLUE(无 LICENSE) 均不可直接商用 |

### 4.2 P0 立刻可入库（公有领域 / OGL）

| 版块 | 来源 | URL | 授权 |
|---|---|---|---|
| 婴少儿 | CDC 发育里程碑 0–5 岁 | https://www.cdc.gov/act-early/milestones/index.html | 公有领域，可整段翻译入库 |
| 婴少儿 | CDC 早期干预 | https://www.cdc.gov/act-early/index.html | 公有领域 |
| 孕妇 | NHS 孕期三件套（总览/保健/分娩） | https://www.nhs.uk/pregnancy/ | OGL v3.0，可改写 |
| 婴少儿 | NHS 婴幼儿健康 | https://www.nhs.uk/baby/health/ | OGL v3.0 |
| 重病 | NHS COPD / 慢性肾病 / 健康 A-Z | https://www.nhs.uk/conditions/ | OGL v3.0（剔除 Treatment 段） |
| 常人 | CDC 身体活动 | https://www.cdc.gov/physical-activity/php/about/index.html | 公有领域 |

### 4.3 P1 需授权（先以"要点 + 链接"上线）

| 版块 | 来源 | 说明 |
|---|---|---|
| 全部 | WHO 中文实况报道（喂养/早产/贫血/孕产妇死亡/新生儿死亡/麻疹/缓和医疗/癌症/身体活动/健康饮食/肥胖） | CC BY-NC-SA，商用须申请 |
| 常人 | 中国居民膳食指南 2022 八准则 + DRIs 2023 | 中国营养学会版权，署名 + 抽要点 |
| 重病 | NCCN 患者版·支持照护组（疲乏/恶心/痛苦/安宁疗护） | 保留所有权利，**只做引用锚点** |
| 重病 | 中国康复医学会团体标准（良肢位/心脏康复） | 公开可读，转载需授权 |

### 4.4 绝对不入库（只做就医指引）

- 化疗/靶向/免疫方案与周期；
- 药物名 + 剂量 + 滴定规则（KDIGO 药物表 / GOLD 分级用药 / 胰岛素调整）；
- 透析处方、干体重设定；
- 任何"按体重计算药量"的内容；
- 自媒体/公众号/百科原站内容、真实病例、付费数据库（UpToDate / BMJ / 人卫教材）。

---

## 5. 元数据字段规划（五版块每条知识应带）

| 字段 | 现状 | 落点 |
|---|---|---|
| `audience` 适用人群 | ✅ 已加（索引 docs 列） | `knowledge_v2.builder` |
| 年龄段 | ⚠️ 仅医案 `patient_age`、检验 `ref_text` | 后续写 `meta.age_range`，值域 `<3/3-12/13-17/18-49/≥60` |
| 禁忌人群 | ⚠️ 有文本（herbs.contraindications 等） | 后续结构化为 `meta.contra_audiences[]` |
| 证据等级 | ❌ 全库无 | 新增 `meta.evidence_level`（A/B/C/古籍未验证） |
| 来源 / license | ✅ `docs.source` / `docs.license` | 已有 |
| 更新日期 | ❌ `topic_doc` 未带 `created_at` | 补 `meta.updated_at` |
| 红旗 / 就医边界 | ❌ 无字段，靠正文模板句 | 新增 `meta.red_flag` + `seek_care_after` |

> 以上 P1 字段先写 `meta_json`（零 DDL），稳定后再考虑升列。

---

## 6. 验证

```text
tests/test_kb_audience.py   69 passed, 0 failed   （新增）
tests/test_kb_v2.py         35 tests OK            （原有，零回归）
tests/test_analysis_scope_data_objects.py  29 passed  （原有）
tests/test_esp_app_parity.py               51 passed  （原有）
DEPLOY_CONSISTENCY_GATE PASS                          （10 文件 × 4 位置一致）
ISSUE_REGISTRY_GATE PASS (138 checks)
```

覆盖：版块归一、问句判定 11 例、档案判定 5 例、`resolve` 恒含 base、
存量分类口径（herb/classic/case/symptom/formula/drug → base；topic 按 category）、
端到端建索引 + 软过滤（本版块优先 / base 永不被过滤 / 不传 audiences 等价旧行为 /
非本版块降权不丢弃）、`audience` 与元数据进 `index_version`、`schema_version=2`、
**schema 1 旧索引向后兼容（不静默失效）**、元数据 16 项（证据等级/年龄段/红旗就医边界）。

---

## 7. 上线步骤（**已于 2026-12-13 17:52 完成**）

> **实际走的是「原地 ALTER + 分批 UPDATE」，不是全量重建。**
> 原因：服务器 **内存仅 3G、磁盘余量 77G**，索引 1.7GB / 36 万文档，
> 全量重建要重新从 PG 拉 36 万行 + 重建 FTS，OOM 与占满磁盘风险都实际存在，
> 且会长时间占用生产 IO。原地升级是毫秒级元数据操作，不动 `content`/FTS。

```text
[1] 备份  cp -a kb_v2.sqlite3 → kb_v2.sqlite3.bak5sec-20261213-175248（1.7G）
[2] dry-run  361,940 条，分布核对
[3] ALTER TABLE docs ADD COLUMN audience TEXT NOT NULL DEFAULT ''
            + CREATE INDEX idx_docs_audience(audience, kind)
[4] 分批 UPDATE（73 批 × 5000 行）audience + meta_json
[5] 写 meta：schema_version=2 / audience_counts / evidence_counts
[6] UPGRADE_DONE
```

**实测结果**：

| 指标 | 值 |
|---|---|
| `supports_audience` | True |
| `schema_version` | 2 |
| `DOCS` | 361,940 |
| audience 分布 | `base=357,875 / common=3,707 / child=139 / elder=92 / serious=65 / maternal=62` |
| evidence 分布 | `D=345,979 / C=8,086 / B=7,782 / A=93` |
| 检索 P50 | 带版块 **6.8ms** / 不带 13.8ms（**未退化，反而更快**） |
| 版块命中验证 | 「老人跌倒」→ `elder`；「婴儿辅食」→ `child`；「孕期营养」→ `maternal`；古籍仍可检索（`base` 永不过滤） |

> 回滚：`mv kb_v2.sqlite3.bak5sec-* kb_v2.sqlite3` 后重启 backend。

### 7.1 上线过程中修复的一个 P0（务必牢记）

**部署 schema 2 代码到 schema 1 索引上，会让知识库静默全失效。**

现象：代码无条件 `SELECT d.audience`，旧索引无该列 → `sqlite3.OperationalError`
→ 被 `except sqlite3.Error` 吞掉 → `search()` 返回空列表 → 知识库检索全空，
但服务健康检查仍 200、日志无异常（**最危险的一类故障**）。

修复：`KbStore.__init__` 探测 `PRAGMA table_info(docs)` 是否有 `audience`，
SQL 按列存在与否装配（`_has_audience`）；`_rank_by_audience` 对缺列行按 `base` 处理。
回归 `tests/test_kb_audience.py [12]` 用真实 schema 1 索引验证「仍能检索、不静默失效」。

**教训：索引 schema 变更必须「先升级索引、再部署代码」或「代码兼容两代 schema」。**

---

## 8. 后续（P1/P2）

### 8.1 第一轮语料补齐（2026-12-13 已上线）

共采集入库 **858 条**权威语料（NHS OGL v3.0 可商用 846 + CDC 公有领域 12）：

| 版块 | 补齐前 | 补齐后 | 目标 150 |
|---|---:|---:|---|
| maternal 孕妇 | 62 | **176** | ✅ |
| child 婴少儿 | 139 | **260** | ✅ |
| serious 重病 | 65 | **179** | ✅ |
| elder 老人 | 92 | **153** | ✅ |
| common 常人 | 3,707 | 4,117 | ✅ |
| base 基础层 | 357,875 | 357,875 | 不变（永不过滤） |

生产：`DOCS=362,760`、`schema=2`、三容器 healthy、`DEPLOY_CONSISTENCY_GATE PASS`。

**采集合规**：NHS `/conditions/`（640 页）+ `/pregnancy/` + `/baby/` + `/live-well/`，
robots.txt 的 `User-agent: *` 段未禁这些路径；每条都带来源 URL + OGL 署名；
CDC 为美国联邦政府作品（17 U.S.C. §105）可商用。
**安全过滤**：剂量/处方/滴定/透析处方/按体重算药量一律整段丢弃（`_BLOCK_PATTERNS`）。

### 8.2 仍存的两个真问题

1. **中文语义检索不足**（`KBSEC-005`）：新语料正文是「英文要点 + 术语对照」，
   FTS 里中文关键词几乎为零。已用 `add_zh_keywords.py` 补 `【中文关键词】` 行
   （辅食 4→23、化疗 129→141、透析 0→34、母乳→174），
   真实问句命中率 **0/12 → 7/12**。剩余 5 条（「孕妇能吃螃蟹吗」「骨质疏松吃什么」等）
   属中文语义问题，需**真正的中文要点改写**或中文 embedding 语义召回。

2. **古籍在 base 里权重天然偏高**（`KBSEC-004` 收尾项）：古籍正文长、词频高，
   bm25 分比新采短条目高一个量级。已把本版块权重从 ×1.35 提到 **×2.0**
   （非本版块 ×0.5、base ×0.85），「心衰日常照护」「老年痴呆怎么照护」等已能排到 top1；
   但「化疗期间吃什么」top3 仍被医案挤占，需继续调权或做版块内二次排序。

### 8.3 下一步（按性价比）

1. **中文要点改写**：把 858 条的英文要点改写成真正的中文段落（可用线上 LLM 批处理，
   按 `dialog_voice_bridge` 的模型配置），这是命中率从 7/12 提到 10/12+ 的唯一有效路径；
2. **补 elder/serious 余量**：目前 153/179 刚过线，建议各再补 50 条冗余；
3. **补元数据**：`contra_audiences`（禁忌人群）与 `seek_care_after`（就医时机）
   目前只有程序默认值，需人工校正；
4. **硬过滤灰度**：语料够量后可对本版块做硬过滤；
5. **多语种同步**：`health_topic_translations` 补人群标签；
6. **运营看板**：把 `audience_counts` / `evidence_counts` 接入知识库健康检查页面。

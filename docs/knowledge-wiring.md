# 知识接线（Knowledge Wiring）—— 把 PostgreSQL 中医知识接进对话与只读 API

> 目标：已导入 PostgreSQL 的本草（herbs，≈614 行）、方剂（prescriptions，≈1855 行）、
> 古籍条文（classic_texts，>100 行，实际 5034 行）不再是"沉睡的数据"，而是真正参与
> **对话链路**与**只读 API**。
>
> 本次改动只做"接线"，不改数据库结构、不改前端、不重建镜像：知识查询走**纯只读 SQL**，
> 对话节点在检索失败时**必须降级**，不能因为知识库或 LLM 异常打断问诊流程。

---

## 1. 背景：为什么只导入数据不够

导入脚本把 LingYi 知识写进了 `herbs` / `prescriptions` / `classic_texts`，但：

1. `backend/app/src/agent/components/herb/handlers.py` 与
   `prescription/handlers.py` 当时是 `return {}` 空实现（原 Neo4j 逻辑整段注释），
   `handle_herb_query` / `handle_prescription_query` 节点即使被路由命中也不会产生任何
   回答，因此**数据库里有数据，对话里却回答不出来**；
2. 古籍条文没有检索入口，前端/其他服务也无法只读消费这些数据。

本任务就是补上"最后一公里"：**handler 查库 → LLM 组织 → 降级兜底**，并补一组只读 API。

---

## 2. 数据来源与检索字段

ORM：`backend/app/src/model/herb_models.py`（`Herb` / `Prescription` / `ClassicText`），
实际表结构以 PostgreSQL 为准（`docker exec zhongyi-postgres psql -U zhongyi -d zhongyi_db -c "\d herbs"`）。

| 表 | 行数（实测） | 主要检索字段 | 其他字段 |
|---|---|---|---|
| `herbs` | 614 | `name`、`pinyin`、`latin_name`、`effect`（功效）、`indication`（主治）、`meridian`（归经） | 性味 `nature`/`flavor`、用法用量、禁忌、配伍禁忌、炮制、贮藏 |
| `prescriptions` | 1855 | `name`、`source`（出处）、`category`、`indication`、`syndrome_adaptation`、`clinical_notes`、`composition`（JSON 组成，转文本匹配药名） | 制法、用法用量、禁忌、加减变化 |
| `classic_texts` | 5034（伤寒论 805、金匮要略 842、素问 1423、脉经 1317、神农本草经 364、温病条辨 283） | `title`、`chapter`、`section`、`content`、`translation`、`annotation`、`clinical_application` | `article_number`、`related_syndromes`、`related_prescriptions`、`source_url` |

检索实现（`knowledge_service.py`）要点：

- **按列查询而非整实体查询**：`select(Herb.id, Herb.name, ...)`，避免历史脏数据
  （例如 `nature=''` 不满足模型校验）导致整页 500；
- **名称优先**：`ORDER BY (name = 关键词) DESC, (name LIKE '关键词%') DESC, name`，
  精确命中的"黄芪"排在"黄芪多糖"之类之前；
- **ILIKE 模糊匹配**：中文无需分词，`%关键词%` 即可；方剂 `composition` 是 JSON 列，
  用 `CAST(composition AS TEXT) ILIKE` 按组成药名反查（如搜"桂枝"能命中含桂枝的方）；
- **条数上限** `MAX_LIMIT = 100`，`limit` 非法值自动夹到 `[1, 100]`，防止只读接口被滥用；
- **纯只读**：只执行 SELECT，复用 `async_db_manager.get_session()`（与 FastAPI `get_db`
  同一连接池），不提交任何业务写事务。

---

## 3. 对话链路接入

### 3.1 改动文件

```
backend/app/src/service/knowledge_service.py                 # 新增：只读查询服务
backend/app/src/agent/components/herb/handlers.py            # 重写：查库 + LLM + 降级
backend/app/src/agent/components/prescription/handlers.py    # 重写：查库 + LLM + 降级
backend/app/src/controller/knowledge_controller.py           # 新增：只读 API
backend/app/src/controller/__init__.py                       # 注册 knowledge_router
backend/app/src/common/config/app_config.py                  # register_routers 挂载
backend/app/src/agent/tcm_states.py                          # 修复：TCMQueryType 补 "tcm-herb"
backend/tests/test_knowledge_api.py                          # 新增：unittest
docs/knowledge-wiring.md                                     # 本文档
```

**顺带修复的前置阻塞**（否则药材 handler 永远走不到）：`tcm_states.py` 的
`TCMQueryType` Literal 只列了 `tcm-chat / tcm-wellness / tcm-diagnose /
tcm-prescription / additional-info`，而 `components/router/router.py` 的 `intent_map`
会产出 `"tcm-herb"`，导致 `TCMRouter(query_type="tcm-herb")` 触发 pydantic
`literal_error`，`analyze_and_route_query` 抛异常后走 `state.error` → 直接进入
`middleware_after`，**任何药材问题都得到空回答**。本次在 Literal 中加入 `"tcm-herb"`。
（同类问题：舌诊路由会产出 `"tcm-image"`，也不在 Literal 中，属既有问题，不在本任务范围，
已记录给 Lead。）

**未改动**（按任务约束）：`chat_servcie.py`、`tcm_validators.py`（另一 teammate 的安全
校验）、frontend、docker-compose、DB schema、`tcm_builder.py`、路由与状态定义。
handler 的函数签名、返回结构（`answer` / `steps` / `herbs` / `prescriptions` / `classics`）
与改前完全一致，因此 `tcm_builder.py` 的图编排无需任何修改。

### 3.2 执行流程

```
用户："黄芪有什么功效？"
  └─ middleware_before（安全/上下文，既有）
     └─ analyze_and_route_query（LLM 意图识别：herb + entities.herbs=["黄芪"]）
        └─ handle_herb_query                ← 本次接线
           ├─ knowledge_service.search_for_herb(query, herb_names)
           │    ├─ 先按实体名查 herbs（name/pinyin/功效/主治/归经 ILIKE）
           │    ├─ 实体无命中 → 整句关键词回退
           │    └─ search_related_classics() 补充古籍条文（书名/药名/方名）
           ├─ 命中 → 拼结构化资料块 → LLM（复用 get_llm(state.llm_config)）组织回答
           ├─ 无命中 → 明确写"知识库中未检索到「X」的收录信息" + 通用科普
           └─ LLM 异常 → 直接输出知识库结构化知识（降级不报错）
        └─ middleware_after → END
```

`handle_prescription_query` 同构：实体 `prescriptions` / `syndromes` → `prescriptions`
表检索（方名/出处/主治/证候/组成）→ 古籍条文补充 → LLM → 降级。

### 3.3 返回值与 steps

handler 返回（LangGraph 状态增量，`reduce_list` 会与中间件 steps 合并）：

```json
{
  "answer": "黄芪：性温，味甘，归脾、肺经。功效补气升阳……",
  "steps": [
    "药材知识检索: 命中 1 条（来源: PostgreSQL herbs 表）",
    "命中药材: 黄芪",
    "古籍条文参考: 命中 2 条（来源: PostgreSQL classic_texts 表; 神农本草经）",
    "LLM 基于药材知识库检索结果组织回答完成"
  ],
  "herbs": [{"name": "黄芪", "nature": "温", "flavor": ["甘"], "effects": ["补气升阳", "..."], "...": "..."}],
  "classics": [{"book_name": "神农本草经", "chapter": "上品", "content": "黄芪，味甘微温……"}]
}
```

- `steps` 明确写出**命中条数 + 数据来源表**（PostgreSQL herbs/prescriptions/classic_texts），
  前端"检索到 X 条知识"直接可用；
- `herbs` / `prescriptions` / `classics` 使用 `tcm_states.py` 既有 Pydantic 模型
  （`HerbInfo` / `PrescriptionInfo` / `ClassicReference`），非流式响应 `Data.herbs` 等字段
  因此自动可用；
- `handle_herb_query` / `handle_prescription_query` 已在 `tcm_service._ANSWER_STREAM_NODES`
  白名单中，LLM 的 token 级流式输出无需改动即可透传给前端（SSE `type=content`）。

---

## 4. 只读 API（无密钥）

`knowledge_controller.py`，prefix `/api/v1/knowledge`，响应信封与项目其它接口一致
（`RequestId/Code/Message/HostId/Data/Success`）：

| 方法 | 路径 | 参数 | 说明 |
|---|---|---|---|
| GET | `/api/v1/knowledge/herbs` | `q`（≤100字）、`limit`（1-100，默认10） | 药材：名称/拼音/功效/主治/归经模糊检索；`q` 空时按名称浏览 |
| GET | `/api/v1/knowledge/prescriptions` | `q`、`limit` | 方剂：方名/出处/主治/证候/组成模糊检索 |
| GET | `/api/v1/knowledge/classics` | `q`、`title`、`limit` | 古籍条文：书名/章节/内容检索，`title` 可限定书名 |
| GET | `/api/v1/knowledge/stats` | — | 三表行数 + `available`，用于验收/健康检查 |

### 4.1 curl 示例

```bash
# 1) 药材：黄芪
curl -s "http://localhost:7640/api/v1/knowledge/herbs?q=%E9%BB%84%E8%8A%AA&limit=2"

# 2) 方剂：桂枝汤（返回 composition 规整为 [{"herb":"桂枝","dosage":"9g"}, ...]）
curl -s "http://localhost:7640/api/v1/knowledge/prescriptions?q=%E6%A1%82%E6%9E%9D%E6%B1%A4&limit=2"

# 3) 古籍：伤寒论条文
curl -s "http://localhost:7640/api/v1/knowledge/classics?q=%E4%BC%A4%E5%AF%92%E8%AE%BA&limit=2"

# 4) 数据统计（未导入时应显示 0 且 available=false）
curl -s "http://localhost:7640/api/v1/knowledge/stats"
```

### 4.2 响应样例（节选）

```json
{
  "RequestId": "…", "Code": "Success", "Message": "查询到 1 味药材", "Success": true,
  "Data": [{
    "id": "ce962bc6-…", "name": "黄芪", "nature": "温", "flavor": "甘",
    "meridian": "脾、肺",
    "effect": "补气升阳，固表止汗，利水消肿，生津养血，行滞通痹，托毒排脓，敛疮生肌",
    "indication": "气虚乏力；食少便溏；中气下陷；表虚自汗；气虚水肿",
    "usage_dosage": "9-30g", "source_table": "postgres.herbs", "matched_by": "name"
  }]
}
```

方剂额外提供 `composition`（list[{herb,dosage}]）与 `composition_text`（"桂枝9g、芍药9g…"）；
古籍提供 `title/chapter/article_number/content/translation/annotation/clinical_application`。
`matched_by` 标注命中字段（name/effect/indication/composition/book…），便于解释检索结果。

---

## 5. 降级策略（三层，逐级兜底）

| 层 | 触发条件 | 行为 | steps 标记 |
|---|---|---|---|
| L1 正常 | DB 有命中 | 检索结果 → LLM 组织回答 | `药材知识检索: 命中 N 条（来源: …）` |
| L2 无命中 | DB 查询成功但 0 条 | 明确告知"知识库中未检索到「X」的收录信息"，再由 LLM 给通用科普；确定性兜底文案同样以该句开头 | `药材知识检索: 未命中（来源: …）` |
| L3 检索异常 | DB 连接/查询异常 | 记录 error 日志，不抛异常，继续只用 LLM 通用回答 | `药材知识库检索失败（降级为通用回答）: …` |
| L4 LLM 异常 | 未配置模型/网关失败/空响应 | 直接输出知识库结构化知识（名称、性味归经、功效主治、用法用量、禁忌 + 安全声明），**绝不报错中断对话** | `LLM 不可用，已降级为结构化知识输出: …` |

安全兜底：回答末尾追加固定免责声明（"仅供学习参考，不能替代面诊……请咨询执业中医师"），
涉及配伍禁忌时提示禁忌；`chat_servcie.py` 中既有的十八反/十九畏确定性校验不受影响。

---

## 6. 与 RAG / Qdrant 的关系

当前知识接线是 **SQL 精确/模糊检索（deterministic retrieval）**，不是向量检索：

- **优点**：零外部依赖（不需要 embedding 模型与 Qdrant collection）、结果可解释
  （`matched_by` 指明命中字段）、时延低（同库 LIKE，毫秒级）、部署简单；
- **局限**：不理解同义改写（"补气的药"能命中功效含"补气"的条目，但"气虚用什么药"
  这类语义问题命中率有限）、不做跨表语义融合。

项目已有的向量能力（`qdrant` 容器、`backend/app/src/agent/components/diagnose/nodes/complex/tools/vector_tools.py`、
`app/src/agent/data/embedder.py`）属于辨证子图的 RAG 链路，与本次知识接线是互补关系：

```
                    ┌─ SQL 知识检索（本次接线，结构化字段精确命中）
用户问题 ─→ 意图路由 ┤
                    └─ 向量 RAG（既有，语义相似 / GraphRAG）
                            ↓
                     合并为上下文 → LLM 组织回答
```

建议的融合顺序（后续迭代）：SQL 命中优先作为"权威事实"（性味归经/组成/出处），
向量检索作为"补充语义召回"，两者去重后一起交给 LLM，并在 `steps` 中分别注明来源。

---

## 7. 后续扩展

1. **向量混合检索**：为 herbs/prescriptions/classic_texts 生成 embedding 写入 Qdrant，
   `knowledge_service` 增加 `semantic_search_*`，与现有 SQL 检索做 RRF/加权融合；
2. **全文索引**：数据量大后可加 `pg_trgm` GIN 索引（`name/effect/indication/content`），
   把 `ILIKE '%kw%'` 从顺序扫描升级为索引扫描；当前 6~7k 行规模无需；
3. **别名/异名表**：`herbs` 表无别名列，当前用 `pinyin` / `latin_name` 兜底；
   若补 `aliases` JSON 列，可在 `_herb_matched_by` / 检索条件中直接加入；
4. **缓存**：`stats` 与热门词检索可加 Redis 短 TTL 缓存（`redis_manager` 已就绪），
   注意保持"只读 + 可失效"；
5. **权限**：当前按任务要求无密钥开放（只读、无敏感用户数据）；若对外网暴露，
   应在 `AuthContextMiddleware` 基础上加限流/鉴权；
6. **古籍进入对话**：本次已把 `classic_texts` 作为 herb/prescription handler 的引用补充
   （`classics` 字段 + steps）。可进一步为"条文查询"单独增加路由节点（如
   `handle_classic_query`），复用 `knowledge_service.search_classics`。

---

## 8. 验证方式

### 8.1 同步改动进容器（不重建镜像，仅验证用）

```bash
docker cp app/src/service/knowledge_service.py       zhongyi-backend:/app/app/src/service/knowledge_service.py
docker cp app/src/controller/knowledge_controller.py zhongyi-backend:/app/app/src/controller/knowledge_controller.py
docker cp app/src/controller/__init__.py             zhongyi-backend:/app/app/src/controller/__init__.py
docker cp app/src/common/config/app_config.py        zhongyi-backend:/app/app/src/common/config/app_config.py
docker cp app/src/agent/components/herb/handlers.py        zhongyi-backend:/app/app/src/agent/components/herb/handlers.py
docker cp app/src/agent/components/prescription/handlers.py zhongyi-backend:/app/app/src/agent/components/prescription/handlers.py
docker cp app/src/agent/tcm_states.py                zhongyi-backend:/app/app/src/agent/tcm_states.py
docker cp tests/test_knowledge_api.py                zhongyi-backend:/app/tests/test_knowledge_api.py
docker restart zhongyi-backend
docker ps --filter name=zhongyi-backend     # 等待 healthy
```

### 8.2 只读 API 实测

见 §4.1 的三条 curl。

### 8.3 对话实测（用户账号现场注册）

```bash
# 注册 + 登录
curl -s -X POST http://localhost:7640/api/v1/users/register \
  -H 'Content-Type: application/json' \
  -d '{"username":"kbtest01","email":"kbtest01@example.com","password":"test123456"}'

curl -s -X POST http://localhost:7640/api/v1/users/login \
  -H 'Content-Type: application/json' \
  -d '{"email":"kbtest01@example.com","password":"test123456"}'
# 取 Data.access_token 作为 Bearer token

# 非流式对话（model_configuration 用库里已启用的 gitcc 供应商 + deepseek-v4-flash）
curl -s -X POST http://localhost:7640/api/v1/chat/generate \
  -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' \
  -d '{"user_id":"<user_id>","conversation_id":"conv-kb-1","query":"黄芪有什么功效？",
       "stream":false,
       "model_configuration":{"provider_id":"b0000001-0000-4000-8000-000000000001",
         "model_id":"43020a02-549c-42df-9152-84d8797149f4",
         "model_name":"deepseek-v4-flash","temperature":0.3,"max_tokens":1500}}'
```

期望：`Data.query_type` 为 `tcm-herb`（问方剂时为 `tcm-prescription`），
`Data.steps` 含"药材知识检索: 命中 N 条（来源: PostgreSQL herbs 表）"。

### 8.4 unittest

```bash
docker cp tests/test_knowledge_api.py zhongyi-backend:/app/tests/test_knowledge_api.py
docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_knowledge_api -v
```

数据未导入时用例会 `skipTest` 并说明（`stats` 三表任一为 0），导入完成后重跑即变真实校验。
宿主上也可直接跑：`cd zhongyi-agentic/backend && python -m unittest tests.test_knowledge_api -v`。

### 8.5 最终交付注意

`docker cp` 只用于运行时验证，**镜像内代码仍是旧的**。Lead 最终需要：

```bash
docker compose -f docker-compose.full.yml build backend
docker compose -f docker-compose.full.yml up -d backend
```

确保本任务改动的文件进入镜像，否则重建后会回退为空实现/无路由。

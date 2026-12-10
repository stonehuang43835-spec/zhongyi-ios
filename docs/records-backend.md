# 健康档案后端实现说明（个人 / 家庭）

> 对应共享任务 task-10（档案接线）与 task-13（删除/替换、版本历史、interrupt 记录、权限）。
> 契约见 [records-architecture.md](./records-architecture.md)（Lead 定稿），
> 数据模型见 `zhongyi-agentic/backend/app/src/model/records_models.py`（10 张新表，不改旧表）。
> 权限模型见 [records-permissions.md](./records-permissions.md)。
> 本文档说明后端实现、接口清单、自动更新规则、上传/OCR 限制与运维注意事项。

---

## 1. 实现文件

| 文件 | 说明 |
|---|---|
| `backend/app/src/service/records_service.py` | 家庭/成员 CRUD、默认建档、完整档案聚合、档案合并 + remove/replace、版本历史/回滚、时间线、体检、文档上传/解析、pending apply/reject、对话关联、成员级权限断言 |
| `backend/app/src/service/records_auto_update.py` | 规则抽取（症状/病程/过敏/用药/既往史/检查指标）、对话事件与 pending 建议生成管线 |
| `backend/app/src/controller/records_controller.py` | `/api/v1/records` 全部端点（pydantic 请求模型 + 统一响应信封），含 versions/restore |
| `backend/app/src/controller/__init__.py` | 注册 `records_router` |
| `backend/app/src/common/config/app_config.py` | `register_routers()` 挂载档案路由 |
| `backend/app/src/service/chat_servcie.py` | 最小侵入接入：生成前关联默认成员，流式/非流式/恢复流结束后 `BackgroundTasks` 跑 `after_chat` |
| `backend/app/src/agent/tcm_service.py` | interrupt（多轮追问）时补记健康档案时间线/pending（幂等，异常只记日志） |
| `backend/tests/test_records.py` | 纯函数 + 版本/权限/interrupt 单元 + HTTP 冒烟 |
| `docs/records-permissions.md` | 成员级权限规则矩阵与示例 |

**未改动**：既有 24 张表结构、前端、其他业务代码（仅 `chat_servcie.py`/`tcm_service.py` 按要求接入）、既有业务数据。

---

## 2. 表关系

```
accounts ──1:N── health_families（owner_account_id）
                     │1:N
                     ▼
                family_members（account_id 可空=家属代管；is_default 每个家庭仅 1 个）
                     │1:1                │1:N                    │1:N
                     ▼                   ▼                       ▼
              member_profiles      health_documents        health_events（时间线）
                     │1:N                 │1:N                  profile_updates（pending 建议）
                     ▼                    ▼
        member_profile_versions    health_checkups ──1:N── health_checkup_items

conversations ──1:1── conversation_member_links（conversation_id PK, member_id, family_id）
```

- 对话与成员通过**关联表**挂接，不 ALTER `conversations`；
- 一次对话只归属一个成员；`linked_by=auto`（默认成员）/`manual`（用户改绑）；
- 软约束：删除家庭要求 owner 且家庭内只有本人一个成员（否则 400），删除时级联清理子表（含版本快照）；
- `member_profile_versions`：每次档案变更写一条 `{version, snapshot(档案块), change_type, changed_by, note}` 快照，
  仅保留最近 **50** 条。

---

## 3. 接口清单（前缀 `/api/v1/records`，全部需用户 Bearer token）

统一响应信封：`{RequestId, Code, Message, HostId, Data, Success}`；业务错误 400/401/403/404。

### 3.1 家庭
| 方法 | 路径 | 说明 |
|---|---|---|
| POST | `/families` | 创建家庭，自动创建"本人"成员+空档案 |
| GET | `/families` | 家庭列表；**首次调用自动创建"我的家庭/本人"**；返回 `{items, default_family_id, default_member_id}` |
| GET | `/families/{family_id}` | 家庭详情 + 成员列表 |
| PATCH | `/families/{family_id}` | 改 name/remark |
| DELETE | `/families/{family_id}` | 仅 owner 且家庭只有 1 个成员时允许，级联删除 |

### 3.2 成员与档案
| 方法 | 路径 | 说明 |
|---|---|---|
| POST | `/families/{family_id}/members` | 创建成员+空档案；`link_self=true` 绑定当前账号并设默认 |
| GET | `/families/{family_id}/members` | 成员列表 `{items,total}` |
| GET | `/members/{member_id}` | **完整档案**：member+family+profile+checkups(5)+documents(10)+events(20)+pending_updates+conversation_count |
| PATCH | `/members/{member_id}` | 个人信息（name/relation/gender/birth_date/phone/id_no_masked/blood_type/avatar_url） |
| PATCH | `/members/{member_id}/profile` | 档案变更：旧合并 + `remove` 删除 + `replace` 替换（见 §4），version+1 并写版本快照 |
| GET | `/members/{member_id}/versions?limit=&offset=&include_snapshot=` | 版本历史（新→旧）`{items,total,limit,offset,retention,current_version}` |
| POST | `/members/{member_id}/versions/{version}/restore` | 回滚到指定快照并生成新版本（change_type=rollback），body `{note?}` |
| POST | `/members/{member_id}/set-default` | 设为对话默认成员（同家庭只留一个；仅 owner） |

### 3.3 时间线 / 体检 / 文档
| 方法 | 路径 | 说明 |
|---|---|---|
| GET | `/members/{member_id}/timeline?limit=&offset=&event_type=` | 事件倒序 `{items,total,limit,offset}` |
| POST | `/members/{member_id}/events` | 手工事件 |
| POST | `/members/{member_id}/checkups` | 体检+指标（自动按参考范围标记 abnormal/flag），并写 exam 事件 |
| GET | `/members/{member_id}/checkups` | 体检列表（含 items） |
| POST | `/members/{member_id}/documents` | **multipart**：`file` + `doc_type` + `title?`；先落盘、后台解析 |
| POST | `/documents/{document_id}/parse` | 手动（重新）解析，同步返回解析结果 |
| GET | `/members/{member_id}/documents` | 文档列表 `{items,total}` |
| GET | `/documents/{document_id}` | 文档详情（含 `raw_text/extracted/status/error`） |

### 3.4 待确认更新
| 方法 | 路径 | 说明 |
|---|---|---|
| GET | `/members/{member_id}/updates?status=pending` | 待确认建议列表 |
| POST | `/updates/{update_id}/apply` | 合并 patch → profile，status=applied，写时间线事件 |
| POST | `/updates/{update_id}/reject` | status=rejected（body `{reason?}`） |

### 3.5 对话关联 & 统计
| 方法 | 路径 | 说明 |
|---|---|---|
| GET | `/members/{member_id}/conversations?limit=` | 成员关联对话列表 |
| POST | `/conversations/{conversation_id}/link` | body `{member_id}`，手动改绑（覆盖 auto） |
| GET | `/stats` | 10 张档案表行数（运维/验收用，只读） |

---

## 4. 档案变更语义（合并 / 删除 / 替换 + 版本快照）

`PATCH /members/{member_id}/profile` 请求体是分块 JSON，支持三种写法（可混用）：

```json
// ① 旧行为：直接合并
{
  "allergies": [{"name": "青霉素"}],
  "basic_info": {"height": 170},
  "constitution": "阳虚质",
  "tags": ["敏感体质"]
}

// ② remove：按去重键删除数组条目（数组块才支持）
{
  "remove": {
    "allergies": [{"name": "花粉"}],
    "medications": [{"drug": "阿司匹林"}],
    "tags": ["易疲劳"]
  }
}

// ③ replace：整体替换指定数组（不追加、不去重）
{
  "replace": {"allergies": [{"name": "青霉素"}, {"name": "尘螨"}]}
}
```

| 类型 | 字段 | 语义 |
|---|---|---|
| 数组块 | past_history / family_history / allergies / medications / surgeries / vaccinations / supplements / tags | **append + 去重**：按 `name`/`drug`/`herb`/`allergen`/`vaccine`/`surgery`/`item`/`title` 关键字；字符串按 strip+lower；保留原顺序 |
| 字典块 | basic_info / lifestyle | **浅合并**：patch 覆盖同名 key，其余保留 |
| 标量块 | constitution / notes | **覆盖**（patch 非 null 时） |
| `remove` | 仅数组块 | **删除**：按与合并相同的去重键匹配后移除；不存在的条目静默忽略 |
| `replace` | 仅数组块 | **整体替换**：先清空再写入给定数组（`[]` 表示清空） |

- **执行顺序**：直接合并（旧行为）→ `remove` → `replace`（`replace` 最终生效）；
- 一次请求只 `version += 1`，并写 **1 条**版本快照；未知块/对 dict/标量块用 remove/replace → 400；
- `updated_by` 标记：手工 `manual`、apply 更新为来源类型（conversation/document）、回滚 `rollback`；
- `apply_update` 复用同一合并函数，因此 pending 建议不会覆盖用户已手工维护的其他条目；
- 纯函数实现 `apply_profile_actions(current, payload) -> (merged, action_summary)`，可独立单测。

### 4.1 版本历史与回滚（`member_profile_versions`）

- 每次档案变更（`manual` / `apply` / `rollback`）写快照：`{member_id, version, snapshot(档案块), change_type, changed_by, note, created_at}`；
- 新档案创建时写一条 `init` 基线；老数据首次读取/变更时自动回填"变更前"基线；
- **保留最近 50 条**（`VERSION_RETENTION`），超出删除最旧；
- `GET /members/{id}/versions` 返回分页列表（默认不含 snapshot，`include_snapshot=true` 可带）；
- `POST /members/{id}/versions/{version}/restore`：把快照写回档案并生成新版本（`version+1`、`change_type=rollback`、
  `updated_by=rollback`），同时写一条"回滚档案版本"时间线事件；
- 指定版本已被 50 条策略清理 → `404`。

---

## 5. 自动关联 & 自动更新管线

### 5.1 默认建档（幂等）

`GET /families` 或任意对话首次触发 `resolve_default_member` / `ensure_default_member`：

1. 找当前账号的默认成员（`health_families.owner=账号` 且 `family_members.account_id=账号` 且 `is_default=true`）→ 命中直接返回；
2. 否则找账号已有家庭：优先复用家庭内"本人"成员并设为默认（清除同家庭其它默认）；家庭存在但无本人则补建；
3. 都没有 → 创建 `health_families(name="我的家庭")` + `family_members(name=Patient.username 或"本人", relation=self, account_id=当前账号, is_default=true)` + 空 `member_profiles`。

同一家庭只保留一个 `is_default=true`（`set-default/create_member/link_self` 会清除其它默认）。

### 5.2 对话接入（`chat_servcie.py`，最小侵入）

- **生成前**：`link_conversation_for_account(conversation_id, user_id)`——确保默认成员，幂等写
  `conversation_member_links`（已有手动绑定不覆盖；非 UUID conversation_id 只解析默认成员不写关联）；
- **流式结束后**：`BackgroundTasks.add_task(after_chat, ...)`（不阻塞响应、异常只记日志）；
- **非流式返回前**：同样注册 `after_chat` 后台任务；
- 对话失败/LLM 异常不影响档案任务注册的健壮性（try/except 包裹）。

`after_chat` 规则：

| 产物 | 规则 |
|---|---|
| 时间线事件 | 每个 conversation 只保留 **1 条** `event_type=conversation`、`source_id=conversation_id`；同一对话再次触发时更新 summary/`turn_count`/event_time |
| 待确认建议 | 仅 `allergies` / `medications` / `past_history`；`confidence=0.5`（规则）/`0.7`（LLM）；`source_id=conversation_id` |
| 去重 | ① 档案中已存在的条目不重复建议；② 同一 `source_id + 字段` 的 pending 更新做数组 append 去重，不新增第二条建议 |
| 不覆盖 | 只生成 pending，用户在档案页"应用"后才合并；`status=pending/applied/rejected` |

> **注意**：对话自动关联的是**默认成员（本人）**，与用户当前在档案页浏览的成员无关；
> 若用户正在看家属档案并发起对话，前端应提示"当前对话将记录到本人档案"，或调用
> `POST /conversations/{conversation_id}/link` 手动改绑（`linked_by=manual` 不会被自动覆盖）。
>
> **interrupt（多轮追问）场景**：`tcm_service` 在流式/非流式检测到 LangGraph interrupt 时，会在返回
> `interrupt` 事件前调用 `records_auto_update.after_chat` 补记本轮已完成内容（时间线事件 + pending 建议）；
> resume 完成/再次 interrupt 时也会记录追问内容。该调用与 chat_servcie 的收尾任务**幂等**
> （conversation 事件按 `last_user_message` 判断同一轮不重复累加 `turn_count`、pending 按 source_id+字段去重），
> 异常只记日志不影响对话。实测：诊断子图追问中断后，时间线立即出现 `event_type=conversation` 事件，
> `turn_count=1`，且生成 allergies 的 pending 建议。

规则抽取（`extract_facts`，纯函数）：

| 事实 | 规则示例 |
|---|---|
| 过敏 | `对X过敏`、`X过敏史`、`过敏史：X、Y`；否定语境（无/没有/否认/未）过滤；`我/本人/用户/对/对于` 前缀归一（"我对花粉过敏"→"花粉"） |
| 用药 | `正在/长期/每天 服用|吃着|口服 X`、`用药：X` |
| 既往史 | 高血压/糖尿病/冠心病/脂肪肝…关键词 + `有/患有/既往有/得过 X病史` |
| 症状 | 常见症状关键词（头痛、乏力、失眠、咳嗽、胸闷…） |
| 病程 | `持续 3 天`、`2 周`、`1 个月` 等 |
| 检查数值 | `extract_metric_items`：已知项目别名（白细胞/HGB/ALT/血糖/血脂/血压…）+ 通用「名称 数值 单位 参考范围」行 |

可选 LLM 抽取：`RECORDS_LLM_EXTRACT=1` 时启用（走 `get_llm()`，失败自动降级规则结果，不影响对话）；默认关闭。

### 5.3 上传/OCR 限制

| 类型 | 行为 |
|---|---|
| `txt/md/json/csv/tsv/log` | 直读（UTF-8 → GB18030 → Big5 兜底），支持中文化验单 |
| `png/jpg/jpeg/webp/gif/bmp` | APIYI 多模态 OCR：`VISION_MODEL`（默认 `qwen3-vl-plus`）+ `OPENAI_API_KEY/OPENAI_BASE_URL`；要求逐行转写"项目 数值 单位 参考范围"；**实测**上传 png 返回 `status=parsed, parser=vision` |
| `pdf` | 当前镜像无 PDF 解析库（无 pypdf/Pillow）→ `status=failed`，`error` 提示改用文本/图片 |
| 其他 | 优先按文本兜底，失败则 `failed` 并提示支持类型 |
| 大小 | 单文件 ≤ 20MB（控制器 + 服务双重校验） |

- 落盘路径：`/app/uploads/records/{member_id}/{uuid}{ext}`（compose 已把 `./backend/uploads` 挂到 `/app/uploads`；未挂载环境自动降级到 `backend/uploads/records` 并 `mkdir`，可用 `RECORDS_UPLOAD_DIR` 覆盖）；
- 解析产物：`health_documents.raw_text/extracted/status`、`health_checkups(+items)`（≥1 个指标时）、
  1 条 `health_events(event_type=document)`、可选的 pending `profile_updates`；
- 解析在 `BackgroundTasks` 中进行（上传立即返回；轮询 `GET /documents/{id}` 看 `status=parsed|failed`）。

---

## 6. 测试

```bash
# 容器内（后端在 8000，数据库同容器网络）
docker cp tests/test_records.py zhongyi-backend:/app/tests/test_records.py
docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_records -v

# 宿主（先 docker cp + restart，后端映射 7640）
cd zhongyi-agentic/backend && python -m unittest tests.test_records -v
```

- 纯函数用例无需 DB/网络；
- HTTP 冒烟会自动注册一个随机测试用户（`records_test_<rand>@example.com`）并留少量测试数据；
  后端不可用时整类 `skipTest`；
- pending apply 用例通过服务层直接造 pending（等价自动抽取产物），覆盖 apply 的合并、幂等 400、时间线事件；
- task-13 追加：`apply_profile_actions` 的 remove/replace、版本历史 + restore、权限矩阵（403/401/200）、
  interrupt 补记（mock `after_chat` + 假 graph 状态）。
- 实测结果见汇报：容器内 `Ran 30+ tests ... OK`；回归 `test_knowledge_api + test_smoke + test_safety_engine` 全绿。

---

## 7. 运维

1. **uploads 挂载**：`docker-compose.full.yml` 已加 `./backend/uploads:/app/uploads`；运行中的旧容器不会自动生效，
   需 `docker compose -f docker-compose.full.yml up -d backend`（会重建容器）或临时 `docker exec mkdir -p /app/uploads/records`；
   **实测**：Lead 重新 build 后容器已带该 bind mount，上传文件落盘到 `backend/uploads/records/{member_id}/`，容器重建不丢文件；
2. **重建**：镜像由 Lead 统一 `docker compose -f docker-compose.full.yml build backend` 构建；本次最终验证时容器代码与 host 源文件 md5 全部一致；
3. **建表**：10 张新表由启动时 `create_db_tables()`（`SQLModel.metadata.create_all(checkfirst=True)`）自动创建
   （含 task-13 的 `member_profile_versions`）；
   前提是镜像内包含 `app/src/model/records_models.py` 且在 `model/__init__.py` 导入（Lead 已完成）；
4. **清理**：测试数据在 `family_members.name` 中带"测试"字样 / 测试账号 `records_test_*@example.com`；
   uploads 目录可按 `member_id` 清理；生产环境建议加定时清理与病毒扫描（当前未做）；
5. **开关**：`RECORDS_LLM_EXTRACT=0|1`（默认 0，关闭 LLM 事实抽取）、`RECORDS_UPLOAD_DIR`（覆盖落盘根目录）。

---

## 8. 已知限制 / 后续

- PDF 解析未支持（环境无解析库），需在镜像中加入 `pypdf`/`pdfplumber` 后扩展 `_extract_document_text`；
- 图片 OCR 依赖外部多模态网关，失败时文档 `status=failed` 并返回错误提示，不阻塞其它功能；
- OCR/文本指标抽取是规则启发式（已知项目字典 + 通用行正则），对非常规排版可能漏抽，可后续换 LLM 结构化抽取；
- 家庭删除目前为硬删除（仅允许单成员家庭），如需审计可改为软删除并加 `deleted_at` 列（需迁移，当前未做）；
- 版本快照保留最近 50 条（`VERSION_RETENTION`），更早快照会被清理；如需长期审计建议转存对象存储；
- interrupt 补记依赖于 `conversations.id` 为合法 UUID；若前端使用非 UUID 临时会话 ID，则仅能记录默认成员事件、
  不会写 `conversation_member_links`（与原有链接逻辑一致）。

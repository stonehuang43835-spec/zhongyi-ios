# 个人 / 家庭健康档案 —— 架构与接口契约（Lead 定稿）

> 本文件是后端（knowledge-wiring）与前端（capability-hub）并行实现的共同契约。数据模型已由 Lead 写好：`backend/app/src/model/records_models.py`（9 张新表，不改旧表）。

## 1. 数据模型（已存在，勿改字段名）

| 表 | 用途 |
|---|---|
| `health_families` | 家庭（建档单位）：owner_account_id/name/remark |
| `family_members` | 家庭成员：family_id/account_id(可空)/patient_id/name/relation/gender/birth_date/phone/id_no_masked/blood_type/is_default/status |
| `member_profiles` | 成员档案：basic_info/past_history/family_history/allergies/medications/surgeries/vaccinations/constitution/lifestyle/supplements/notes/tags/version/updated_by（JSON 分块） |
| `health_documents` | 上传文档：member_id/doc_type/title/file_name/file_path/mime_type/size_bytes/raw_text/extracted/status/error |
| `health_events` | 时间线：member_id/event_type/event_time/title/summary/details/source_type/source_id/confidence |
| `profile_updates` | 待确认档案更新：member_id/source_type/source_id/patch/reason/confidence/status(pending/applied/rejected) |
| `health_checkups` + `health_checkup_items` | 体检表：checkup_date/institution/checkup_type/summary；items: category/item_name/value_num/value_text/unit/ref_low/ref_high/ref_text/abnormal/flag |
| `conversation_member_links` | 对话↔成员关联：conversation_id(PK)/member_id/family_id/linked_by(auto/manual) |

约定：`relation` ∈ self/spouse/child/parent/other；`gender` ∈ male/female/other/unknown；`status` ∈ active/archived；文档 `doc_type` ∈ exam/report/record/prescription/discharge/vaccine/other。

## 2. 默认建档规则（自动）

- 任意用户账号首次进入档案功能或首次对话时，自动创建 `health_families`（name="我的家庭"，owner=当前账号）+ `family_members`（name=账号用户名或"本人"，relation=self，account_id=当前账号，is_default=true）+ 空 `member_profiles`。
- `is_default=true` 的成员用于"每次对话自动关联"；同一家庭只保留一个默认成员。

## 3. 接口契约（前缀 /api/v1/records，都需要 Bearer 用户 token）

### 3.1 家庭
- `POST /api/v1/records/families` body `{name, remark?}` → 家庭 + 自动"本人"成员
- `GET /api/v1/records/families` → 当前账号的家庭列表（含成员数、默认成员）
- `GET /api/v1/records/families/{family_id}` → 家庭详情 + 成员列表
- `PATCH /api/v1/records/families/{family_id}` body `{name?, remark?}`
- `DELETE /api/v1/records/families/{family_id}` → 软删除/仅 owner 且无其他成员时允许（否则 400）

### 3.2 成员与档案
- `POST /api/v1/records/families/{family_id}/members` body `{name, relation, gender?, birth_date?, phone?, blood_type?, link_self?: bool}` → 成员 + 空 profile；`link_self=true` 时绑定当前账号并设为默认
- `GET /api/v1/records/families/{family_id}/members`
- `GET /api/v1/records/members/{member_id}` → **完整档案**：member + profile + checkups(最近5次) + documents(最近10) + events(最近20) + pending_updates 数量 + 关联对话数
- `PATCH /api/v1/records/members/{member_id}` body：个人信息字段（name/relation/gender/birth_date/phone/id_no_masked/blood_type/avatar_url）
- `PATCH /api/v1/records/members/{member_id}/profile` body：档案分块（basic_info/past_history/family_history/allergies/medications/surgeries/vaccinations/constitution/lifestyle/supplements/notes/tags），**合并语义**（数组 append 去重、dict 浅合并、字符串覆盖），version+1，updated_by=manual
- `POST /api/v1/records/members/{member_id}/set-default`

### 3.3 时间线 / 体检 / 文档
- `GET /api/v1/records/members/{member_id}/timeline?limit=&offset=&event_type=` → events 倒序
- `POST /api/v1/records/members/{member_id}/events` body `{event_type,title,summary?,event_time?,details?}`（手工事件）
- `POST /api/v1/records/members/{member_id}/checkups` body `{checkup_date?,institution?,checkup_type?,summary?,items:[{category,item_name,value_num?,value_text?,unit?,ref_low?,ref_high?,ref_text?,abnormal?,flag?}]}` → checkup + items + 一条 exam 事件
- `GET /api/v1/records/members/{member_id}/checkups`
- `POST /api/v1/records/members/{member_id}/documents` **multipart/form-data**：`file`（必需）+ `doc_type` + `title?`；支持 txt/md/json/csv 直接读文本、png/jpg/webp 走多模态 OCR（APIYI qwen3-vl-plus）、pdf 若环境无解析库则 status=failed 并提示改用文本/图片；落盘 `backend/uploads/records/{member_id}/{uuid.ext}`；创建 `health_documents` + 后台解析
- `POST /api/v1/records/documents/{document_id}/parse` → 手动触发重新解析
- `GET /api/v1/records/members/{member_id}/documents`
- `GET /api/v1/records/documents/{document_id}` → 含 raw_text/extracted/status
- 解析产物：尽可能写 `health_checkups/items`（体检/化验）、`health_events`（一条 document 事件）、`profile_updates`（pending 的档案建议）

### 3.4 待确认更新
- `GET /api/v1/records/members/{member_id}/updates?status=pending`
- `POST /api/v1/records/updates/{update_id}/apply` → 合并 patch 到 member_profiles（同 3.2 合并语义），status=applied，写事件
- `POST /api/v1/records/updates/{update_id}/reject`

### 3.5 对话关联 & 自动更新
- `GET /api/v1/records/members/{member_id}/conversations?limit=` → 关联对话列表
- `POST /api/v1/records/conversations/{conversation_id}/link` body `{member_id}` → 手动改绑
- 自动：`chat_servcie` 在生成前 `resolve_default_member(account_id)` 写入 `conversation_member_links`（若已手动绑定不覆盖）；对话结束后后台任务 `records_auto_update.after_chat(...)`：
  - 从用户消息抽取事实（规则优先：症状/持续时间/过敏/用药/检查数值；可选 LLM 结构化抽取，失败降级规则）
  - 写 1 条 `health_events`（event_type=conversation, source_id=conversation_id，summary=用户主诉摘要）
  - 生成 `profile_updates`（pending）仅针对 allergies/medications/past_history 三类，confidence 规则=0.5、LLM=0.7；同一 source_id+字段去重
  - 不直接覆盖档案，等待用户在弹窗/接口确认

## 4. 前端契约（capability-hub 实现）

- 路由：`/records`（家庭与成员列表、创建家庭/成员）、`/records/member/:memberId`（档案详情，Tab：概览/基本信息/医疗档案/体检表/文档/时间线/待确认更新）
- API 模块：`frontend/src/api/modules/records.ts`（用现有 `request` 实例，相对路径，token 前缀沿用 `getToken()` 逻辑）
- 入口：LandingPage（首页三端入口）或 PublicPortal 顶部导航加"我的档案"；用户登录后可访问；未登录跳 `/login/public`
- 交互要求：创建家庭/成员表单校验；档案分块编辑（过敏/用药/既往史/家族史/手术/疫苗/生活方式/补充）；体检表支持手工录入若干指标并显示异常标记；文档上传带进度与状态、解析后可查看提取摘要；待确认更新卡片"应用/忽略"；时间线按时间倒序展示来源标签（对话/文档/体检/舌象/手动）
- 样式沿用现有 Tailwind 类（tcm/vintage 色板、glass-panel 等），不要引入新 UI 库；组件放 `frontend/src/views/Records/`
- 构建：`docker compose -f docker-compose.full.yml build frontend` 后页面可访问；验证：创建家庭→创建成员→编辑档案→上传文本体检单→应用更新→发起对话后时间线出现 conversation 事件

## 5. 验收清单

1. 首次访问自动建"我的家庭/本人"，is_default=true
2. 家庭内可建多个成员（配偶/子女/父母），每个成员独立档案、体检、文档、时间线
3. 对话自动关联默认成员；手动可改绑；档案页能看到该对话
4. 上传体检文本 → 解析出指标（至少识别 3 个"项目+数值+单位"）→ 体检表与时间线可见
5. 对话后自动生成待确认更新（如"我对青霉素过敏"）→ 应用后档案 allergies 出现该条
6. `unittest` 覆盖：融合并语义、默认成员解析、时间线、文档解析纯函数、API 冒烟
7. 不改既有 24 表结构；所有新表由 `create_db_tables` 自动建表

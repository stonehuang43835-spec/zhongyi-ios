# 历史查询 + AI 最新数据上下文（task-104）

> 面向会员/家庭成员的**跨类型历史查询**，以及对话时自动注入的**最新健康数据上下文**
> （最近健康事件 / 体检异常 / 康养师最终建议）。**AI 评审（ai_review）仅用户本人详情可见，绝不进入对话上下文。**

---

## 1. 历史查询 API

`GET /api/v1/records/members/{member_id}/history?year=&month=&day=&types=&limit=&offset=`

| 参数 | 说明 |
|---|---|
| `year` / `month` / `day` | 可选；`day` 需 `month+year`，`month` 需 `year`；不传默认**近 30 天** |
| `types` | 逗号分隔：`event,checkup,document,conversation,coach`；缺省=全部 |
| `limit` / `offset` | 分页：`limit` 1-500（默认 100），`offset` ≥0 |

返回（统一信封）：

```json
{
  "items": [
    {"id": "...", "type": "event|checkup|document|conversation|coach",
     "title": "标题", "summary": "摘要", "occurred_at": "2019-07-15T08:00:00", "source_id": "..."}
  ],
  "total": 12,
  "filters": {
    "year": 2019, "month": 7, "day": 15, "types": ["event", "checkup", "document", "conversation", "coach"],
    "range": "day", "start": "2019-07-15T00:00:00", "end": "2019-07-16T00:00:00",
    "limit": 100, "offset": 0, "member_id": "..."
  }
}
```

**类型来源与时间口径**：

| type | 数据来源 | occurred_at |
|---|---|---|
| `event` | `health_events`（成员） | `event_time` |
| `checkup` | `health_checkups`（成员） | `checkup_date`（当天 00:00） |
| `document` | `health_documents`（成员） | `created_at`（上传时间） |
| `conversation` | `conversation_member_links` + `conversations`（按成员关联） | 对话 `updated_at`（最近） |
| `coach` | `coach_consultations`（**仅当前账号本人发起**且绑定该成员） | `final_advice_at`，缺失用 `updated_at` |

- **权限**：复用档案权限（家庭 owner 可看全部成员；绑定成员可看自己；其他账号 403），成员不存在 404；
- 排序：`occurred_at` 倒序；
- 非法日期/类型 → 400（`RecordsValidationError`）。

---

## 2. AI 最新数据上下文

在对话个性化阶段（`tcm_service._enrich_persona`）**并发加载**（1.2s 超时，失败/超时降级不阻塞）：

```
最近健康事件（近 30 天，最多 5 条）
+ 体检异常指标（最近，最多 8 项，含偏高/偏低/阳性）
+ 康养师最终建议（本人已关闭咨询，最近 3 条）
```

注入字段：

- `recent_clinical_context`：拼入 `profile_context` / SystemMessage；
- `recent_clinical_meta`：`{event_count, abnormal_count, coach_advice_count, step}`；
- steps 追加：`已加载最新健康数据：健康事件 N 条/体检异常 M 项/康养师建议 K 条`；
- 与人物画像/目标/体检趋势/可穿戴/疾病知识段**并存**；无数据不注入；
- enrich 缓存（60s）包含这两个字段。

**安全边界**：

- 康养师建议只读取 `user_account_id = 当前登录账号` 且 `member_id = 当前成员`、`status=closed`、`final_advice` 非空的记录；
- `ai_review` / `ai_review_*` **不查询、不序列化、不注入**；历史查询的 coach 条目也只展示 `final_advice`/问题摘要；
- 上下文注明「AI 评审仅用户本人可见，不在对话中引用」，避免模型在对话中泄露评审内容。

**真实样例（容器内，完整 `_scratch/t104_history_ai_context_sample.json`）**：

```json
{
  "step": "已加载最新健康数据：健康事件 5 条/体检异常 8 项/康养师建议 3 条",
  "meta": {"event_count": 5, "abnormal_count": 8, "coach_advice_count": 3},
  "context_head": "【最新健康数据（档案累积，供本轮对话参考；AI 评审仅用户本人可见，不在对话中引用）】\n最近健康事件：2026-11-22 体检记录；2026-11-21 最近事件-…\n体检异常：空腹血糖偏高 7.2mmol/L；LDL-C偏高 3.8mmol/L；…\n康养师最终建议：2026-11-22「少熬夜、多运动」；…",
  "contains_ai_review": false
}
```

历史查询样例（2019-07-15 单日，5 种类型均返回）：

```json
{"total": 12, "filters": {"range": "day", "start": "2019-07-15T00:00:00", "end": "2019-07-16T00:00:00"}, "items": [
  {"type": "coach", "title": "康养咨询-xxx", "summary": "历史康养师最终建议：规律作息", "occurred_at": "2019-07-15T12:00:00"},
  {"type": "conversation", "title": "历史对话-xxx", "summary": "4 条消息（active）", "occurred_at": "2019-07-15T11:30:00"},
  {"type": "document", "title": "历史报告-xxx", "summary": "exam/parsed/report.pdf", "occurred_at": "2019-07-15T09:00:00"},
  {"type": "checkup", "title": "化验记录（测试医院）", "summary": "测试医院；化验；异常 1 项：LDL-C偏高", "occurred_at": "2019-07-15T00:00:00"},
  {"type": "event", "title": "历史事件-xxx", "summary": "历史事件摘要", "occurred_at": "2019-07-15T08:00:00"}
]}
```

---

## 3. 测试

```bash
docker cp app/src/service/records_service.py zhongyi-backend:/app/app/src/service/
docker cp app/src/controller/records_controller.py zhongyi-backend:/app/app/src/controller/
docker cp app/src/agent/tcm_service.py zhongyi-backend:/app/app/src/agent/
docker cp tests/test_history_ai_context.py zhongyi-backend:/app/tests/
docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_history_ai_context -v
```

`test_history_ai_context.py` **29 项**：

- 纯函数：默认近 30 天、年/月/日窗口、非法组合、类型解析、条目字段、体检异常摘要、AI 上下文渲染（三段/空/不泄露 ai_review）；
- DB：单日五类型聚合、年/月过滤、types 过滤、分页（无重叠）、默认近 30 天排除旧数据、跨账号 403、空成员为空；
- AI 上下文：最近事件/体检异常/康养师建议均包含、不含 `SECRET_AI_REVIEW`、空成员为空、异常降级；
- tcm：`_prepare_profile` 注入 step/context、无数据不注入、enrich payload 缓存字段；
- API（独立 FastAPI include）：路由注册、过滤参数透传、统一信封。
- 回归：`test_records + test_perf_enrichment` 合计 **87 OK**。

---

## 4. 局限

- 历史聚合为成员维度：事件/体检/文档按成员精确过滤；对话按 `conversation_member_links` 关联；康养师咨询仅本人（用户）自己的记录；
- `document` 以上传时间、`conversation` 以最近更新时间作为历史时间，非医疗事件发生时间；
- 单类型最多加载 2000 条（事件/体检/文档）/500 条（对话/咨询）后再合并分页，超大档案后续可改 SQL UNION 分页；
- AI 上下文仅取最近数据（事件近 30 天、体检异常最近 8 项、建议最近 3 条），完整历史请走历史查询接口；
- 历史接口依赖档案权限（owner/self），医生端若需跨用户历史需另行授权策略。

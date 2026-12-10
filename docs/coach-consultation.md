# 康养师资料 / 用户咨询 / AI 私密评审

> 任务：task-103（2026-11-22）。表已由 Lead 建立（`coach_profiles` / `coach_consultations` / `coach_consultation_messages`）。
> 本任务只新增 service/controller/tests/docs；**未改** `model/__init__.py`、`controller/__init__.py`、`app_config.py`、`prosgresql_config.py`、account 系文件。

---

## 1. 文件

```
backend/app/src/service/coach_service.py               # 资料 upsert/审核/列表脱敏/onboarding/头像 URL
backend/app/src/service/coach_consultation_service.py  # 用户咨询 + 康养师工作台 + finalize 副作用
backend/app/src/service/coach_review_service.py        # ChatOpenAI 私密评审（JSON）
backend/app/src/controller/coach_controller.py         # 资料/列表/详情 API
backend/app/src/controller/coach_consultation_controller.py # 用户/康养师咨询 API
backend/tests/test_coach_consultation.py               # 39 tests
docs/coach-consultation.md
```

---

## 2. API

### 康养师资料

| 方法 | 路径 | 说明 |
| --- | --- | --- |
| GET | `/api/v1/professional/profile` | 本人资料（private，含完整手机号）；无则创建 draft |
| PUT | `/api/v1/professional/profile` | upsert 资料（status 不能直接改） |
| POST | `/api/v1/professional/profile/submit` | 提交审核；资料齐全 → pending（`COACH_AUTO_APPROVE=1` 可直接 approved） |
| POST | `/api/v1/professional/profile/avatar` | 开发期仅接受 `{avatar_url}`（ticket 工单可忽略） |
| GET | `/api/v1/coaches?online=&specialty=&include_draft=` | 用户端列表：默认 approved；手机号脱敏、案例脱敏；draft 仅 include_draft 并标 `dev_preview` |
| GET | `/api/v1/coaches/{coach_account_id}` | 详情（脱敏；draft 需 include_draft） |

### 用户咨询

| 方法 | 路径 | 说明 |
| --- | --- | --- |
| POST | `/api/v1/coach-consultations` | `{coach_account_id, member_id?, title?, question}`；创建 + 首条用户消息 |
| GET | `/api/v1/coach-consultations` | 本人咨询列表（仅本人；含 `ai_review_summary` 摘要） |
| GET | `/api/v1/coach-consultations/{id}` | 详情 + 消息 + **`ai_review`（仅本人）** |
| POST | `/api/v1/coach-consultations/{id}/messages` | 追加用户消息 |

### 康养师工作台

| 方法 | 路径 | 说明 |
| --- | --- | --- |
| GET | `/api/v1/professional/consultations?status=` | 分配给本人的咨询列表；**响应递归剔除 ai_review** |
| GET | `/api/v1/professional/consultations/{id}` | 详情 + 消息；**无 ai_review** |
| POST | `/api/v1/professional/consultations/{id}/messages` | 回复 |
| POST | `/api/v1/professional/consultations/{id}/finalize` | `{final_advice}` → closed + 写健康事件/档案 + 后台 AI 评审 |

- 所有接口统一 `success_200`；未登录 401；非专业端访问 professional 接口 403；越权访问他人咨询 403；不存在 404；空最终建议 400（服务校验）。
- 专业端响应由 service + controller 双重 `strip_ai_review`（递归删除任意层级 `ai_review` 键）。

---

## 3. 安全与副作用

### 权限
- 用户：只能访问 `user_account_id == 自己` 的咨询；
- 康养师：只能访问 `coach_account_id == 自己` 的咨询；
- 专业端接口要求 token 角色包含 `doctor/professional/coach`；
- 资料列表/详情不返回用户隐私；手机号用 `audit.mask_phone`，案例仅保留 title/summary/outcome/tags 且文本脱敏。

### finalize
- `final_advice` 非空才允许；已 closed 时幂等返回（不重复写健康事件/不重复计数/不再触发评审）；
- 写 `clinical` 之外的业务数据：
  - `health_events(event_type='coach_consultation', member_id, title, summary, details{consultation_id,coach_account_id})`；
  - `member_profiles.notes` 追加 `[康养师咨询 YYYY-MM-DD] ...`（无 profile 则创建）；
  - `coach_profiles.consultation_count += 1`；
- 未指定 `member_id` 时自动关联用户默认成员（本人绑定成员优先，其次默认家庭首个成员），确保可写健康事件；
- AI 评审：controller 用 **FastAPI BackgroundTasks** 调度 `coach_review_service.safe_run_review`，不阻塞响应；服务层直接调用时也可自行 await `run_review`。

### AI 私密评审
- OpenAI 兼容 `ChatOpenAI`：`OPENAI_API_KEY` / `OPENAI_BASE_URL`；模型 env `COACH_REVIEW_MODEL` 默认 `deepseek-v4-flash`；
- 输出 JSON：`summary, strengths[], risks[], safety_flags[], improvements[], score_0_100, review_visibility='user_only'`；
- `validate_review` 强制 `review_visibility=user_only`、score clamp 0-100；LLM 输出容忍 ```json 包裹；
- 输入只包含 title/question/对话/最终建议（最小化健康上下文）；
- 失败只置 `ai_review_status=failed`，不影响 finalize；
- `ai_review` 仅用户详情/用户列表摘要返回；专业端、管理端任何响应均剔除。

---

## 4. 集成点（Lead）

因约束不能改 `controller/__init__.py` / `app_config.py`，请在 Lead 统一集成处加入：

```python
from app.src.controller.coach_controller import router as coach_router
from app.src.controller.coach_consultation_controller import router as coach_consultation_router

app.include_router(coach_router)
app.include_router(coach_consultation_router)
```

- 两个 router 均无 prefix（路径已含 `/api/v1`），只需 include；
- AI 评审 background task 使用 FastAPI `BackgroundTasks`（controller finalize 参数），无需 Celery/额外依赖；
- 表已建，无迁移需要；未改 model/__init__/app_config。

---

## 5. 测试

```bash
docker cp backend/app/src/service/coach_service.py zhongyi-backend:/app/app/src/service/coach_service.py
docker cp backend/app/src/service/coach_consultation_service.py zhongyi-backend:/app/app/src/service/coach_consultation_service.py
docker cp backend/app/src/service/coach_review_service.py zhongyi-backend:/app/app/src/service/coach_review_service.py
docker cp backend/app/src/controller/coach_controller.py zhongyi-backend:/app/app/src/controller/coach_controller.py
docker cp backend/app/src/controller/coach_consultation_controller.py zhongyi-backend:/app/app/src/controller/coach_consultation_controller.py
docker cp backend/tests/test_coach_consultation.py zhongyi-backend:/app/tests/test_coach_consultation.py
docker exec zhongyi-backend sh -c "cd /app && .venv/bin/python -m unittest tests.test_coach_consultation -v"
```

实测：**Ran 39 tests — OK（39/39 通过）**，覆盖：
- 资料 onboarding/手机号与案例脱敏/private 全量/dev_preview/提交不完整拒绝；
- 咨询序列化（用户详情含 ai_review、列表摘要、专业端递归剔除）；
- AI 评审 JSON 提取/校验/clamp/user_only/mock LLM/无 key 失败；
- API 401/403/404/400、创建/列表/详情/追加消息/finalize/空建议/幂等/后台任务触发；
- 手工容器 DB 集成（已执行并清理）：真实创建资料→approved→用户咨询→回复→finalize→写 health_event/member_profile→mock 评审 done→用户可见/专业端不可见。

---

## 6. 限制

1. AI 评审依赖外部 LLM 配置；未配置 `OPENAI_API_KEY` 时评审状态 failed（不影响咨询）。
2. 头像接口当前只接受 URL（ticket 工单可忽略，未接入对象存储）。
3. 列表页默认 approved；开发期草稿需 `include_draft=true`（标 `dev_preview`），前端不要默认展示。
4. finalize 健康事件仅在能关联成员时写入；无成员用户仍可完成咨询，但不会写档案。
5. 评审为内部质量改进参考，不构成医疗诊断；专业端永远看不到评审内容。
6. 测试未真调真实 LLM；生产需在受控环境验证模型输出结构与调用配额。

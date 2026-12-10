# 会员 / 邀请 / 康养师咨询 功能契约（2026-11-22）

本文件是后端/前端并行开发的接口契约；模型已存在：
- `backend/app/src/model/membership_models.py`：MembershipEntitlement / MembershipOrder / FamilyInvite / InviteRedemption
- `backend/app/src/model/coach_models.py`：CoachProfile / CoachConsultation / CoachConsultationMessage
表已创建（membership_entitlements/orders/family_invites/invite_redemptions/coach_*）。

## 1. 会员与试用
- 个人：199 元/年（19900 分）。
- 家庭：166 元/人/年（16600 分/人），按家庭人数购买；家庭会员覆盖该家庭内绑定账号。
- 新注册普通用户 7 天试用；试用/会员到期后业务接口返回 403，`Code=MembershipRequired`，Data 含 `{status, expires_at, upgrade_url:'/membership'}`。
- 康养师（doctor）、管理员不受会员限制；注册/登录/刷新/会员购买/公开页面不受限制。
- 既有老账号：首次访问时若无 entitlement，自动生成 legacy_vip（1 年），并标记 onboarding_completed=true，避免影响已有演示。

### API
- `GET /api/v1/membership/plans`（公开）→ `{plans:[{plan_type,label,unit_price_cents,year_price_yuan,per_person}]}`
- `GET /api/v1/membership/status`（登录）→ `{has_access,status,plan_type,expires_at,days_left,trial,family_id,seats,onboarding_completed}`
- `POST /api/v1/membership/orders`（登录）body `{plan_type:'personal'|'family', seats?:int, family_id?:uuid}` → 订单
- `POST /api/v1/membership/orders/{order_id}/pay`（登录，开发期 mock 支付）→ `{order, membership}`；支付成功后立即升级。
- 家庭价按 `family_members` 数量或传入 seats 校验；个人订单 seats=1。

### 访问控制中间件
- 新文件 `backend/app/src/middleware/membership_middleware.py`，纯 ASGI，自行解析 Bearer JWT（复用 verify_token），按路径 skip：
  `/api/v1/users/login|register|refresh`、`/api/v1/professional/login|register`、`/api/v1/admin/login|register`、`/api/v1/membership/*`、`/api/v1/invites/validate`、`/api/v1/invites/{code}/qr.png`、`/health`、`/docs`、`/openapi.json`、`/uploads/`。
- 仅对用户角色（patient）检查；医生/管理员直接放行。
- 未完成 onboarding：除 `/api/v1/onboarding/*`、`/api/v1/users/me`、`/api/v1/membership/*`、`/api/v1/invites/*` 外返回 403 `OnboardingRequired`。
- 到期：返回 403 `MembershipRequired`。

## 2. 邀请 / 注册
- 现有用户注册：`POST /api/v1/users/register`，扩展 body：
  ```json
  {
    "email":"", "password":"", "username":"", "real_name":"", "phone":"", "gender":"", "birth_date":"",
    "creation_mode":"personal|family",       // 用户端
    "family_name":"我的家庭",                 // family 时
    "invite_code":"ABC12345"                 // 可选
  }
  ```
  邀请码类型 family：强制加入邀请码绑定的家庭，忽略 creation_mode；禁止加入其他家庭。
- 康养师注册：`POST /api/v1/professional/register` 沿用，可带 `invite_code`（推荐码）。
- 邀请码：
  - `POST /api/v1/invites`（登录）body `{invite_type:'family'|'coach'|'user', family_id?, role?, max_uses?, expires_days?}` → `{code, share_url, qr_url}`
  - `GET /api/v1/invites`（登录）→ 自己创建的邀请码（family 需校验家庭权限）
  - `GET /api/v1/invites/validate?code=`（公开）→ `{valid,invite_type,family_name,role}`
  - `GET /api/v1/invites/{code}/qr.png`（公开）→ PNG（新增依赖 `segno`，写进 pyproject）
- share_url 形如 `http://<host>/register/user?invite=CODE`（前端路由）。
- 每码 max_uses/expires_at 校验；家庭邀请加入时创建 FamilyMember(account_id=新账号, family_id=邀请家庭)。

## 3. Onboarding（用户）
- `GET /api/v1/onboarding/status`（登录）→ `{role,creation_mode,family_id,family_name,completed,missing,membership}`
- `POST /api/v1/onboarding/complete`（登录）body：
  ```json
  {
    "creation_mode":"personal|family",
    "family_name":"我的家庭",
    "personal": {"name":"","gender":"","birth_date":"","phone":"","height_cm":null,"weight_kg":null,"city":""},
    "medical_history":[{"condition":"","year":"","status":"","notes":""}],
    "checkups":[{"date":"","institution":"","summary":"","items":[]}],
    "cases":[{"date":"","title":"","description":"","outcome":""}]
  }
  ```
  - 写 member_profiles（past_history / lifestyle / notes）、health_events（event_type=onboarding）、可选 HealthCheckup；
  - 标记 entitlement.onboarding_completed=true；
  - personal 模式：若已有 family 则复用；family 模式：创建/更新家庭与默认成员；
  - 邀请加入家庭账号不改家庭。
- `POST /api/v1/onboarding/admin-approve`（可选，admin）不强制。

## 4. 康养师资料
- `GET /api/v1/professional/profile` / `PUT`（doctor）：CoachProfile 全字段（experience/awards/cases/certifications 数组）。
- `POST /api/v1/professional/profile/submit`：提交审核 status=pending；开发期可直接 approved。
- `GET /api/v1/coaches?online=&specialty=`（用户登录）→ 已 approved（dev 可含 draft）康养师列表，**不含**任何用户隐私/咨询内容。
- `GET /api/v1/coaches/{coach_account_id}` → 资料详情（脱敏案例）。
- `POST /api/v1/professional/profile/avatar`（multipart，可选）。

## 5. 用户-康养师咨询
- 用户：
  - `POST /api/v1/coach-consultations` body `{coach_account_id, member_id?, title?, question}` → 创建咨询 + 首条消息
  - `GET /api/v1/coach-consultations` → 自己发起的列表（含 AI 评审摘要，仅本人）
  - `GET /api/v1/coach-consultations/{id}` → 详情 + 消息 + **ai_review（仅本人）**
  - `POST /api/v1/coach-consultations/{id}/messages` body `{content}` → 用户消息
  - 不可读取他人咨询（403）。
- 康养师：
  - `GET /api/v1/professional/consultations?status=` → 分配给自己的咨询（**响应绝不包含 ai_review**）
  - `GET /api/v1/professional/consultations/{id}` → 详情+消息（**无 ai_review**）
  - `POST /api/v1/professional/consultations/{id}/messages` body `{content}`
  - `POST /api/v1/professional/consultations/{id}/finalize` body `{final_advice}` → 写 final_advice/status=closed；后台触发 AI 评审；写 health_events（event_type=coach_consultation）+ member_profiles 补充。
- AI 评审：
  - 新 service `coach_review_service.py`，用 OpenAI 兼容 ChatOpenAI（OPENAI_API_KEY/BASE_URL，模型 env `COACH_REVIEW_MODEL` 默认 deepseek-v4-flash）；
  - 输出 JSON：`{summary, strengths[], risks[], safety_flags[], improvements[], score_0_100, review_visibility:'user_only'}`；
  - 存 CoachConsultation.ai_review；失败 status=failed；不阻塞 finalize；
  - 评审仅用户详情接口返回；专业端/管理端任何接口过滤。

## 6. 历史查询 + AI 上下文
- `GET /api/v1/records/members/{member_id}/history?year=2026&month=11&day=22&types=event,checkup,document,conversation,coach&limit=100&offset=0`
  - 返回 `{items:[{id,type,title,summary,occurred_at,source_id}], total, filters}`；
  - 按年/月/日过滤；无参数默认近 30 天。
- AI 上下文：tcm_service 载入最新健康事件、体检异常、康养师最终建议（最近 3 条），注入 profile_context；保证"按积累最新数据综合回复"。
- 康养师最终建议也写入 health_events，供历史/AI 使用。

## 7. 前端路由（供前端任务）
- `/register/user?invite=CODE`、`/register/coach?invite=CODE`（或复用现有页面）
- `/onboarding`（用户完善资料/就医经历/体检/病例）
- `/membership`（套餐/购买/到期）
- `/coach/profile`（康养师资料）
- `/coaches`（选康养师）、`/coach-consultations`（用户咨询列表/详情）
- `/professional/consultations`（康养师工作台）
- `/records/history`（历史按年/月/日）
- 首页增加「注册为用户 / 注册为康养师 / 会员」入口；邀请分享弹窗展示链接+二维码。

## 8. 约束
- 不修改 `model/__init__.py`、`controller/__init__.py`、`app_config.py`、`prosgresql_config.py`（Lead 统一集成 imports/routers/middleware/迁移）。
- 新控制器文件各自创建，测试用容器内 unittest；部署由 Lead 统一 docker cp/rebuild。
- 所有中文用 UTF-8；用户→用户 文案替换由后续统一任务处理，新代码直接用「用户/康养师」。

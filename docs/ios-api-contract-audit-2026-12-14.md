# iOS 后端接口契约核对（2026-12-14）

> 本文记录 iOS 代码与后端真实接口的**字段级**核对结果。
> 前一阶段只核对了「路径是否存在」（75/75 命中），
> 本轮进一步核对「**请求体字段是否正确**」—— 这一类错误更隐蔽。

---

## 一、本轮发现的字段级错误（已修）

### 错误 1：康养师资料字段名全错

`CoachProfileEditView` 原写法：

| iOS 发送的字段 | 后端 `CoachProfilePayload` 真实字段 | 后果 |
|---|---|---|
| `years` | `years_experience` | 从业年限**永远存不进去** |
| `specialty`（字符串） | `specialties`（**数组**） | 擅长方向**永远为空** |
| `bio` | `introduction` | 个人简介**永远为空** |

**为什么难查**：后端模型是
```python
class CoachProfilePayload(BaseModel):
    model_config = ConfigDict(extra="ignore")   # ← 未知字段静默丢弃
```
`extra="ignore"` 意味着多余字段**不报错、不提示**，
接口返回 200「资料已保存」，但数据库里什么都没变 ——
表现为「保存成功但资料没变」，比 400 报错更难定位。

**修法**：新增 `profileBody(...)` 静态方法，字段名逐字对齐后端；
`specialties` 按英文/中文逗号与顿号切分成数组；`years_experience` 转 Int。

### 错误 2：提交审核用错接口，并试图直接改 `status`

原写法：`PUT /professional/profile`，body 里带 `"status": "pending"` 与 `"submit_review": true`。

**后端真实契约**（`coach_controller.py`）：
```
PUT  /api/v1/professional/profile          保存资料
POST /api/v1/professional/profile/submit   提交审核
```
且 `CoachProfilePayload` 的类注释明确写着：

> 「康养师资料 upsert 入参（**status 由 submit 控制，前端不可直接改**）」

**修法**：改为两步 —— 先 PUT 保存资料（**不带 status**），再 POST `/profile/submit`。

---

## 二、核对结果

```text
后端 CoachProfilePayload 合法字段: 13
    avatar_url, awards, cases, certifications, city, experience,
    gender, introduction, is_online, phone, real_name, specialties, years_experience

iOS 发送的字段: introduction, phone, real_name, specialties, years_experience
不在后端模型里的字段: 0        ← 全部合法
```

检查器：`_scratch/check_coach_profile_fields.py`（已接入总门禁）

---

## 三、专业端接口全清单（已核对存在）

| 方法 | 路径 | 后端文件 | iOS 使用处 |
|---|---|---|---|
| POST | `/professional/register` | `account_controller.py` | 未用 |
| POST | `/professional/login` | `account_controller.py` | `CoachLoginView` |
| GET | `/professional/me` | `account_controller.py` | `SessionStore.loginAsCoach` |
| POST | `/professional/logout` | `account_controller.py` | `SessionStore.logout` |
| GET | `/professional/profile` | `coach_controller.py` | `CoachWorkbenchView` |
| PUT | `/professional/profile` | `coach_controller.py` | `CoachProfileEditView` |
| POST | `/professional/profile/submit` | `coach_controller.py` | `CoachProfileEditView` |
| POST | `/professional/profile/avatar` | `coach_controller.py` | 未用 |
| GET | `/professional/consultations` | `coach_consultation_controller.py` | `CoachWorkbenchView` |
| GET | `/professional/consultations/{id}` | `coach_consultation_controller.py` | `ConsultationChatView` |
| POST | `/professional/consultations/{id}/messages` | `coach_consultation_controller.py` | `ConsultationChatView` |
| POST | `/professional/consultations/{id}/finalize` | `coach_consultation_controller.py` | 未用 |

> 注：`/professional/me` 与 `/professional/profile` 是**两个不同接口**，
> 前者返回认证账号信息，后者返回康养师业务资料。不能混用。

---

## 四、工单接口（上一轮已修，此处复核）

| 操作 | iOS 原写法 | 后端真实路由 | 状态 |
|---|---|---|---|
| 认领 | `POST /escalations/{id}/claim` ❌ | `POST /escalations/{id}/assign` | ✅ 已改 |
| 关闭 | `POST /escalations/{id}/close` ❌ | `POST /escalations/{id}/notes` + `PATCH /escalations/{id}` | ✅ 已改 |

---

## 五、给后端的建议（不改代码，仅记录）

`extra="ignore"` 对前端不友好：字段拼错时静默丢弃。
若要更早发现问题，可考虑在测试环境改为 `extra="forbid"`，
让字段错误在开发期直接 422 报错。**本轮不改后端**，仅记录。

---

## 六、仍未验证

- 上述改动**未经真实后端调用验证**（CI 只有编译，没有打后端）。
- 需要一次带真实登录态的端到端调用（登录 → 保存资料 → 提交审核 → 查 `/profile` 确认字段已变）。
  这需要测试账号凭据，目前未做。

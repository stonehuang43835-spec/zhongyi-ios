# 数据合规：导出 / 删除 / 留存策略 + 同意强制（P2）

> 任务：task-85｜范围：backend（clinical/privacy + controller + tests）+ 本文档。
> **合规边界：本文是技术实现说明，不构成法律意见；PIPL/GDPR 合规结论需法务确认。**
> 表：`clinical_privacy_requests`（Lead 已建，只读写不改结构）；未改 Lead 文件/前端/compose。

---

## 1. 数据范围

### 导出范围（`GET /api/v1/clinical/privacy/export`）

| 类别 | 表 / 数据 |
| --- | --- |
| 临床数据 | `clinical_consents`、`clinical_audit_events`、`clinical_escalations`、`clinical_consultations`、`clinical_questionnaires` |
| 健康档案 | `health_families`、`family_members`、`member_profiles`、`health_events`、`health_checkups`、`health_checkup_items`、`health_documents` |

- 仅导出当前登录用户：临床表按 `user_id`；健康档案按家庭 owner 或成员账号绑定关系；
- 每条导出写入 `clinical_privacy_requests`（type=export, status=completed，result 仅保存计数/字节数摘要，**不存全量导出 JSON**）；
- 响应支持两种形态：
  - 默认：统一信封 `Data` 内为导出 JSON；
  - `?download=true`：`application/json` 附件下载（`Content-Disposition`）。

### 脱敏规则

| 类型 | 规则 |
| --- | --- |
| 手机号 | `138****8000`（`audit.mask_phone`） |
| 身份证 | 保留前 3 后 4，中间 `*`（`audit.mask_id_card`） |
| 邮箱 | `a***@example.com`（`audit.mask_email`） |
| 银行卡 | 保留前 4 后 4（`audit.mask_bank_card`） |
| 自由文本 | 递归正则脱敏（手机/身份证/邮箱/银行卡） |
| **敏感字段** | `password/passwd/token/refresh/secret/api_key/authorization/cookie/credential/private_key` 等键**直接剔除，不导出** |

> 导出不含账号密码、JWT、refresh token、第三方 API key、审计内部密钥等；`audit_events` 保留哈希（合规链）但 detail 已脱敏。

### 导出样例（节选，脱敏后）

```json
{
  "format_version": "1.0",
  "user_id": "80882e81-9457-4416-a3bd-e39e3efddab1",
  "counts": {
    "consents": 1,
    "audit_events": 1,
    "escalations": 0,
    "consultations": 1,
    "questionnaires": 0,
    "health_families": 0,
    "family_members": 0,
    "health_events": 0,
    "health_checkups": 0,
    "health_documents": 0
  },
  "clinical": {
    "consents": [{"consent_type": "health_consultation", "version": "2026-11-v1", "accepted": true}],
    "consultations": [{"chief_complaint": "反复胃胀两周", "subjective": "主诉：反复胃胀两周\n过敏史：青霉素", "assessment": "健康咨询评估（非疾病诊断）…", "status": "draft"}]
  },
  "health_records": {"families": [], "members": [], "profiles": [], "events": [], "checkups": [], "documents": []},
  "redaction": {"phone_id_email": "按 clinical.audit.mask_* 脱敏", "tokens": "password/token/secret/api_key 等字段不导出"},
  "privacy_request_id": "1651317d-9cf7-4488-927a-c270722a2874"
}
```

---

## 2. 删除（`POST /api/v1/clinical/privacy/delete`）

请求：`{"confirm_text":"确认删除"}`；**必须完全匹配**（允许前后空白），否则 400。

- 删除当前用户临床业务表记录：`clinical_consents`、`clinical_escalations`、`clinical_consultations`、`clinical_questionnaires`；
- **审计事件保留**：为满足合规审计与哈希链完整性，不物理删除 `clinical_audit_events`；追加一条 `action=privacy.delete` 事件（detail 含删除计数/确认文本），保证链可校验；
- 写 `clinical_privacy_requests`（type=delete, status=completed, result 保存删除计数）；
- 返回删除计数与审计事件；健康档案（家庭/成员/体检等）**不由本端点删除**（避免误删家庭共享数据），详见限制。

> 若法务要求审计也物理删除，应另立流程并接受哈希链断裂/重建，不能在本接口静默处理。

删除样例：

```json
{
  "deleted": {"consents": 1, "escalations": 0, "consultations": 1, "questionnaires": 0},
  "counts_before": {"consents": 1, "escalations": 0, "consultations": 1, "questionnaires": 0},
  "audit_events_retained": 1,
  "audit_event": {
    "action": "privacy.delete",
    "resource": "privacy",
    "detail": {"deleted": {"consents": 1, "consultations": 1}, "audit_events_retained": 1, "confirmation": "确认删除"},
    "prev_hash": "84f7c7c1d76b...",
    "hash": "cc059d4432a7..."
  },
  "privacy_request": {"request_type": "delete", "status": "completed"}
}
```

---

## 3. 留存策略与清理

### 默认留存（可用环境变量覆盖）

| 数据 | 默认 | 环境变量 |
| --- | --- | --- |
| 审计事件 | 180 天 | `CLINICAL_RETENTION_AUDIT_DAYS` |
| 升级工单 | 365 天 | `CLINICAL_RETENTION_ESCALATION_DAYS` |
| 问诊记录 | 365 天 | `CLINICAL_RETENTION_CONSULTATION_DAYS` |
| 问卷结果 | 365 天 | `CLINICAL_RETENTION_QUESTIONNAIRE_DAYS` |

`GET /api/v1/clinical/privacy/retention/policy` 返回天数、各表 cutoff、环境覆盖与说明。

### 清理

`POST /api/v1/clinical/privacy/retention/purge?dry_run=true`（默认 true）：

- dry_run：只统计各表到期数量（含 audit 到期数量），不删除；
- `dry_run=false`：要求管理员角色（403 否则），删除过期工单/问诊/问卷业务记录，写 `privacy.purge` 审计事件；
- **审计事件默认保留**（避免哈希链断裂）；到期审计仅统计，不自动物理删除，需法务/运维单独审批后处理。

---

## 4. 同意强制校验（`ensure_consent`）

服务函数 `ensure_consent(user_id)` 返回：

```json
{
  "accepted": true,
  "version": "2026-11-v1",
  "current_version": "2026-11-v1",
  "up_to_date": true,
  "required_action": null,
  "consent_type": "health_consultation",
  "terms": "健康咨询与 AI 辅助辨证知情同意（当前版本）"
}
```

- 无同意/已撤销 → `accepted=false`、`required_action="accept_consent"`；
- 同意但版本过期 → `required_action="renew_consent"`；
- 供聊天/敏感操作入口强制校验（未接受应阻断个性化数据处理并要求跳转同意页）。

---

## 5. API 一览（统一信封，未登录 401）

| 方法 | 路径 | 说明 |
| --- | --- | --- |
| GET | `/api/v1/clinical/privacy/export[?download=true]` | 导出（脱敏） |
| POST | `/api/v1/clinical/privacy/delete` | 删除临床数据，body `confirm_text` |
| GET | `/api/v1/clinical/privacy/retention/policy` | 留存策略 |
| POST | `/api/v1/clinical/privacy/retention/purge?dry_run=true` | 统计/清理（非 dry-run 需管理员） |
| GET | `/api/v1/clinical/privacy/requests` | 当前用户合规请求记录 |

实现文件：`backend/app/src/clinical/privacy.py`、`backend/app/src/controller/privacy_controller.py`。

> 路由注册：`clinical_safety_router._DOMAIN_MODULES` 目前尚未加入 `privacy_controller`；需 Lead 在聚合器/主配置注册后由 backend 启动自动挂载（本任务未改 Lead 文件）。

---

## 6. 测试

文件：`backend/tests/test_privacy_compliance.py`（unittest；API 独立 FastAPI include_router；DB 测试用容器库）。

```bash
docker cp backend/app/src/clinical/privacy.py zhongyi-backend:/app/app/src/clinical/privacy.py
docker cp backend/app/src/controller/privacy_controller.py zhongyi-backend:/app/app/src/controller/privacy_controller.py
docker cp backend/tests/test_privacy_compliance.py zhongyi-backend:/app/tests/test_privacy_compliance.py
docker exec -e RUN_PRIVACY_DB_TESTS=1 zhongyi-backend sh -c "cd /app && .venv/bin/python -m unittest tests.test_privacy_compliance -v"
```

实测：**Ran 31 tests — OK（31/31 通过，含 1 个容器 DB 测试）**：
- 脱敏：手机/身份证/邮箱、token/password/secret 剔除、嵌套列表、深层截断；
- 删除确认：精确/空白/错误文本；
- 留存：默认/环境覆盖/非法值回退；
- API：401、导出信封/附件/500、删除 400/200、策略、purge dry-run/管理员 403/200、请求列表 422；
- DB：同意 accept→ensure_consent、带同意/问诊数据导出计数、删除确认计数、审计事件隐私删除、请求记录。

---

## 7. 合规边界与限制

1. **非法律意见**：留存期限、导出范围、删除义务需按适用法域（PIPL/GDPR/行业规范）由法务确认。
2. **审计保留 vs 删除权**：本实现保留审计链并追加 privacy.delete；若法务要求彻底删除审计，需单独审批流程。
3. **健康档案删除**：删除接口仅清理临床业务表；家庭健康档案由档案页/后续 P2 单独处理，避免误删家庭共享数据。
4. **导出不含文件二进制**：健康文档只导出元数据/脱敏文本，不打包原始附件（如需可后续增量）。
5. **purge 审计不物理删除**：保留哈希链；相关到期计数在 dry-run 可见，实际删除需审批。
6. **管理员判定**：基于 `get_user_roles()` 的 admin/super_admin；生产需配合更强的双人复核/审计。
7. **路由尚未挂载**：需 Lead 注册 privacy_controller（未改 Lead 文件）；模块已独立测试通过。

# 临床治理：知情同意 + 审计哈希链 + 人工升级工单（task-75）

> P0 临床安全后端能力：**版本化知情同意**、**append-only 审计哈希链（可校验防篡改）**、
> **人工升级/转接工单（急症/紧急/心理危机）**。
> 路由通过 `clinical_safety_router` 动态 include（模块存在即注册），无需改主配置。

---

## 1. 知情同意（`clinical/consent.py`）

### 版本与条款

| 版本 | 状态 | 说明 |
|---|---|---|
| `2026-02-v0` | superseded | 初版健康咨询同意（历史留存） |
| `2026-11-v1` | **active（当前）** | 健康咨询 + AI 辅助辨证；含非诊断/非处方/急症拨 120/隐私/可撤销/AI 仅供参考 6 个要点 |

条款关键点（`get_terms()` 返回）：
1. 本服务提供健康科普与知识参考，**不构成诊断/处方**，不替代面诊；
2. 胸痛、呼吸困难、意识障碍等**急症立即拨 120 或急诊**；
3. 健康档案/对话/可穿戴数据仅用于个性化建议，敏感信息脱敏、最小化存储；
4. 可随时查看状态、**撤销同意**并停止个性化数据处理；
5. AI 输出可能错误，用药/停药/剂量必须咨询医师/药师；
6. 未成年人由监护人代为同意。

### 行为

- **接受**：写 `clinical_consents`（user × consent_type × version，含 accepted_at/ip/user_agent/detail）；
  同用户+场景+版本已有效时**幂等**（返回 `reused=true`，不重复落库）；
- **状态**：取该用户+场景**最新记录**，返回 `accepted / version / up_to_date / accepted_at / revoked_at / current_version`；
- **撤销**：保留记录（`accepted=false` + `revoked_at` + `detail.revoke_reason`），可重新接受新版本；
- **版本列表**：`versions()` / `GET /consent/versions`。

---

## 2. 审计哈希链（`clinical/audit.py`）

### 字段（`clinical_audit_events`）

`user_id / member_id / action / resource / resource_id / status / request_id / ip / user_agent /
detail(JSON) / prev_hash / hash / created_at`

### 链式哈希

```
prev_hash = 上一条事件 hash（首条为 None/64 个 0）
hash = sha256(prev_hash + "|" + canonical_json(payload))
payload = {id, user_id, member_id, action, resource, resource_id, status, request_id, detail}
```

- **append-only**：只插入、不更新/删除；写入使用按事件循环懒加载的 `asyncio.Lock` 串行化，
  保证单进程内 `prev_hash` 取到上一条（多进程部署需改为 DB 序列/行锁，见局限）；
- **校验**：`verify_chain(events)`（同步纯函数）逐条检查 `prev_hash` 链接与重算 `hash`，
  返回 `{valid,total,checked,broken_at,reason}`；`GET /audit/verify` 加载全表按时间顺序校验；
- **脱敏**：`sanitize_detail()` 递归脱敏——手机号 `138****5678`、身份证保留前 3 后 4、
  邮箱 `u***@example.com`、银行卡保留前 4 后 4；自由文本（reason/note/user_agent）同样扫描脱敏并截断；
  审计 detail 落库前即脱敏，杜绝全量敏感信息；
- **容错**：审计写入失败只记 error 日志，不阻塞同意/工单主流程（返回 `{}`）；
- 隐私：`GET /audit` 仅返回**当前登录用户**自己的事件，detail 已脱敏。

### 真实输出样例

```json
{
  "audit": {
    "total": 4,
    "actions": ["escalation_updated", "escalation_updated", "escalation_created", "consent_accepted"],
    "first_hash": "573a03e53a2cf8879d35fc80",
    "verify": {"valid": true, "total": 42, "checked": 42, "broken_at": null, "reason": null,
               "available": true, "table_total": 42}
  }
}
```

---

## 3. 人工升级工单（`clinical/escalation.py`）

| 维度 | 取值 |
|---|---|
| level | `emergency`（急症，立即就医/120）、`urgent`（紧急，尽快线下）、`crisis`（心理危机） |
| source | `chat` / `triage` / `medication` / `mental` |
| status | `open` → `in_progress` → `closed`（**仅允许单向流转**；同状态幂等；非法跨级 400） |

- **创建**：`create_ticket`，reason 必填（脱敏+截断 2000），contact 脱敏，detail 脱敏；写入审计 `escalation_created`；
- **列表/详情**：按当前用户隔离（他人工单返回 404，避免枚举）；
- **状态流转**：`update_status`（可 assignee/note，note 追加到 `detail.notes`，最多 20 条，写审计 `escalation_updated`；closed 写 `closed_at`）；
- **高危自动建单**：`create_from_triage(user_id, triage_level, reason, flags, symptoms, ...)`：
  `red/critical/emergency/immediate/call_120` → emergency（source=triage）；
  `orange/urgent/yellow` → urgent；`suicidal/self_harm/mental_crisis/crisis` → crisis（source=mental）；
  其余（如 green）返回 None 不建单。

### 真实输出样例

```json
{
  "escalation_create": {
    "id": "290ce3da-9fb9-4968-b8ef-433654bd11ea",
    "source": "triage", "level": "emergency",
    "level_label": "急症（建议立即就医/拨 120）",
    "reason": "胸痛伴大汗，建议立即就医；联系 138****5678",
    "status": "open", "contact": "138****5678",
    "detail": {"triage_level": "red", "flags": ["chest_pain", "diaphoresis"]},
    "created_at": "2026-11-21T02:03:06.274555"
  },
  "escalation_in_progress": {"status": "in_progress", "assignee": "duty-doctor-01"},
  "escalation_closed": {"status": "closed", "closed_at": "2026-11-21T02:03:06.364520"}
}
```

---

## 4. 知情同意真实输出样例

```json
{
  "consent_accept": {
    "consent": {
      "version": "2026-11-v1", "accepted": true,
      "accepted_at": "2026-11-21T02:03:05.973856",
      "detail": {"channel": "app", "phone": "138****5678"}
    },
    "terms": {"version": "2026-11-v1", "key_points": ["非诊断","非处方","急症拨120","隐私保护","可撤销","AI 输出仅供参考"]},
    "reused": false
  },
  "consent_status": {"accepted": true, "version": "2026-11-v1", "up_to_date": true, "current_version": "2026-11-v1"}
}
```

---

## 5. API（前缀 `/api/v1/clinical`，统一信封，全部需登录）

| 方法 | 路径 | 说明 |
|---|---|---|
| GET | `/consent/status?consent_type=` | 同意状态（版本/是否最新/时间） |
| POST | `/consent` | 接受同意 `{consent_type?, version?, member_id?, detail?}` |
| POST | `/consent/revoke` | 撤销 `{consent_type?, reason?}` |
| GET | `/consent/versions` | 版本列表（当前版本标记/要点） |
| GET | `/audit?limit=&action=` | 我的审计事件（倒序，可按 action） |
| GET | `/audit/verify` | 校验审计哈希链 |
| POST | `/escalations` | 创建工单 `{level, source, reason, member_id?, conversation_id?, contact?, detail?}` |
| GET | `/escalations?status=&limit=` | 我的工单列表 |
| GET | `/escalations/{ticket_id}` | 工单详情（仅本人） |
| PATCH | `/escalations/{ticket_id}` | 状态流转 `{status, assignee?, note?}` |

- 未登录：HTTP **401** + 统一信封 `Code=Unauthorized`；
- 参数/流转错误：400；工单不存在/非本人：404；
- `detail` 统一脱敏后入库（手机号/身份证/邮箱/银行卡）。

---

## 6. 测试

```bash
docker cp app/src/clinical/*.py zhongyi-backend:/app/app/src/clinical/
docker cp app/src/controller/clinical_governance_controller.py zhongyi-backend:/app/app/src/controller/
docker cp tests/test_clinical_governance.py zhongyi-backend:/app/tests/
docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_clinical_governance -v
```

`test_clinical_governance.py` **43 项**：

- 同意：条款要点/版本列表/非法版本；接受/幂等/旧版本非最新/撤销/无同意可撤销；
- 审计：哈希确定性/prev 敏感、链校验通过、hash 篡改检测、prev 断裂检测、空链、DB 链校验、
  用户与 action 过滤、detail 脱敏落库、DB 故障降级；
- 工单：级别/来源/流转表、高危 triage 映射、创建/列表/详情、open→in_progress→closed、非法流转、同状态幂等、
  跨用户隔离、contact 脱敏、`create_from_triage`；
- API（独立 FastAPI include router）：未登录 401、同意/撤销/版本、审计列表/校验、工单创建/流转 400/404。

---

## 7. 局限与上线说明

- **未重启 backend**（按任务要求）：新路由通过 `clinical_safety_router` 动态 include；
  当前运行中的容器需在下一次重启/镜像重建后才会在 live OpenAPI 中暴露这些接口（代码已 docker cp 部署）；
- 哈希链串行化依赖单进程写锁；多副本部署时需改用 PostgreSQL advisory lock/序列表保证全局顺序；
- 工单为本人维度（用户自述/系统建单），尚无医生工作台/派单队列（后续任务）；
- 同意条款目前内置 2 个版本；新增版本需同步 `CONSENT_VERSIONS` 与条款文本；
- 审计与同意记录长期保留；如需归档/清理策略另行定义（append-only 不建议删除）。

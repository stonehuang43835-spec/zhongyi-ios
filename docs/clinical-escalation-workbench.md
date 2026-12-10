# 工单工作台后端：SLA / 认领 / 备注 / 统计（task-83）

> P2 人工工单工作台后端：在 `clinical_escalations` 上扩展 **SLA 时限**、**首次响应**、
> **处理备注时间线**、**列表过滤/分页/统计/逾期**，并追加工作台 API。
> 路由仍由 `clinical_safety_router` 动态 include（模块存在即注册）。

---

## 1. SLA 口径

| level | 含义 | SLA 响应时限 |
|---|---|---|
| `emergency` | 急症（立即就医/拨 120） | **15 分钟** |
| `crisis` | 心理危机（心理援助/急诊） | **15 分钟** |
| `urgent` | 紧急（尽快线下就诊） | **2 小时（120 分钟）** |

- `create_ticket` 时写入 `sla_due_at = created_at + SLA(level)`（未知 level 按 urgent 120 分钟）；
- **逾期（overdue）**：`status ∈ {open, in_progress}` 且 `sla_due_at < now`；已关闭/无 SLA 不算逾期；
- 统计中的 **SLA 及时率**：`sla_compliance = first_response_at - created_at <= SLA(level)` 的工单 / 已响应工单；
- SLA 时限可用 `SLA_MINUTES` 常量调整（新增级别需同步）。

---

## 2. 首次响应 / 认领

- `POST /escalations/{id}/assign {assignee}` → 写 `assignee`；
  **首次认领**（`first_response_at is null`）时记录 `first_response_at=now`（首次响应时刻）；
- 后续改派只更新 assignee，**不重置** first_response_at；
- 已关闭工单不可认领（400）；
- `serialize_ticket` 返回 `sla_due_at / sla_minutes / first_response_at / response_minutes / overdue`。

---

## 3. 备注时间线

- `POST /escalations/{id}/notes {text}` → `notes` 追加 `{author, text, created_at}`（最多保留 50 条）；
- `text` 必填（空 → 422），写入前脱敏（手机号/身份证/邮箱等）；
- `PATCH /{id}` 状态流转时的 `note` 同时追加到 `notes` 时间线（author=assignee 或操作者）；
- 所有认领/备注/流转写审计哈希链（`escalation_assigned / escalation_note_added / escalation_updated`）。

---

## 4. 列表 / 分页 / 统计

`GET /api/v1/clinical/escalations?status=&level=&assignee=&overdue=&limit=&offset=`

- 过滤：`status`（open/in_progress/closed）、`level`（emergency/urgent/crisis）、`assignee`（精确）、
  `overdue`（true=仅逾期，false=仅未逾期；均只针对待处理工单语义）；
- 分页：`limit`（1-200，默认 50）、`offset`（默认 0），返回 `items/total/limit/offset/has_more`；
- 返回 `stats`（统计默认不含 status 过滤，保留状态分布语义，可按 level/assignee 过滤）：

```json
{
  "total": 2,
  "by_status": {"open": 1, "in_progress": 1, "closed": 0},
  "by_level": {"emergency": 1, "urgent": 1, "crisis": 0},
  "overdue": 1,
  "pending": 2,
  "responded": 1,
  "avg_response_minutes": 0.0,
  "sla_compliance": 1.0,
  "sla_minutes": {"emergency": 15, "urgent": 120, "crisis": 15},
  "generated_at": "2026-11-21T02:50:28.854598"
}
```

`GET /api/v1/clinical/escalations/stats?level=&assignee=` 单独返回同一统计结构。
统计字段：`by_status`/`by_level` 分布、`overdue` 逾期数、`pending` 待处理数、
`avg_response_minutes` 平均响应分钟（保留 1 位）、`sla_compliance` 及时率（0-1，未响应为 null）。

---

## 5. 真实 SLA 样例（容器内实跑，`_scratch/t83_sample.json`）

```json
{
  "emergency_ticket": {"level": "emergency", "status": "open", "sla_due_at": "2026-11-21T03:05:28.587175",
                       "sla_minutes": 15, "overdue": false},
  "urgent_ticket": {"level": "urgent", "sla_due_at": "2026-11-21T04:50:28.746679",
                    "sla_minutes": 120},
  "assigned": {"assignee": "duty-doctor-01", "first_response_at": "2026-11-21T02:50:28.770350",
               "response_minutes": 0.0},
  "note_timeline": [{"author": "duty-doctor-01",
                     "text": "已电话联系，指引急诊；家属电话 139****1111",
                     "created_at": "2026-11-21T02:50:28.782630"}],
  "overdue_list": {"total": 1, "items": [{"level": "urgent", "overdue": true,
                     "sla_due_at": "2026-11-21T02:45:28.764817"}]},
  "stats": {"total": 2, "by_status": {"open": 1, "in_progress": 1, "closed": 0},
            "overdue": 1, "pending": 2, "responded": 1,
            "avg_response_minutes": 0.0, "sla_compliance": 1.0}
}
```

---

## 6. 接口

| 方法 | 路径 | 说明 |
|---|---|---|
| POST | `/escalations` | 创建工单（自动 SLA） |
| GET | `/escalations?status=&level=&assignee=&overdue=&limit=&offset=` | 列表+统计+分页 |
| GET | `/escalations/stats?level=&assignee=` | 统计 |
| POST | `/escalations/{id}/assign` | 认领（首次记响应） |
| POST | `/escalations/{id}/notes` | 追加备注（时间线） |
| GET | `/escalations/{id}` | 详情 |
| PATCH | `/escalations/{id}` | 状态流转（open→in_progress→closed） |

统一信封、pydantic、登录态（未登录 401）；越权/不存在 404；非法参数/流转 400。

**权限说明**：当前无角色体系，**所有登录用户**可对本人名下工单执行认领/备注/状态流转
（用户自述/系统建单场景）；后续接入医生/客服工作台时，可在中间件按角色收紧
（如 `doctor/customer_service` 才能 assign/notes），本任务的 service 已保留 `operator` 参数便于审计。

---

## 7. 测试

```bash
docker cp app/src/clinical/escalation.py zhongyi-backend:/app/app/src/clinical/
docker cp app/src/controller/clinical_governance_controller.py zhongyi-backend:/app/app/src/controller/
docker cp tests/test_escalation_workbench.py zhongyi-backend:/app/tests/
docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_escalation_workbench -v
```

`test_escalation_workbench.py` **48 项（含 task-88 角色 scope 17 项）**：

- 纯函数：SLA 分钟/到期时间、响应分钟、逾期判定、统计（空/混合/及时率）、序列化 SLA 字段；
- DB：三种级别 SLA、认领首次响应/二次认领不重置/已关闭不可认领、备注时间线/空备注/脱敏、
  权限隔离、审计事件；status/level/assignee/overdue 过滤、分页与 has_more、列表统计、
  get_stats、triage 自动建单 SLA；scope=mine/all 全量/本人隔离、非法 scope、统计 scope；
- API（独立 FastAPI include）：列表过滤+统计、stats、assign、assign 404、notes、notes 空 422、未登录 401；
  医生/管理员/professional/客服默认 all、用户/无角色默认 mine、用户显式 all 降级 mine、非法 scope 400。
- 与既有 task-75 兼容：`test_clinical_governance.py` 43 项仍通过（合计 **91 项 OK**）。

---

## 8. 局限

- SLA 为**读时计算**（`sla_due_at` 固定、`overdue` 实时判断），无后台定时告警/自动升级任务；
  后续可加定时扫描（超时未认领 → 再升级/通知）。
- 统计默认按当前用户（mine）或全量（all）聚合；尚无全租户派单队列/按科室分组；
- 角色判定基于 `get_user_roles()`（当前由 accounts.account_type 映射 doctor/admin/patient）；
  医生/客服角色可看全量，但**工单认领/备注/流转**仍允许登录用户（service 保留 operator 便于审计）；
- 备注最多保留 50 条（超出截断最旧），审计链保留完整操作记录；
- 列表统计默认按 level/assignee 过滤后聚合（不含 status 过滤），前端如需 status 内统计可基于 items 计算。

---

## 9. 角色可见范围 scope（task-88）

`GET /escalations`、`GET /escalations/stats` 支持 `?scope=mine|all`：

| 当前角色（`get_user_roles()`） | 默认 scope | 显式 `scope=all` |
|---|---|---|
| doctor / admin / super_admin / professional / physician / nurse / customer_service / 客服 等 staff | **all** | all |
| patient / 无角色 / 其他 | **mine** | **降级 mine**（响应 `scope_downgraded=true`，文档注明） |
| 非法 scope（非 mine/all） | — | 400 |

- service：`list_tickets(..., scope="mine")`、`get_stats(..., scope="mine")`、`ticket_stats(..., scope=...)`；
  `scope="all"` 时不按 `user_id` 过滤，返回全量（仍按 level/assignee/status/overdue 过滤与分页）；
- 返回体新增 `scope`、`scope_downgraded`、`roles`，stats 内 `scope` 同步；
- 用户显式 all **选择降级而不是 403**（前端工作台共用一套调用，降级避免破坏页面；需严格 403 可后续加策略）；
- 演示账号 `escalation.worker@example.com`（account_type=doctor，is_active=true）保留可用。

**真实角色过滤结果**（容器内，完整 `_scratch/t88_scope_sample.json`）：

```json
{
  "role_resolution": {
    "doctor":  {"default_scope": "all",  "explicit_all": "all",  "explicit_all_downgraded": false},
    "admin":   {"default_scope": "all",  "explicit_all": "all",  "explicit_all_downgraded": false},
    "professional": {"default_scope": "all", "explicit_all": "all", "explicit_all_downgraded": false},
    "customer_service": {"default_scope": "all", "explicit_all": "all", "explicit_all_downgraded": false},
    "patient": {"default_scope": "mine", "explicit_all": "mine", "explicit_all_downgraded": true},
    "no_role": {"default_scope": "mine", "explicit_all": "mine", "explicit_all_downgraded": true}
  },
  "patient_a_mine": {"scope": "mine", "total": 1},
  "patient_a_all":  {"scope": "all", "total": 386},
  "stats_all":  {"scope": "all", "total": 386, "by_level": {"emergency": 67, "urgent": 291, "crisis": 28}},
  "stats_mine": {"scope": "mine", "total": 1}
}
```

> 说明：`all` 的全量数字包含历次测试工单（演示库累积），仅用于证明"跨用户可见/统计一致"；
> `mine` 只含当前用户自己的工单。

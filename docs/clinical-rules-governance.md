# 临床规则/指南药师审核治理（task-86）

> 目标：给内置临床规则（分诊红旗 + 用药安全）建立**可追溯的审核治理流程**：
> registry 聚合 → 药师/医师审核（pending → approved/rejected）→ 审核记录 + 哈希链审计 →
> 统计与 critical 规则清单。
>
> 约束：不改 Lead 文件/前端；不新增依赖；pydantic；Windows+UTF-8；`docker cp + unittest`，不重启 backend。

---

## 1. 模块与数据结构

| 文件 | 内容 |
|---|---|
| `backend/app/src/clinical/rules_registry.py` | 规则扫描、registry 合并、审核状态合并、submit_review、统计 |
| `backend/app/src/controller/rules_controller.py` | FastAPI `router`（`/api/v1/clinical/rules`） |
| `backend/tests/test_rules_registry.py` | 36 条测试（扫描/合并/过滤/统计/审核/审计/API） |

数据库（Lead 已建）：

- `clinical_rule_reviews`：`rule_type / rule_id / version / status / reviewer / notes / detail / created_at / reviewed_at`；
- `clinical_audit_events`：审核动作追加 `action="rules.review"` 的哈希链审计事件（复用 task-75 `clinical/audit.py`）。

### 1.1 registry 版本与来源

- **版本**：`2026-11-v1`（`REGISTRY_VERSION`，审核记录可带自定义版本）；
- **来源**（直接扫描，不复制规则内容）：
  - `clinical/triage.py`：红旗规则（`list_rules()`）；
  - `clinical/medication.py`：特殊人群规则（`SPECIAL_RULES`）+ 内置相互作用兜底（`FALLBACK_INTERACTIONS`）。
- **实测 registry 规模**：**166 条**
  - triage 74 条（emergency 62 / urgent 8 / crisis 4）；
  - medication 92 条（high 35 / medium 20 / low 2 / major 21 / moderate 14）；
  - **critical 122 条**（triage emergency/crisis + medication high/major），默认 `pending` 并置顶列出。

### 1.2 RuleRecord 字段

`rule_type` / `rule_id` / `category` / `level` / `action` / `source` / `version` /
`critical` / `status` / `reviewer` / `notes` / `reviewed_at`。

---

## 2. 审核流程

```
内置规则（代码扫描） ──合并最新审核记录──> registry（default pending）
        │
        ├─ GET /registry  ← 按 rule_type/status/q/limit 过滤
        ├─ GET /stats     ← counts / approval_rate / critical_pending
        │
        └─ POST /{rule_type}/{rule_id}/review  {status, reviewer, notes, version?}
                 │  需登录（药师/医师账号）
                 ├─ 校验：rule_type ∈ {triage, medication}；status ∈ {pending, approved, rejected}
                 ├─ 规则必须存在（否则 404 语义）
                 ├─ 幂等：同规则/版本/状态/审核人/备注重复提交 → 返回已有记录、不重复写
                 ├─ 写 clinical_rule_reviews（reviewed_at：非 pending 时写入）
                 └─ 写 clinical_audit_events(action="rules.review"，含前状态/审核人/备注)
```

### 2.1 状态机

| 当前 | 动作 | 允许 |
|---|---|---|
| pending | approve | ✅ approved |
| pending | reject | ✅ rejected |
| approved | reject | ✅（重新审核，记录新行，最新生效） |
| rejected | approve | ✅（重新审核） |
| 任意 | pending | ✅（回到待审，最新生效） |

- 历史不覆盖：每次审核新增一行，registry 取**最新一条**（`reviewed_at/created_at` 排序）；
- 幂等：完全相同的（规则/版本/状态/审核人/备注）重复提交不新增记录、不重复写审计。

### 2.2 审计

审核成功写一条审计事件：

```json
{
  "action": "rules.review",
  "resource": "clinical_rule",
  "resource_id": "triage:chest_pain_crushing",
  "status": "approved",
  "detail": {
    "rule_type": "triage", "rule_id": "chest_pain_crushing",
    "version": "2026-11-v1", "reviewer": "药师-验收",
    "previous_status": "pending", "notes": "..."
  }
}
```

- 审计复用 `clinical/audit.py` 的 append-only 哈希链（`prev_hash/hash`），detail 自动脱敏；
- 审计写入失败不阻塞审核主流程（降级返回空 audit 字段）。

---

## 3. API

统一信封 `{"RequestId","Code","Message","HostId","Data","Success"}`；只读公开，审核写操作需登录。

| 方法 | 路径 | 说明 |
|---|---|---|
| GET | `/api/v1/clinical/rules/registry?rule_type=&status=&q=&limit=` | registry + 过滤 + filtered counts |
| GET | `/api/v1/clinical/rules/stats` | 总量/类型/等级/状态 counts、critical、pending、approval_rate、sources |
| GET | `/api/v1/clinical/rules/reviews?rule_type=&status=&limit=` | 审核记录（倒序） |
| POST | `/api/v1/clinical/rules/{rule_type}/{rule_id}/review` | 提交审核（approved/rejected/pending） |

### 3.1 提交审核请求体

```json
{
  "status": "approved",
  "reviewer": "药师-验收",
  "notes": "已对照说明书复核，规则表述可接受",
  "version": "2026-11-v1"
}
```

- `status` 非法 → 422（pydantic Literal）；
- `reviewer` 空 → 422；未登录 → `Success=false` 的 401 语义信封；
- 规则不存在 → `Success=false`（404 语义）；rule_type 非法 → 400 语义。

### 3.2 响应示例（registry）

```json
{
  "Success": true,
  "Code": "Success",
  "Data": {
    "version": "2026-11-v1",
    "total": 166,
    "counts": {
      "by_type": {"triage": 74, "medication": 92},
      "by_status": {"pending": 165, "approved": 1, "rejected": 0},
      "critical": 122,
      "critical_pending": 121
    },
    "items": [{"rule_type": "triage", "rule_id": "chest_pain_crushing", "level": "emergency", "critical": true, "status": "pending", ...}],
    "disclaimer": "..."
  }
}
```

---

## 4. 实测（真实 DB，容器内）

```text
registry total: 166  version: 2026-11-v1
counts: by_type {triage:74, medication:92}; by_status {pending:166};
        critical 122 (critical_pending 122)
submit: approved idempotent: False audit_hash: cb7755c001b5
repeat idempotent: True
reviews total: 1  first: chest_pain_crushing approved
approved registry count: 1
```

- `triage/chest_pain_crushing`（emergency，critical）审核通过后：
  - `clinical_rule_reviews` 新增 1 行（reviewer=药师-验收，status=approved，reviewed_at 写入）；
  - `clinical_audit_events` 新增 `action=rules.review` 事件（哈希链）；
  - registry 中该规则 `status=approved`，`critical_pending` 减 1；
  - 重复相同提交 → `idempotent=True`，不重复写库。

---

## 5. 测试

```bash
docker cp backend/app/src/clinical/rules_registry.py zhongyi-backend:/app/app/src/clinical/
docker cp backend/app/src/controller/rules_controller.py zhongyi-backend:/app/app/src/controller/
docker cp backend/tests/test_rules_registry.py zhongyi-backend:/app/tests/
docker exec zhongyi-backend sh -c \
  'cd /app && /app/.venv/bin/python -m unittest tests.test_rules_registry -v'
```

`test_rules_registry.py` **36 条**：

- 规则扫描：triage ≥60、medication 特殊人群 + 相互作用、registry counts/critical/source/version；
- critical 规则等级集合（triage emergency/crisis、medication high/major）且默认 pending；
- 审核合并：approved/rejected 生效、最新一条优先、未知规则忽略、不改入参；
- 过滤：rule_type/status/q/limit 边界、counts 正确；
- 统计：counts/reviewed/approval_rate/sources/disclaimer；
- submit_review：approved/pending/rejected、非法类型/状态/审核人、规则不存在、幂等、
  不同备注新建、版本覆盖、审计 action=`rules.review`；
- 独立 FastAPI include：registry/stats/reviews 信封、非法过滤 400 语义、未登录 401 语义、
  提交成功、未知规则 404 语义、非法 status/reviewer 422。

实测：`Ran 36 tests ... OK`（容器内）。

---

## 6. 局限

1. **审核是流程记录，不替代药师正式签署**：本功能只记录谁在何时以何状态审核了哪条规则及意见；
   机构正式处方审核/药事制度仍需线下签署与留档；
2. **规则内容来自产品内置知识**：triage/medication 规则会随代码迭代变化，registry 版本目前为全局
   版本号，单条规则级别的版本差异需要后续扩展；
3. **状态合并取最新一条**：多审核人并发场景以 `reviewed_at/created_at` 最新为准，不做冲突合并；
4. **critical 规则仅标识风险等级**：approved 表示流程审核通过，不等于规则在临床场景绝对正确；
5. **DB 降级**：`clinical_rule_reviews` 不可用时 registry 仍返回全部规则（pending），审核提交会失败并
   返回 500 信封（不会静默成功）。

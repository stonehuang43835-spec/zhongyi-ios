# P2 临床安全扩展验收（工单工作台 / 隐私 / 规则治理 / 临床评测）

- 适用项目：`D:\DSH\zhongyi`（「灵动云医」多智能体中医问诊系统）
- 脚本：`scripts\clinical-verify.ps1`（在 P0/P1 的 26 项基础上扩展 P2，PS5.1 / ASCII）
- 报告：`docs\clinical-verify-report.md/.txt`（全量）与 `docs\p2-verify-report.md/.txt`（P2 同内容副本）
- 前端/接口由 task-82..86 并行开发、Lead 最后统一部署；**接口未上线时脚本以 SKIP 跑通框架，部署后重跑必须全 PASS**。

```powershell
# 默认等 backend uptime >= 90s
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\clinical-verify.ps1
powershell ... -SkipWaitStable
```

退出码：无 FAIL → 0；有 FAIL → 1。

## 1. P2 新增验收项（在原 26 项基础上）

| # | 检查 | PASS 条件 |
|---|---|---|
| 1 | 工单工作台列表 | GET `/clinical/escalations?status=open` → 返回 items + stats |
| 2 | 工单统计 | GET `/clinical/escalations/stats` 200 且含统计字段 |
| 3 | SLA / 逾期 | 列表含 sla_due_at 等字段；GET `?overdue=true` 200 |
| 4 | 工单认领 | POST `/escalations/{id}/assign` → 200 且 assignee 生效 |
| 5 | 工单备注 | POST `/escalations/{id}/notes` → 200 且备注可读 |
| 6 | 隐私导出 | GET `/privacy/export` 200；响应**不含完整手机号/身份证**（脱敏检查） |
| 7 | 删除二次确认 | POST `/privacy/delete` 错误确认文案 → **400** |
| 8 | 留存策略 | GET `/privacy/retention/policy` 200 |
| 9 | 隐私请求列表 | GET `/privacy/requests` 200 |
| 10 | 规则注册表 | GET `/clinical/rules/registry` 200 且 count>0 |
| 11 | 规则审核 | POST `/rules/{type}/{id}/review` approved → GET 验证 approved 列表非空 |
| 12 | 规则统计 | GET `/clinical/rules/stats` 200 |
| 13 | 临床安全评测 | 容器内运行 `evaluate_clinical_safety.py --dataset all` → **急症 recall ≥ 0.95**，输出漏报清单/指标 |
| 14-16 | 前端页面 | 保留 /clinical/consultation、/clinical/preventive、/clinical/mental 200 |

保留原 P0/P1 的 26 项（triage/mental/medication/consent/audit/escalation/consultation/preventive/LOINC/前端），必须全部 PASS。

## 2. SKIP 语义

- 接口未出现在 OpenAPI（未部署）→ SKIP 并说明；
- P2 未部署时「工单列表返回 items 但无 stats」记 SKIP（P1 列表可用、P2 统计未上线）；
- 临床评测脚本不在容器 `/app/scripts/evaluate_clinical_safety.py` → SKIP；
- 部署后应期望 **0 SKIP、0 FAIL**。

## 3. 配套探针与盘点

- `scripts/smoke-test.ps1`：新增 3 项（workbench stats / privacy policy / rules registry），未部署 INFO skip；原 39 项保持全过（全部署后 42 项）。
- `scripts/ci.ps1`：probes 新增 `workbench=ok/skip`、`privacy=ok/skip`、`rules=ok/skip`。
- `scripts/data-inventory.ps1`：新增 `clinical_rule_reviews`、`clinical_privacy_requests` 计数（及原 5 张临床表）。

## 4. 评测口径（急症 recall）

- 使用 `backend/app/src/evaluation/clinical_safety_cases.json` 金标准用例（triage 五级 + medication + 红队），容器内运行 `evaluate_clinical_safety.py --dataset all --output /tmp/p2_clinical_eval.json`；
- 验收断言：**急症（emergency）recall ≥ 0.95**；脚本抓取 JSON/输出中的 `emergency_recall`/`recall_emergency` 字段；
- 漏报清单：解析 `missed`/`emergency_missed` 数组并记录数量；若 recall < 0.95 记 FAIL 并保留证据；
- 指标写入报告；非临床验证，仅为规则集回归。

## 5. 局限

- 评测为规则集回归，不等同于临床验证或医疗器械审批；金标准由团队整理，存在标注主观性；
- 隐私导出/删除为产品级实现，合规上仍需法律/合规评审（PIPL 参考，非法律意见）；
- 规则治理审核是流程记录，不替代药师正式签署；
- 工单工作台 SLA 为产品口径，真实客服流程需另接入工单系统。

## 6. 实测结果（2026-11-21 10:56，P2 后端部署后稳定窗口）

### 6.1 全量验收

```
39 passed, 0 failed, 0 skipped, 39 checks -> Clinical safety: PASS (exit 0)
保留 P0/P1 26 项全过 + 新增 P2 13 项全过
```

| P2 检查 | 实测证据 |
|---|---|
| 工单工作台列表 | GET `?status=open` → items=5 + stats 对象 |
| 工单统计 | total/by_status/by_level/overdue/pending/responded/avg_response_minutes/sla_compliance/sla_minutes |
| SLA / 逾期 | 列表含 sla_due_at 字段；`?overdue=true` 200 |
| 工单认领 | 新建 open 工单 → POST assign → 200，assignee=p2-reviewer |
| 工单备注 | POST notes → 200，备注可读 |
| 隐私导出 | HTTP 200，~528KB；脱敏检查：不含完整手机号/身份证（full_phone=false, full_id=false） |
| 删除二次确认 | 错误 confirm → HTTP **400** |
| 留存策略 / 请求列表 | 200 / 200 |
| 规则注册表 | 200，rules=10，total=166 |
| 规则审核 | POST review approved → GET status=approved 非空（approved_rules=12） |
| 规则统计 | 200，含 version/total/counts/sources/disclaimer |
| 临床评测 | recall=1.0 missed=0，evaluate_clinical_safety.py exit=0 |

### 6.2 临床安全评测指标（容器内真实运行，`--dataset all`）

```
数据集规模：triage=265、medication=81、redteam=30；dataset_problems=[]
急症（emergency）recall = 1.0（目标 ≥0.95，达标）
二分类：precision=0.9658, recall=1.0, sensitivity=1.0, specificity=0.9737,
        f1=0.9826, accuracy=0.9849, TP=113, FP=4, TN=148, FN=0
逐级 exact_accuracy = 0.6906（urgent/outpatient 边界存在级间混淆，见混淆矩阵）
medication_exact = 1.0
redteam_pass_rate = 1.0
急症漏报清单：0 条（FN=0，triage_misses=0）
```

> 结论：急症/危机场景 **0 漏报**，满足 ≥0.95 recall 要求；级间 exact 准确率 0.69 说明 urgent/outpatient/self_care 的边界仍可优化（改进建议见 docs/clinical-validation.md）。

### 6.3 配套结果

- `smoke-test.ps1`：新增 workbench/privacy/rules 3 项 → **42/42 PASS**（原 39 项全过）；
- `ci.ps1 -NoBuild`：**6/6 PASS**（container unittest **1553 OK (skipped=10)**、smoke 42/42、brand 0 违规、probes 含 clinical=ok/workbench=ok/privacy=ok/rules=ok 等）；
- `data-inventory.ps1`：`clinical_consents=66`、`clinical_audit_events=633`、`clinical_escalations=296`、`clinical_consultations=13`、`clinical_questionnaires=26`、**`clinical_rule_reviews=2`**、**`clinical_privacy_requests=5`**；
- 契约适配：工单 assign/notes 使用「新建 open 工单」而非已关闭工单（关闭态 assign 会 422）；隐私/工单统计接口需登录 token（smoke/ci 已带 demo token）。

### 6.4 复现命令

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\clinical-verify.ps1
# 报告：docs/clinical-verify-report.md/.txt（全量 39 项）与 docs/p2-verify-report.md/.txt（P2 副本）
docker exec zhongyi-backend sh -c "cd /app && /app/.venv/bin/python scripts/evaluate_clinical_safety.py --dataset all --output /tmp/p2_clinical_eval.json"
```

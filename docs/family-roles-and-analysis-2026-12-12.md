# 家庭角色与家庭健康分析（2026-12-12 新功能 1）

> 用户需求原文：
> 以家庭为单位，定义每个人的角色（例如爸爸、儿子等），整个家庭可以互相通过**对话框模式**
> 分析自己或者家人的**最近几日或者某段时期**的身体状况；还可以设置**定时任务**，
> 例如 1 周推一次妈妈的健康分析给子女查看（健康数据主要是结合妈妈的身体情况和最近 7 天的情况，深度专业分析）。

## 1. 角色/称谓

- 关系枚举 `family_members.relation` 仍是 `self/spouse/child/parent/other`（多端共用，不改）。
- 新增 `family_members.relation_detail`（`VARCHAR(32)`，幂等 ALTER 已加），存**更细的角色 code**：
  `self/father/mother/son/daughter/husband/wife/grandfather_p/grandmother_p/grandfather_m/grandmother_m/grandson/granddaughter/brother/sister/other`。
- 为空时由 `relation + gender + 年龄`**确定性推导**（`family_roles.derive_role`）：
  `parent+female+<70 → mother`、`parent+male ≥70 → grandfather_p`、`child+male → son`、`spouse+female → wife`。
  **老数据无需迁移**。
- 标签由后端给，客户端不硬编码：`GET /api/v1/family-care/roles`（中/英，含可用时间窗）。
- 第三人称称呼统一用 `family_roles.possessive_label()`：`您母亲 / 您儿子 / 您爷爷`，
  AI 回答与推送标题都用它，**不直呼家人全名**。

## 2. 家庭对话分析（对话框模式）

用户直接说：

| 说法 | 行为 |
|---|---|
| 妈妈最近一周身体怎么样 | 解析 `mother` + 7 天 → 确定性报告，**秒回** |
| 分析一下爸爸这个月的血压趋势 | 含「分析」→ 30 天 + LLM 深度分析（6–7 秒） |
| 李芳最近 7 天怎么样 | 支持按**家人姓名**匹配（`xiaozhi_member.find_member`） |
| 妈妈最近三天睡得怎么样 | 3 天窗口 |
| 家人最近怎么样 | 命中家人词但没指定人 → **反问“您想看哪位家人”**，并列出现有家人 |
| 妈妈吃什么了 / 妈妈今天提醒我吃药 | **不接管**，让给原来的记录/查询链路 |
| 我的血压 / 我最近睡得怎么样 | **不接管**，仍走本人链路 |

实现：`service/family_analysis_chat.py`，接在 `chat_preanswer_service.preanswer` 里
**位置在「定位」之后、「指标下钻/普通数据查询」之前** —— 否则“我妈的血压”会被当成“我的血压”。

时间窗解析：`最近三天/一周/两周/一个月/7天/14天/30天` → 吸附到 `3/7/14/30`（取不小于请求值的档）。

## 3. 分析内容（确定性骨架 + 可选模型深化）

`service/family_analysis.py::analyze_member()`：
取数复用 `consultation_assessment.collect_assessment_facts`（档案/体检/舌象/穿戴/今日上报）+
按时间窗补 7/14/30 天穿戴明细（睡眠分段、血压对、步数按天求和、心率区间）。

输出固定六段（与全局「分析类」规格一致）：

```
【结论】【数据依据】【档案与检查】【可能关注点】【建议】【复测与边界】
```

- **血压按个人校准显示**（全局 P0：`bp_calibration_store`），不吃原始值。
- 睡眠只取**整夜**（`sleep_insight.describe` 分类），午睡不计入、不相加。
- `use_ai=false` 时保证断网/模型故障也能给子女看；`ai=false` 会如实写进响应。
- 结尾固定带“康养参考、不替代医生面诊；胸痛/呼吸困难/意识改变立即 120”。

## 4. 定时推送（例如每周一次妈妈的分析给子女）

- 表 `family_analysis_subscriptions`：`subject_member_id`（被分析的人）、`recipient_account_id`（收的人）、
  `period_days`、`frequency(weekly/biweekly/monthly)`、`weekday`、`month_day`、`hour`、`enabled`、`use_ai`、`last_sent_at`。
- 调度：`next_due_at`（展示“下次什么时候”）与 `previous_due_at`（判断“现在该不该推”）分离；
  `is_due` 条件 = 启用 + 已过最近计划时刻 + **未超过 1 天宽限** + 这一轮 `last_sent_at` 早于该时刻。
  停服多天**不会补一堆积压**。纯函数单测覆盖（含周一/双周/每月 15 号/停用）。
- 执行：`worker.tasks.family_analysis_push_task`（beat 每天 08:10，`FAMILY_PUSH_HOUR/MINUTE` 可调）
  → `run_due_subscriptions()` → `analyze_member(use_ai=True)` → 写 `family_alerts`
  （`alert_type=family_analysis`，客户端已有轮询与通知路由）。
- 失败不静默：AI 失败仍推确定性报告；成员不存在/越权只记日志并跳过，不把数据推给不该看的人。

## 5. 接口（全部 Bearer 鉴权，越权由 records_service 拦）

```text
GET    /api/v1/family-care/roles                       角色选项 + 可用时间窗
PUT    /api/v1/family-care/members/{id}/role           设置角色（同时校正 relation）
GET    /api/v1/family-care/analysis-targets            可分析家人（含 role_label/possessive）
GET    /api/v1/family-care/members/{id}/analysis?days=&use_ai=
POST   /api/v1/family-care/members/{id}/analysis       {days, use_ai, lang}
GET    /api/v1/family-care/subscriptions               订阅列表（含 subject_role_label/period_label/next_due_at）
POST   /api/v1/family-care/subscriptions               {subject_member_id, period_days, frequency, weekday, hour, use_ai}
PATCH  /api/v1/family-care/subscriptions/{id}          改时间/频率/开关
DELETE /api/v1/family-care/subscriptions/{id}
POST   /api/v1/family-care/subscriptions/{id}/run      立即推一次（预览/排查）
```

> ⚠️ 路由前缀是 `/api/v1/family-care`，**不要**并入 `controller/family_controller.py`——
> 那个文件已被「家人好消息」（`/api/v1/family/good-news`）占用（2026-12-12 曾误覆盖，已从备份恢复并用哈希核对）。

## 6. 回归

```powershell
$vpy='_scratch\backend_fix\.venv\Scripts\python.exe'   # 有 sqlmodel
& $vpy zhongyi-agentic\backend\tests\test_family_roles_analysis.py
```

16 项：角色推导/校验/称谓、时间窗吸附、对话识别（家人/姓名/深度/不误抓本人与记录句/歧义反问）、
调度（周一/双周≥14天/每月 month_day/到期窗口/停服不补/停用不推）。

## 7. 状态与边界（不得写成已验证）

- 后端：代码完成，**未部署**（需重建 backend + worker/beat，且新表/新列随 `create_db_tables` 的幂等 DDL 生效）。
- 四端 UI：家庭角色设置、家人分析入口、定时推送设置**待接**（见 `docs/RULES_AUDIT_2026-12-12.md` §6-B）。
- 真机/生产：**未验证**。

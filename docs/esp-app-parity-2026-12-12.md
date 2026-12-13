# ESP ≡ APP 全局能力对齐（2026-12-12 用户强制规则）

> 用户规则原文：「APP端任何关于用户的信息、数据、记录、分析等，都是在ESP端同步实时查询并支持分析喂入的，
> 全局如此，不可缺失。」
>
> 登记册：`ESP-024`（身份/年龄）、`ESP-025`（能力矩阵缺口 + 分析上下文）、`ESP-026`（数据对象被误判分析）。

## 0. 规则落地为两条硬约束

1. **可查询**：APP 能看到的每一项用户信息/数据/记录/分析，ESP 必须能用一句自然语言问出来并拿到真实内容；
2. **可喂入**：同一批数据必须进入 `_live_daily_context()`，使分析类问题能引用（不是只给查询用）。

## 1. 24 项能力矩阵（ESP 侧全部有落点）

| # | APP 能力 | ESP 实现 | 查询示例 |
|---|---|---|---|
| 1 | 身份（姓名/年龄/性别） | `identity_answer` | 我叫什么名字 / 我多大了 |
| 2 | 成员档案（既往史/用药/过敏） | `_companion_profile_text` | 我有什么病史 |
| 3 | 今日首检 | `first_check_context` | 我今天的首检怎么样 |
| 4 | 舌象记录 | `tongue_context_service` | 我的舌象怎么样 |
| 5 | 体检/检查/化验 | `HealthCheckup` | 我最近的体检报告 |
| 6 | 每日健康档案 | `daily_summary` | 今天的健康记录 |
| 7 | 今日上报（三餐/活动/不适） | `daily_report` | 我今天吃了什么 |
| 8 | 穿戴指标 | `metrics_summary` | 我的血压是多少 |
| 9 | 健康评分 | `health-overview` | 我的健康评分多少 |
| 10 | 综合评估 | `health_assessment` | 综合评估我的身体 |
| 11 | 用药咨询 | `health_med` + 安全闸门 | 我最近在吃什么药 |
| 12 | 提醒/待办 | `health_tasks` | 我今天有什么待办 |
| 13 | 外出定位 | `location` | 我刚才去哪了 |
| 14 | 报平安 | `check_in` | 我出门了 |
| 15 | 症状咨询 | `build_symptom_answer` | 我头晕 |
| 16 | 体质测评 | `care_artifact_answer` | 我是什么体质 |
| 17 | 康养知识库 | `knowledge_service` | 高血压怎么调理 |
| 18 | 个人知识库 | `private_knowledge` | 我的知识库里怎么写 |
| 19 | 周报/本周小结 | `weekly_story` | 我这周怎么样 |
| 20 | 分享卡 | `care_artifact_answer` | 我的健康成果卡 |
| 21 | 转介包 | `care_artifact_answer` | 我的转介单 |
| 22 | 康养准则 | `care_segment_service` | 我的慢病策略 |
| 23 | 家庭 | `FamilyMember` | 家里人的情况 |
| 24 | 每日关怀/今日方案 | `time_slot_guidance` | 今天要注意什么 |

## 2. 分析上下文（喂入模型）10 项齐备

`voice_controller._live_daily_context()` 现有：成员档案（姓名/年龄）· 今日首检 · 舌象 · 检查/体检 ·
每日档案 · 今日上报 · 穿戴指标 · 公共知识库 · 个人知识库 · 康养准则。

## 3. 本轮修掉的三个真实缺口

### ① 身份与年龄（ESP-024）
- `preanswer` 无身份分支 → 新增 `service/identity_answer.py`，返回 `local_identity`；
- `_companion_profile_text` 只给「称呼」不给姓名/年龄，且 `family_members` **无 age 列** →
  新增 `_member_age()` 由 `birth_date` 算周岁，输出「姓名/日常称呼/性别/年龄/出生日期/身高体重」。

生产实测：`我叫什么名字`→您叫黄磊；`我多大了`→您今年 51 岁；`我是谁`→您是黄磊，男，51 岁。

### ② 体质/转介包/分享卡（ESP-025）
矩阵审计发现这三项 ESP 无落点 → 新增 `service/care_artifact_answer.py`，返回 `local_care_artifact`。

生产实测：`我是什么体质`、`我的转介单`、`我的健康成果卡` 均返回真实内容。

### ③ 数据对象被误判为分析类（ESP-026，本轮最隐蔽）
**现象**：`我的舌象怎么样` 返回空，而 `我的舌象记录` 正常；`看看舌象` 同样为空。

**根因**：`analysis_scope._ANALYSIS_MARKERS_STRICT` 里含 **「舌象」「体质」** 这类**数据名词**，
只要出现就判成分析类 → 提前返回空字符串 → 用户看到"没查到"。

**修法**：
- 把「舌象/体质」从分析标记移除（它们是可查询的数据对象，不是分析意图）；
- 新增 `_DATA_OBJECTS`（舌象/体质/首检/体检/报告/档案/记录/提醒/定位/转介/分享卡）
  与 `_ANALYSIS_INTENT`（分析/评估/解读/原因/为什么/怎么办/建议/要不要紧/严重…）：
  **有数据对象且无分析意图 → 一律按查询处理**；
- `_RECORD_QUERY_WORDS` 分支的排除词统一改用 `_ANALYSIS_INTENT`
  （原先手写短列表缺「要不要紧/帮我看看」，导致「帮我看看这个体检报告要不要紧」被判成查询）。

## 4. 验证

| 层级 | 结果 |
|---|---|
| `tests/test_esp_app_parity.py`（24 项矩阵 + 上下文 + 分支顺序） | **51 passed, 0 failed** |
| `tests/test_analysis_scope_data_objects.py`（29 项查询/分析边界） | **29 passed, 0 failed** |
| `tests/test_identity_answer.py` | **26 passed, 0 failed** |
| 生产 `verify_parity_prod.py`（14 真实问法 + 上下文 6 项） | **20 passed, 0 failed** |
| 既有 `test_consultation_quality.py` | OK（21 项） |

生产真实回答节选：

```
我叫什么名字   → local_identity     您叫黄磊。
我多大了      → local_identity     您今年 51 岁。
我是什么体质   → local_care_artifact 您的体质是…脾虚湿困、脾肾阳虚…
我今天的首检怎么样 → local_first_check 【最近一次首检（今日尚未做）（2026-12-11）】…
我的舌象怎么样  → local_tongue      2026-12-06 最近一次舌象记录：舌色淡红…
我最近的体检报告 → health_archive   档案里有 4 份体检/检查记录…
我的血压是多少  → data_drilldown    今天最近一次血压 148/100 mmHg
我的健康评分多少 → health_score     您当前的综合健康评分是 59 分…
我今天有什么待办 → health_tasks     待办/计划：…
我刚才去哪了    → data_local       刚才最后记录的地点是…
我的转介单     → local_care_artifact 就医转介资料已备好，包含…
我的健康成果卡   → local_care_artifact 健康成果卡：健康分 59，步数 11452…
```

## 5. 维护约定（写进 AGENTS.md）

- 新增任何 APP 侧用户数据/记录/分析功能，**同一轮**必须：
  ① 在 `preanswer` 加确定性查询分支（或并入已有分支）；
  ② 在 `_live_daily_context()` 注入该数据；
  ③ 在 `tests/test_esp_app_parity.py` 的 `MATRIX` 里加一行。
- **数据名词不得写进 `_ANALYSIS_MARKERS_STRICT`**：舌象/体质/首检/体检/报告/档案/记录
  都是"可查询对象"，写进去会让查询被误判成分析而返回空。

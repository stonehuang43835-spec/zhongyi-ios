# 建档质检闸门：禁止重复上传 + 原件可信度校验（REC-010，2026-12-12）

> 用户原话（强制，全局）：
> 「建档案过程中，必须严禁把同一个化验单或者体检报告等重复上传，并且解析未其他日期了，
> 这个无比禁止，强制禁止，全局。但要 100% 保证解析好每个用户的健康档案所提供的原始报告、
> 化验单等。你看这个如何在建档流程中增加一个质检动作。」

本文就是那道**质检动作**的设计与验证记录。

## 1. 结论

在 `_create_checkup_with_items()` **真正写库之前**插入 `checkup_quality_gate.quality_check()`，
它在四个层面把关：

| 层面 | 判据 | 不通过时 |
|---|---|---|
| **内容去重** | 报告正文指纹 / 指标签名 / 摘要 / 前缀 / 相似度 ≥0.92 | 复用已有记录，不新建 |
| **日期可信** | 原文可定位 + 非上传时间 + 非未来 + 非过早 | 不建档，结论告知用户 |
| **来源真实** | 不是 App 界面截图 OCR | 不建档 |
| **不误伤** | 内容不同即各自建档（同日多项检查正常） | 正常建档 |

## 2. 为什么必须"与日期无关"去重（这是根因）

旧逻辑 `find_duplicate_for_create()` 是：

```python
先按 (日期, 归一机构, 类型) 分组  →  再在组内做模糊匹配
```

**致命漏洞**：日期一旦解析错，分组就不同，去重**直接失效**。

真实事故链：

```
同一张 App 界面截图上传两次
  ├─ 第一次解析出 2026-04-27  → 分组 (04-27, 和祐医院, exam)
  └─ 第二次解析出 2026-11-23  → 分组 (11-23, 和祐医院, exam)
                                  ↓
                        分组不同 → 去重不触发 → 建档两条
```

所以新模块的主判据是**报告内容本身**，日期只作辅助确认，**绝不作为分组前提**。

## 3. 实现（`service/checkup_quality_gate.py`）

纯函数、零 token、不碰 DB，可单测。

### 3.1 内容指纹（排除日期与机构）

```python
def content_fingerprint(row) -> str:
    # 正文优先 → 指标签名 → 摘要
    # 刻意不含 checkup_date / institution
```

判同四路信号（任一成立即视为同一份）：

1. **指标签名完全一致**（≥1 项）
2. **摘要归一后一致**且 ≥20 字
3. **正文互为前缀**（完整版 vs 截断版；容忍 OCR 差异，阈值 0.82）
4. **正文相似度 ≥0.92**（长度差 >25% 则否决，防不同报告误合）

### 3.2 日期可信度（`evaluate_date_confidence`）

| 情况 | 判定 |
|---|---|
| 无日期 | `none` |
| 未来日期 / 早于 2010 | **`low`** |
| **原文里找不到对应写法** | **`low`**（来源不明） |
| 紧邻「上传/已解析/截图」或带 `HH:MM`+`MB/KB` | **`low`**（上传时间戳） |
| 紧邻「检查日期/采样时间/报告日期」等强标签 | `high` |
| 其余（正文里孤立日期） | `medium` |

`low` → 拒绝建档。

### 3.3 四种结论

```python
VERDICT_OK            # 可以建档
VERDICT_DUPLICATE     # 复用已有记录（补缺失指标，不动日期）
VERDICT_DATE_REJECTED # 日期不可信，不建
VERDICT_UI_ARTIFACT   # App 截图，不建
```

结论写入 `document.extracted.checkup_quality`，用户能看到「为什么没建」，原文始终可查
（**原件 100% 保留**，不做任何删除）。

## 4. 关键设计取舍

### 4.1 为什么"同一天多项检查"必须都能建

同一天做 CT + 超声 + 多项化验是完全正常的。若因为"日期相同"就合并，
用户会丢掉真报告——这违背"100% 保证解析好每份原件"。

因此判重只看**内容**，不看日期。回归用例专门锁定这一点。

### 4.2 为什么"上传"不能一刀切

`上传康养文档` 是 App 功能按钮，它后面紧跟的往往正是真实体检日期。
只有「上传/体检报告」**同时伴随 `HH:MM` 时间或 `MB/KB` 文件大小**时才判为上传时间戳。

### 4.3 为什么采样日优先于报告日

一份化验单常是「6/28 采集、6/29 报告」。用户问"这次检查是哪天做的"，
应回答**来院采样那天**（6/28），而不是报告出具日。

## 5. 验证

### 5.1 单元测试（15 项全绿）

```powershell
python zhongyi-agentic/backend/tests/test_checkup_quality_gate.py
→ Ran 15 tests ... OK
```

覆盖：同内容同日期/不同日期判重、OCR 空白差异、截断版、指标签名兜底、
同日不同报告共存、不同化验单共存、上传时间/未来/原文无此日期拒绝、
强标签高可信、App 截图拒绝、指纹与日期机构无关。

### 5.2 生产数据回放（13 条真实记录）

| 结论 | 数量 | 明细 |
|---|---|---|
| `duplicate` | 2 | `afbed99f`、`1172d8c7`（确为重复上传） |
| `ui_artifact` | 1 | `eb3eebb3`（App 界面截图） |
| `ok` | 10 | 真实不同报告 |

**没有误杀任何一条真实报告。**

### 5.3 首传不误拦 + 重复全识别

用 8 份真实报告样本（体检总检、头颅MRI、肺部CT、左踝CT、右踝CT、超声弹性、类风湿因子、关节痛标本）：

```
空档案首传：        8/8 全部 ok        （误拦 = 0）
增量依次入库：      8/8 互不判重
同一份二次上传：    8/8 全部 duplicate （漏判 = 0）
RESULT: PASS
```

### 5.4 容器内实测（线上代码）

```
同日不同日期重复 -> duplicate
空档案首传       -> ok
上传时间当日期   -> date_rejected
records_service 已接入质检: True
```

## 6. 部署

- `deploy_backend_fix.py --files service/checkup_quality_gate.py service/records_service.py --services backend worker`
- `zhongyi-backend healthy` / `zhongyi-worker healthy`
- 公网冒烟：`plans 200 / kb_health 200 / manifest 200`
- 备份：`/opt/zhongyi-agentic/backend/_backup_20261212-201343`

## 7. 接口变化（供四端对齐）

`_create_checkup_with_items()` 返回值从 3 元组改为 4 元组：

```python
(checkup, items, created, quality)
# quality = {
#   "verdict": "ok|duplicate|date_rejected|ui_artifact|needs_review",
#   "reasons": [...],
#   "date_confidence": "high|medium|low|none",
#   "content_fingerprint": "text:...",
#   "duplicate_id": "...",
# }
```

- `checkup is None` → 被质检拦下，**未写入任何 checkup**。
- 文档侧：`document.extracted.checkup_skipped` + `checkup_quality` 携带原因。
- 手工录入：`create_checkup` 被拦时抛 `RecordsValidationError`（不再静默写错）。

**端上建议文案**（待四端补齐）：
- 重复：`这份报告已经在档案里了，已为你补充新增指标。`
- 日期可疑：`这份报告没能识别出可信的检查日期，已保留原件，请在详情里手动确认日期。`
- 界面截图：`这是一张 App 界面截图，不是报告原件，已跳过归档。`

## 8. 遗留

1. **UI 文案未做**：四端还没接 `checkup_quality` 的提示语（后端已提供字段）。
2. **`needs_review` 分支暂未启用**：当前只区分 ok/duplicate/date_rejected/ui_artifact；
   若将来要"低置信度但允许人工确认后建档"，可直接用该枚举。
3. **全库历史数据未批量重跑**：本次只回放了举证用户 13 条。
   建议后续对全库跑「按新规则重算 vs 现有值」对比，输出偏差清单人工确认（只出清单，不改数据）。

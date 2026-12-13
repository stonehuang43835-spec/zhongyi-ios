# 用户数据源 MCP 覆盖全审（2026-12-12）

> 用户要求：「保证所有记录、资料、档案等，都能通过 MCP 小智查询**并引用**」。
>
> 登记册：`ESP-031`

## 0. 方法：从数据库枚举，不靠记忆

之前的修复都是"想到一个补一个"，必然漏。这次改为**数据源驱动**：

```
① SELECT tablename FROM pg_tables  →  114 张表
② 筛出 30 个「用户个人数据域」（排除系统/配置/知识库/商业化）
③ 每域给 2 条真实问法，打生产 preanswer / _answer / 模型链路
④ 检查 _live_daily_context() 实际注入内容（18 个应注入域）
```

判据只有一条：**真实返回有内容**（不出现「查不到/看不到/不知道」）。

## 1. 审计结果：22 处查不到 + 5 项未注入

### 1.1 缺「可查询」的 12 个域

| 数据域 | 数据库表 | 实际数据 | 原结果 |
|---|---|---|---|
| **健康文档** | `health_documents` | **22 份** | 直答空 |
| **设备状态电量** | `member_devices` | **7 台** | 直答空 |
| 陪伴记忆 | `companion_memories` | 1 条 | 直答空 |
| 症状记录 | `health_events` | 有 | 直答空 |
| 康养偏好 | `member_care_preferences` | 有 | 直答空 |
| 关怀签到 | `daily_care_checkins` | 有 | 直答空 |
| 每日指导 | `daily_guidance_records` | 有 | 直答空 |
| 家庭预警 | `family_alerts` | 有 | 直答空 |
| 健康目标 | `health_goals` | 0 条 | 直答空 |
| 运动记录 | `wearable_workouts` | 0 条 | 直答空 |
| 地理围栏 | `member_geofences` | 部分 | 直答空 |
| 处方 | `prescriptions` | — | 直答空 |

**最严重的是健康文档 22 份**：用户真的上传了 22 份资料，问「我上传过什么」却完全答不出。

### 1.2 缺「可引用」的 5 个域

`_live_daily_context()` 应有 18 个数据域，实测只注入 **13 个**：

| 缺的项 | 后果 |
|---|---|
| **健康评分** | 分析不知道当前分数与封顶原因，可能给出与评分矛盾的建议 |
| **外出定位** | 问「我上午在外面吗」类分析引不到位置 |
| **康养准则** | 个人慢病策略只在 `dialog_voice_bridge` 里拼，直连链路缺 |
| **个人知识库** | 只在调用方显式传 `kb_context` 时才有，默认空 |
| **康养知识库** | 同上 |

## 2. 修复

### 2.1 新增 `service/records_qa.py`（12 类资料直答）

接入 `preanswer`，返回 `local_record`，并加入 `_DIALOG_EXCLUDED_QUERY_TYPES`。

**统一原则**（与 `profile_qa` 一致）：只读、确定性、**无数据时明确说缺什么 + 去哪补，绝不返回空串**。

模型导入按真实模块修正：

| 类 | 真实模块 |
|---|---|
| `CompanionMemory` | `model.voice_models` |
| `MemberCarePreference` | `model.member_preference_models` |
| `FamilyAlert` | `model.membership_models` |
| `MemberGeofence` | `model.location_models` |
| `DailyGuidanceRecord` | **无 SQLModel 类** → SQL 直查 |

### 2.2 `_live_daily_context()` 补 5 项注入

| 补的项 | 实现 |
|---|---|
| 健康评分 | `records_service.get_health_overview()`，带 `tone` 与风险封顶 |
| 最近位置 | `member_location_records` 取最近 3 条地址 |
| 康养准则 | `care_segment_service.prompt_block_from_record(full_record)` |
| 个人知识库 | `private_knowledge_service.search()`；**为空也注入「暂无」** |
| 康养知识库 | `knowledge_service.kb_v2_quick_answer()` |

### 2.3 修掉 3 个真实 API 误用

| 误用 | 现象 | 修法 |
|---|---|---|
| `AsyncSession.exec(sql, params)` | `takes 2 positional arguments but 3 were given` | 改 `execute()` |
| `kb_v2_quick_answer(query, top_k=2)` | `unexpected keyword argument 'top_k'`；且返回 **str** 不是 dict | 改 `(query, lang)` + 结果当 str |
| 同步函数被 `await` | TypeError / 阻塞事件循环 | `asyncio.to_thread` |

**个人知识库空态也注入**：该账号确实 0 条私有资料，注入「暂无用户上传的私有资料」，
模型才知道是"用户没上传"而不是"漏读了"——这是可引用性的细节要求。

## 3. 验证

### 3.1 查询覆盖

```
33 数据域 × 2 问法 = 66 问
修复前：失败 22 处
修复后：失败 0 处
```

### 3.2 引用（上下文注入）

```
修复前：13 / 18 域
修复后：18 / 18 域 PASS
上下文长度：5462 字 → 7222 字（+32%）
```

逐项全部 PASS：身份、既往史用药、今日首检、舌象、体检化验、健康文档、每日档案、
今日三餐、今日上报、穿戴指标、运动记录、健康评分、提醒待办、外出定位、康养准则、
个人知识库、康养知识库、当前时间。

## 4. 生产实测样例

```
我的健康文档有哪些    → local_record  您上传了 22 份健康文档，最近几份：…
我的设备电量多少      → local_record  黄磊的 IZ18 电量 88%；…
我的康养偏好是什么    → local_record  您的康养偏好：…
我有什么预警         → local_record  目前没有家庭预警，家里一切正常。
我的健康目标是什么    → local_record  您还没有设定健康目标。可以在「我的 → 健康目标」…
我最近有什么运动记录   → local_record  还没有运动记录。戴上设备运动后会自动记录…
```

## 5. 已固化的规则

1. **新增任何用户数据表，必须同时**：① `records_qa`/`profile_qa` 加查询分支；
   ② `_live_daily_context()` 注入；③ `tests/test_data_coverage_prod.py` 加 2 条问法；
   ④ `tests/test_context_injection_prod.py` 的 `REQUIRED` 加一行。
2. **空数据也要有确定回答**：说「暂无 + 去哪补」，不得返回空串、不得静默跳过注入。
3. **每隔一段时间重跑本审计**（枚举 `pg_tables` 对比 30 域清单），防止新增表漏接。
4. 验证 ESP 修复**必须在 `zhongyi-xiaozhi-mcp` 容器内跑**（`prod_py.py <script> zhongyi-xiaozhi-mcp`），
   只在 backend 容器验证会得出错误结论（`ESP-028` 的教训）。

## 6. 最后一公里：化验单是否被真正引用

「上下文里有化验单」≠「模型回答时引用了化验值」。端到端验证（`tests/test_lab_citation_prod.py`）：

```
问：帮我分析一下我最近的化验结果
答：…乙肝病毒DNA 1.87E+04 IU/mL，参考小于 30…低密度脂蛋白 3.45，参考上限 3.37…

问：帮我分析我的肝功能和肾功能
答：…谷丙转氨酶 33.3、谷草转氨酶 27.8，肌酐 78、尿素氮 5.1…（6月28日 DNA 降到检测下限）

问：结合我的血压和化验单，帮我分析风险
答：…今晚 151/102，近七天平均 151/101…LDL 3.45 比 3.37 高…
```

**15/15 通过**，全部引用真实值、无「看不到/查不到」话术。

### 验证过程中踩的两个坑（记录以免误判系统）

| 坑 | 现象 | 真相 |
|---|---|---|
| 查错列名 | 用 `health_checkup_items.value`（不存在） | 真实字段是 `value_num` / `value_text`，导致"真实值清单为空"→ 所有回答都被误判未引用 |
| 中文口语数字 | 模型说「一点八七乘十的四次方」「三点四五」「一百五十一比一百零二」 | 用阿拉伯数字直接比对必然不匹配 → 需做**中文数字归一化**再比 |

归一化覆盖：`X点YZ` 小数、`一万八千七`（口语省略百位）、`三十三点三`（多字整数）、
`乘十的N次方`（指数形态）。

**结论：模型确实在引用真实化验值，两处失败均为验证脚本问题。**

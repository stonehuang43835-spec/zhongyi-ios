# ESP / 全端数据可查询性全面复核（2026-12-12）

> 用户报障：「ESP 语音竟然不知道绑定用户个人信息，还有哪些本程序数据被 ESP 程序约束了，全面复核恢复；
> 今日首检也在 ESP 查不到，还有哪些，全部搞定能查询并且融入分析类问题」。
> 登记册：`ESP-023`（P0，fixed）。

## 1. 先回答「个人信息」这件事

**成员档案本身是通的**，不是缺陷。ESP 分析类问题走
`xiaozhi_mcp._answer_dialog_choice` → `dialog_voice_bridge.answer_through_dialog`，
后者内部会并行取：

| 数据 | 来源 | 结论 |
|---|---|---|
| 完整档案（含用药/过敏/既往史/体质/BMI） | `records_service.get_full_record()` | ✅ 有 |
| 今日实时上下文 | `voice_controller._live_daily_context()` | ✅ 有（但见 §2 缺项） |
| 指标分析上下文 | `metric_analysis_context.build_metric_analysis_context()` | ✅ 有 |
| 个人知识库 | `private_knowledge_service.search()` | ✅ 有 |
| 公共知识库 | 调用方传入或 `_self_public_kb()` | ✅ 有 |

所以「不知道绑定用户个人信息」的真实感受，来自**查询类问题**（不含「分析」二字）
走的是 `preanswer` 确定性短答，而它缺首检等分支；以及分析上下文里缺首检。

## 2. 审计结果：缺什么，补了什么

对 `_live_daily_context()` 函数体做了逐项审计（不是整个文件，避免误判）：

| 数据面 | 修复前 | 修复后 |
|---|---|---|
| 今日首检（面象/舌象/风险/注意事项） | ❌ **缺失** | ✅ 已注入 |
| 舌象 | ✅ | ✅ |
| 检查/体检（HealthCheckup） | ✅ | ✅ |
| 每日档案（daily_summary） | ✅ | ✅ |
| 今日上报（三餐/活动/不适/感受） | ✅ | ✅ |
| 穿戴指标（含血压个人校准） | ✅ | ✅ |
| 公共知识库 / 个人知识库 | ✅ | ✅ |
| 成员档案（用药/过敏/既往史/体质） | ✅（经 `get_full_record`） | ✅ |
| 提醒 / 待办 | 由 `preanswer` 的 `health_tasks` 分支覆盖 | 同 |
| 家庭 | 由家庭分析链路覆盖，不在单人问询上下文 | 同 |
| 位置 | 由 `preanswer` 定位分支覆盖 | 同 |

**结论：唯一真正被漏掉的是「今日首检」**，其余数据面都在。

## 3. 根因（四个叠加点）

1. `_live_daily_context()` 注入了舌象、检查、档案、穿戴、知识库，**唯独没有首检**；
2. `chat_preanswer_service.preanswer()` 有舌象分支（`local_tongue`），**没有首检分支**，
   「我今天首检怎么样」直接落到大模型 → 模型看不到数据 → 回「没查到」；
3. 即便加分支，如果放在 `_SCORE_PATTERNS` 之后，
   「我今天的首检**身体状况**怎么样」会先命中「身体状况」被评分分支抢走；
4. ESP 的两条路（查询→`preanswer`、分析→`dialog_voice_bridge`）都依赖上面两处，所以全端一致缺失。

## 4. 修复

| 文件 | 改动 |
|---|---|
| `service/first_check_context.py`（新增） | `build_first_check_context()`：读今日首检 → 渲染「面象/舌象/风险等级/结论/今日注意」；今日未做时回退最近一次并标注「今日尚未做」，**绝不返回“从来没做过”**；`_condense_summary()` 把四段式长文压成要点，避免整篇报告与重复标题进 prompt |
| `controller/voice_controller.py` | `_live_daily_context()` 在舌象之后注入首检 → **分析类问题随即可用** |
| `service/chat_preanswer_service.py` | 新增 `_FIRST_CHECK_PATTERNS` / `_FIRST_CHECK_ACTION_PATTERNS`；首检分支**前移到 `_SCORE_PATTERNS` 之前**，返回 `local_first_check`；动作类（做首检/开始首检/帮我做）仍交给 `voice_action` |
| 同上 + `service/xiaozhi_mcp.py` | `local_first_check` 加入「不写对话历史」名单（纯查记录） |

## 5. 验证

### 自动化（新增）

```powershell
python zhongyi-agentic/backend/tests/test_esp_data_scope.py
# 55 passed, 0 failed
```

覆盖：首检问句识别（7 种问法）、动作类不误拦截、分支顺序（首检必须在评分之前）、
只保留一个首检分支、`local_first_check` 不入历史、`_live_daily_context` 数据面清单、
渲染无原始 JSON/None、今日未做回退最近一次。

### 生产实测（容器内，只读）

```powershell
python _scratch/prod_py.py _scratch/backend_fix/verify_first_check_prod.py zhongyi-backend
# 18 passed, 0 failed
```

真实返回（生产库有 12-11 / 12-09 两条首检，今日尚未做）：

```
Q: 我今天的首检怎么样
type=local_first_check
A: 【最近一次首检（今日尚未做）（2026-12-11）】
   - 风险等级：需关注
   - 结论：睡眠：昨晚整夜睡眠还没有完整记录；最近血压 107/78 mmHg（按医嘱继续晨起测压）；
           最近心率 60 次/分；舌象：舌质淡红、苔色白、苔质薄、舌形瘦薄
```

动作类「我要做首检」正确**不被**查询分支拦截（仍走首检引导流程）。

## 6. 给用户的确认清单

ESP 现在可以问到以下内容（查询类秒回、分析类会作为依据引用）：

- ✅ 今日首检 / 最近一次首检（面象、舌象、风险等级、今天的注意事项）
- ✅ 舌象记录
- ✅ 体检/检查/化验异常项与趋势
- ✅ 每日健康档案
- ✅ 今日三餐/活动/不适/睡眠感受/心情（实时上下文）
- ✅ 穿戴指标（心率/血氧/HRV/压力/睡眠/步数，血压走个人校准）
- ✅ 康养知识库 + 个人知识库
- ✅ 个人档案（用药/过敏/既往史/体质）
- ✅ 提醒与待办、外出定位

## 7. 未做

- 首检照片本身（媒体文件）不进 prompt，只给“有/没有”与文字结论；
- 家庭其他成员的横向对比不在单人问询上下文（走家庭分析链路）；
- ESP 真机声学复测（需真人对着设备问「我今天的首检怎么样」）——后端已验证到文本层，
  设备端属于播放层，未在本轮做声学验收。

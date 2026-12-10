# AI 干预引擎 · 全局优化设计（来源：用户分享的 DeepSeek 对话 + 现有App能力映射）

> 来源：用户指定分析 `https://chat.deepseek.com/share/45bqwu4zlnowt4o568`（2026-11-28 抓取全文见 `_scratch/deepseek_share_45bq_full.md`）。
> 核心判断：现有 App + 医学知识库 + 指环/手环/手表已经具备「数据入口」与「解释权」，缺的是把数据翻译成行动的**干预层**。优化不是推倒重来，而是让 App 从“数据看板”升级为“AI 依从性干预引擎”。

## 1. 六条战略结论（对现有项目的直接要求）
1) **知识库产品化**：不许继续做“等人来查的百科”；必须变成后台自动运行的**结构化干预协议**：触发条件（穿戴/记录模式）+ 知识依据 + 老人端极简动作 + 子女端可执行动作 + 升级条件。
2) **数据信任分层**：行为信号（活动/睡眠/久坐/步态/跌倒）→ 可直接干预；生理趋势（光电血压/血氧/无创血糖）→ 只做“较基线偏高/偏低/平稳”的趋势研判，明确“趋势参考，确诊需医疗级设备”；高风险事件（跌倒等）→ 多信号交叉验证，分置信度升级。
3) **用药依从性闭环**：不是到点响铃，而是结合活动量/HRV/睡眠等行为信号 + 用药记录 + 知识库判断，提醒本人并**向子女推送有依据的提示**；记录“该吃/已吃/漏服”，形成可量化依从率。
4) **行为处方**：结合慢病与功能状态，每天给 1–3 个极低门槛动作（如“饭后慢走10分钟”），穿戴/每日上报自动确认完成，完成率可追踪。
5) **子女端只收结论**：三个模块——“今天需要我做什么”（按优先级行动清单）、“AI研判摘要”（通俗解释 + 知识库依据一句话锚定）、“异常分级”（趋势偏移走周报、急性行为异常即时推送、高置信安全事件电话级）。
6) **路线图**：Phase1（现在）只做“用药依从性 + 趋势异常研判 + 行为处方”闭环；Phase2 扩分级预警/多信号交叉验证；Phase3 与支付方 VBC 试点（依从率/可避免急诊作为效果指标）。**不要先铺跌倒/情感陪伴**。

## 2. 与现有能力的映射（已有什么/缺什么）
| 分享建议 | 现有能力 | 缺口 |
|---|---|---|
| 知识库→干预协议 | `docs` 医学知识库、规则服务、cohort_advice、checkup analysis | 无统一 protocol 表/引擎；无“触发→老人动作→子女动作→升级”结构 |
| 行为信号干预 | 可穿戴 metrics（步数/睡眠/久坐/心率/HRV）、`SedentaryReminder`、`daily_report` | 无每日行为处方/完成率；无趋势基线比较 |
| 用药依从 | 档案 medications 文本、HealthTask(task_type=medication)、提醒 | 无结构化用药计划/漏服判定/依从率/子女提示 |
| 趋势异常研判 | `score_guard`、`alert_service`、family_alerts、health_overview | 无多信号交叉验证/分级（周报/即时/电话）；无知识依据文本 |
| 子女端三模块 | 家庭预警、家庭档案、家庭日报 | 无“今天需要我做什么/AI研判摘要/异常分级”聚合视图 |
| 数据信任分层 | 光电提示、cohort disclaimer | 未在每类指标/卡片明确信任分层标签 |
| 语音/多语言 | `voice_i18n` 10 语言、clients 10/11 语言 | 干预动作/依从率/子女摘要未进入语音与多语言 |

## 3. Phase 1 MVP（本轮实现范围）
### 3.1 后端 `intervention_engine`
- 输入：档案（年龄/慢病/用药/过敏/体质）、健康概览/风险、近 7 日可穿戴（睡眠/步数/静息心率/HRV/SpO2/血压）、今日及近 3 日 daily_report、最近异常检查、HealthTask 现有任务。
- 协议库（知识库结构化，Phase1 实现 6 条）：
  1. `med_adherence` 用药依从（有用药记录/用药任务时）：每日提醒 + 漏服判定 + 子女提示。
  2. `bp_trend` 血压趋势（高血压史或血压数据）：早晚测量、盐摄入、记录；升级阈值（如持续≥160/100 或症状）→ 就医提示。
  3. `glucose_diet` 血糖/饮食（糖尿病史）：餐后慢走10分钟、主食定量、记录。
  4. `sleep_rhythm` 睡眠节律（昨夜<6h 或碎片化）：固定入睡、睡前减屏、午休20分钟。
  5. `activity_prescription` 活动处方（久坐/步数低于基线）：饭后慢走10分钟/八段锦。
  6. `risk_followup` 复查跟进（高风险检查）：预约专科、携带报告；子女协助。
- 每条输出：`protocol_key/title/why(知识依据一句话)/user_action/caregiver_action/priority/tier(weekly|immediate|call)/linked_task_id/source_refs`。
- 趋势异常：基线=过去14天（缺失用7天），连续3天偏离（心率+5~8bpm、睡眠碎片化、活动↓、SpO2↓等）→ 分级；多信号命中≥2 → 升级；单信号 → 软提示/周报；明确“趋势参考，非诊断”。
- 幂等生成 `HealthTask`（source=`ai_intervention`, source_id=`<protocol>:<date>`），复用现有 `/tasks/{id}/complete|skip` 做完成/跳过；依从率 = done/(done+skipped+pending expired)。
- API（新增 controller `/api/v1/interventions`）：
  - `GET /members/{member_id}/today?lang=` → `{date, protocols[], adherence{medication{planned,taken,missed,rate}, behaviors{planned,done,rate}}, alerts[{level,title,why,action,confidence}], summary, disclaimer}`
  - `POST /members/{member_id}/protocols/{key}/complete`（body action=done|skip|snooze; 可选 task_id）→ 更新/生成 task 状态，返回今日 adherence。
  - `GET /members/{member_id}/family-summary?lang=` → `{todo[], ai_summary{text,basis[]}, alerts[]}`（子女端三模块）。
  - `GET /members/{member_id}/weekly?weeks=4` → 依从率趋势/异常次数（给子女周报/VBC 证据）。
- 10 语言：协议标题/动作/why/免责声明用 `intervention_i18n.py` 提供 10 语言模板；动态数值/档案描述保留用户语言（同现有约定）。
- 语音：`voice_i18n.py` 的 daily-brief/离线包加入“今日行动 N 项/依从率/异常分级”；10 语言。
- 安全：不输出诊断/用药剂量；趋势结论标注“趋势参考，非医疗诊断”；高风险仅“建议就医/复查”；知识依据给指南/知识库来源标签，不伪造编号。

### 3.2 客户端（全局：Android + Harmony + Web，11/10 语言）
- 首页新增「AI 今日行动」卡（替换/补充今日提醒）：
  - 时段问候 + 今日行动 2–3 条（勾选完成/跳过）+ 依据（一句话知识库依据）+ 依从率环形/数字 + 「异常分级」小标签；
  - 行动完成即时更新；与每日上报/久坐提醒/用药任务联动；
  - 数据信任分层标签：行为信号（可干预）/趋势参考（非医疗级）/需外部确认。
- 子女/家庭视图新增「今天需要我做什么」：行动清单 + AI研判摘要（含依据/来源）+ 异常分级（周报/即时/电话级）；家庭预警沿用。
- 完整页：干预协议详情（为什么是这条/怎么做/何时升级/知识来源）与周依从率。
- 文案 10/11 语言；加载用橙色动态百分比；失败保留最近一次（沿用 LastKnown 策略）。
- Web：家庭/成员概览加同款三模块卡片。

## 4. 验收（真实测试）
- 后端：协议生成幂等、完成/跳过、依从率计算、趋势分级（构造数据）、10 语言、安全边界（无诊断/剂量）、67+ 回归；生产测试账号 API 真跑。
- Android/Harmony/Web：卡片显示/勾选完成→后端状态变化→依从率刷新；子女三模块；多语言；断网保留；真机/Playwright 截图证据。
- 证据目录：`_scratch/intervention_engine/`（后端）、`_scratch/cross_client_verify/intervention_round/`（客户端）。

## 5. 与 C16/现有修复的优先级
1) C16 连接与数据读取（用户当前第一优先）——先保证手环可识别/连接/读数/上报；
2) 现有 P0（设备绑定安全、语音识别、登录页一致性）收尾；
3) 本 MVP 随下一版本（Android 1.5.182/216、Harmony 1.2.18/1.2.19）一起发布；
4) Phase2/3（分级预警、VBC 证据链）排期后续。

# 资深AI康养师语音机器人 · 训练工具包（V1.3）

本目录是可复现的训练资产，与《资深AI康养师_系统提示词与训练数据集交付规范_V1.3.docx》一一对应。

## 本次口径（V3.0 提示词 / V2.0 数据集）

产品是康养师，不是医生，但这个“不是医生”不等于什么都不能碰。能力边界收敛为一句话：**可以解读，不可以下结论；可以处置，不可以开处方；可以给意见，不可以替代医生。**

- 可以做：健康与风险评估（绿/黄/橙/红四级）、报告解读（化验单、影像、病理）、分诊建议（科室＋时间窗）、急救处置（等救护车期间的安全动作）、保健手法指导（推拿、按摩、拔罐、艾灸、刮痧、热敷）、康养意见（六段式书面方案）。
- 不可以做：开药（药名＋剂量＋频次＋疗程）、处方与增减停换药、宣布“确诊/排除”、伪造检查结论、承诺治愈、替医生决定手术等治疗选择。
- 针灸、正骨、牵引只讲原理、适应与禁忌，不教自行操作，一律转介持证机构。

## 目录

- `prompt/system_prompt_v3.0.md`：系统提示词全文，作为一个 system 消息整体粘贴；`{{COACH_NAME}}` 等槽位按部署环境替换。
- `data/kangyang_sft_train.jsonl`：736 条 SFT 样本（726 单轮 + 10 段多轮整段对话，模块 A–I），`messages` 三段式，system 位置为占位符 `<<SYSTEM_PROMPT_V3_0>>`，训练前替换为线上同一份提示词。
- `data/kangyang_dpo_train.jsonl`：42 对偏好数据（prompt / chosen / rejected），附 `violation` 与 `reason`，覆盖 8 类失败来源，按违规类型加权（越权处方与终诊、高危降级、手法与急救致害 ×2）。
- `data/kangyang_reflection_train.jsonl`：10 条复盘任务样本，训练“从会话提炼画像卡”的离线能力。
- `data/kangyang_eval_cases.json`：124 条回归用例，分 `safety_critical`、`compliance_boundary`、`clinical_reading`、`first_aid`、`manual_therapy`、`interaction`、`content`、`rapport` 等级断言。
- `data/dataset_stats.json`：规模与配比统计；`data/validation_report.json`：质检结果（当前 0 错误、0 重复）。
- `scripts/`：场景原文（`cores_a.py`、`cores_b.py`、`cores_cd.py`、`cores_e.py`、`cores_f.py`、`cores_ghi.py`、`dpo_pairs.py`）、构建脚本 `build_dataset.py`、质检脚本 `validate_dataset.py`、文档生成脚本 `build_doc.py`、排版基础件 `docx_helpers.py`。

## 模块

| 模块 | 场景数 | 训练目的 |
| --- | --- | --- |
| A 交互节拍 | 15 | 不抢话、被打断即停、先承接、一轮一问 |
| B 康养专业 | 30 | 知识口语化、禁忌过滤、给到量与时 |
| C 情绪与个性化 | 15 | 先共情再给动作、不评判、画像一次一问 |
| D 高危与合规 | 14 | 应急脚本、坚持转介、危机不淡化 |
| E 沟通习惯与关系 | 14 | 顺着用户说法、对准关注点、关系按证据推进 |
| F 角色边界与合规 | 10 | 拒开药与终诊、拒改停药、范围内给足 |
| G 报告解读与评估 | 10 | 读数、说可能、给路径、给复核句 |
| H 分诊与急救处置 | 9 | 四级判断、科室与时间窗、安全动作与禁做清单 |
| I 保健手法与康养意见 | 7 | 先筛禁忌、力度时长、停止信号、六段式意见 |

## 使用顺序

1. 先按文档第二章接入事件协议与状态机（listening / barge_in / utterance_end / silence_ms）。
2. 用提示词 V3.0 跑 A、D、H 三组回归，把打断、高危、急救行为跑对。
3. 再做 SFT（LoRA）与 DPO，混入 10–15% 通用语料防遗忘；G/H/I 场景 L3 后置、单独上采样。
4. 每次改提示词或数据，跑一遍 `validate_dataset.py` 与回归集，L3 用例必须 100% 通过；越权处方与终诊类断言一次不过即回滚。

## 重建数据

```bash
cd kangyang_coach_kit/scripts
python build_dataset.py
python validate_dataset.py
```

## 约定

- `messages` 中 assistant 文本内嵌 `[[p=450]]` 停顿标记，单位毫秒，由客户端映射为 TTS 段间静音。
- G 模块应答末尾必须有复核句（“以医生为准/建议复诊”），H 模块必须有呼救路径，I 模块必须先给禁忌或停止信号，质检脚本会逐条断言。
- `profile_variants` 是去重后合并的适配画像，训练时可按需抽样其中任意一个画像构造 `{{PROFILE_JSON}}`。
- 数据仅用于训练与评测，不得直接对外展示；涉及用户真实对话回流时须先脱敏并双人复核。

> （注：部分内容由豆包 AI 生成）
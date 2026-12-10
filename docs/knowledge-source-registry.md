# 外部知识源准入清单与内置决策（2026-11-30）

## 结论

**GitHub 仓库可以借鉴架构，但不能直接当医学知识库内置。**

本文件只批准**来源、许可证、版本、审核状态都清楚**的资料进入候选知识库；未经本清单登记的第三方仓库、示例数据、LoRA 权重不得进入生产 Qdrant。

## 一、五个 GitHub 项目逐项判定

| 项目 | 许可证（实测） | 代码可借鉴 | 数据/知识库可内置 | 判定 |
|---|---|---|---|---|
| [HearthScribe](https://github.com/ZhijunLStudio/HearthScribe) | Apache-2.0 | 事件记忆/知识图谱/日报架构 | 否：没有通用医学知识库，只有摄像头事件记忆；人脸/视频涉及隐私 | **架构参考，不内置** |
| [rag-health-assistant](https://github.com/alln-hank/rag-health-assistant) | MIT | 混合检索、重排序、知识库上传流程 | 否：仅示例养生文，无指南来源/版本/证据等级 | **代码模式参考，示例数据不内置** |
| [LeLing-Health-Advisor](https://github.com/zhao11122223/LeLing-Health-Advisor) | GitHub API 404，无法核实 | 否 | 否 | **不引用** |
| [LLM-RAG-Longevity-Coach](https://github.com/tylerburleigh/LLM-RAG-Longevity-Coach) | Unlicense | BM25+FAISS、知识库编辑 | 否：示例含基因/补剂剂量（如烟酸 500mg），违反本产品不给剂量边界 | **架构参考，示例数据禁止入库** |
| [qwen3-8b-eldercare-lora](https://huggingface.co/chenhaodev/qwen3-8b-eldercare-lora) | Apache-2.0（模型卡） | 仅研究参考 | 否：只发 LoRA 权重，训练书籍版权归原作者，无训练数据；8B 不适合手机/无 GPU 服务器 | **不内置** |

补充：qwen3 LoRA 的 GitHub 同名仓库 404，只有 Hugging Face 模型卡；模型卡明确写“训练数据来源版权归原作者”。

## 二、已批准进入候选池的来源

### 1. CDC（美国疾控中心）· 老年人跌倒预防/身体活动

- 来源：
  - [About Older Adult Fall Prevention](https://www.cdc.gov/falls/about/index.html)
  - [Preventing Falls and Hip Fractures](https://www.cdc.gov/falls/prevention/index.html)
  - [Older Adult Activity: An Overview](https://www.cdc.gov/physical-activity-basics/guidelines/older-adults.html)
- 许可：CDC 网站大部分内容为**美国政府公共领域**，可免费使用；要求不得改变实质性内容、不得暗示 CDC 背书、说明材料可在 CDC 官网免费获取。许可说明：[Using CDC.gov](https://www.cdc.gov/other/agencymaterials.html)
- 风险等级：**低**（一般生活方式/防跌倒）
- 使用方式：短中文摘要 + 原文链接；不复制图片/Logo；不写入剂量/诊断。
- 状态：**已接入后端语音知识直答（2026-11-30，生产已部署）**

### 2. NIA（美国国家老龄研究所）· 健康老龄化（候选，未用于本轮）

- 许可：NIA 出版物为公共领域，无需许可；建议注明“National Institute on Aging, National Institutes of Health”。来源：[NIA Media FAQ](https://www.nia.nih.gov/newsroom/media-frequently-asked-questions#data)
- 风险等级：低
- 状态：**候选**；官网有反爬验证，本轮未抓取原文，不写入卡片，避免凭记忆编造。

### 3. NHS（英国 NHS 网站）· 条件候选

- 许可：NHS 网站内容通常按 **Open Government Licence v3.0** 开放，允许商用；但**翻译属于改编**，改编后不得把内容归因给 NHS，须写“Contains public sector information licensed under the Open Government Licence v3.0”，且改编可能影响临床审核。来源：[NHS Terms](https://www.nhs.uk/our-policies/terms-and-conditions/)
- 状态：**暂不进入种子池**，需法务确认翻译/改编条款后再启用。

### 明确排除

- WHO 出版物：CC BY-NC-SA 3.0 IGO，**禁止商业用途**，本产品商用，排除。来源：[WHO 版权政策](https://www.who.int/zh/about/policies/publishing-policies/copyright)
- 无许可证/404/只发模型权重无数据来源的仓库。

## 三、准入卡字段（缺一不可）

```json
{
  "id": "kb_cdc_falls_001",
  "title_zh": "跌倒可以预防",
  "content_zh": "……",
  "query_examples": ["年纪大了容易跌倒怎么办", "怎么预防老人摔倒"],
  "source_name": "CDC",
  "source_url": "https://www.cdc.gov/falls/prevention/index.html",
  "license": "public-domain-cdc",
  "license_url": "https://www.cdc.gov/other/agencymaterials.html",
  "published_or_updated": "2026-01-27",
  "retrieved_at": "2026-11-30",
  "language": "zh-CN",
  "risk_level": "low",
  "review_status": "candidate",
  "forbidden_claims": ["诊断", "处方", "剂量", "停药"],
  "attribution_zh": "来源：CDC，公共领域；中文为康养摘要，具体以原文和专业医生意见为准。"
}
```

## 四、本轮小规模种子验证

已创建：

```text
_scratch/kb_source_review/cards_cdc.json
_scratch/kb_source_review/validate_seed.py
_scratch/kb_source_review/report.md
```

验证内容：

- 字段完整性
- 许可证白名单
- 禁止词（诊断/处方/剂量/停药/治愈等）
- 来源 URL/更新日期
- 用 query_examples 做简单字符二元组检索，检查 top1 命中
- **不写入生产 Qdrant**，不部署，不发布

验证结果见 `report.md`。

## 五、生产接入结果（2026-11-30 17:32）

- 新增 `zhongyi-agentic/backend/app/src/knowledge/wellness_cdc.json`（20 张卡：跌倒/身体活动/睡眠，中英双语）
- 新增 `service/wellness_knowledge.py`：按触发词匹配、只对中文直答；非中文回退 AI，避免中文泄漏
- 实时语音 `/voice/realtime` 在命令/AI 前优先返回 CDC 卡，带来源/更新时间/非诊断边界
- companion 系统提示词注入匹配到的康养卡作为知识上下文
- 生产验证：
  ```text
  问：怎么预防老人摔倒？
  答：跌倒不是年纪大了就一定会发生……来源：CDC（美国政府公共领域，中文为康养摘要），更新：2026-01-27。以上是康养科普，不替代医生面诊……
  ```
- 部署期间曾因本地新模块未同步导致 502，已回滚并补齐 `user_text_i18n.py`、`voice_prompt_v3.py` 后恢复；最终 `/health` 200、backend healthy。

## 六、下一步

1. 本清单经用户确认后，再把 CDC 种子卡导入后端 Qdrant（需实现 ingest 脚本和来源字段）。
2. 每条卡片保留 source/license/version/citation；回答必须带来源与“非诊断”边界。
3. Web/Harmony/Android 统一展示来源；10 语言只翻译摘要，不翻译来源名称。
4. 每 90 天复核来源更新；过期来源自动降权/下线。
5. 不把 GitHub 示例数据、LoRA 权重、无许可证仓库写入知识库。

# 康养知识库来源与许可登记（2026-12-05）

只登记**当前/计划使用**的来源；实际入库以 `knowledge_staging.license` 与 URL 为准。  
风险级别：A=可直接用；B=需人工审核；C=只存标题/摘要/链接。

| 来源 | 用途 | 许可/边界 | 风险 | 当前状态 |
|---|---|---|---|---|
| openFDA Drug Labels | 西药说明书 | public domain | A | 已用，3,196 条（2026-12-06 +12） |
| MedlinePlus | 患者教育/护理/急症 | 多数 public domain；部分 A.D.A.M. 等内容有版权，只做摘要+链接 | B | 已用，nursing 19 + emergency 20 + medication 10（2026-12-06） |
| WHO Fact Sheets / IRIS | 公共卫生/指南 | CC BY-NC-SA 3.0 IGO；商用需确认，只做摘要+链接 | B | 已有 241 条 |
| PubMed E-utilities | 文献摘要/病例 | NLM 元数据+摘要，需署名；不存全文 | B | 已有 580+154 条 |
| ClinicalTrials.gov | 临床试验 | public domain | B | 已有 92 条 |
| MedlinePlus What's New | 健康新闻 | public domain | B | 已有 9 条 |
| 国家中医药管理局 NATCM | 政策 | 政府网站版权归原站；只标题/链接 | C | 已有策略，不全文入库 |
| 中国居民膳食指南/国家卫健委 | 膳食/指南 | 版权归原机构；只公开摘要/链接 | C | 待建 |
| 民族医药公开标准 | 苗/彝/藏/蒙/维/壮 | 仅公开标准/授权资料；口传偏方不作证据 | C | 待建 |
| 开放护理教材（CC 许可） | 护理操作/照护 | 必须逐本核对 CC 许可与版本 | B | 待建 |
| `jobkoko/tcm-database` | 中医古籍原文 | 仓库无 LICENSE；原文公版，整理来源需复核；只收原文，不收现代校注/翻译 | B | 已用 169 册；13 个现代/近代/含 URL 标题已停用 |

## 入库硬规则

- 每条必须有 `source/url/license/retrieved_at/dedup_hash`；
- 不存付费墙/未授权全文；B/C 只摘要+链接；
- 不伪造 DOI/指南编号/统计；
- 每条护理/急症必须有“何时就医/呼叫 120”；
- 不替代诊断/处方；专业复核前不得把高风险操作上线。

## 今日已上线来源

- `medlineplus-nursing`：19 条（低风险患者教育；2026-12-06 +9）
- `medlineplus-emergency`：20 条（急症红旗患者教育；2026-12-06 +15，需人工抽检）
- `medlineplus-medication-safety`：10 条（用药安全患者教育；2026-12-06 +5）
- `medlineplus-nutrition`：5 条（膳食营养患者教育）
- `medlineplus-mental`：3 条（睡眠心理患者教育）
- `medlineplus-exercise`：5 条（运动/康复患者教育）
- `medlineplus-family`：5 条（妇儿老年患者教育）
- `WHO-factsheet`：5 条（现代指南摘要；CC BY-NC-SA，摘要+链接）
- `medlineplus-clinical-reference`：8 行（检验参考区间；通用参考，需以实验室报告为准）
- `nccih-herb-safety`：5 条（中药/草药安全；公共领域摘要+链接）

## 2026-12-06 新增/更新

- `medlineplus-emergency`：20 条（新增过敏休克、晕厥、大出血、中毒、自伤风险、儿童高热惊厥、儿童呼吸困难、严重脱水、低血糖、酮症酸中毒、头部外伤、烧伤、中暑、急性腹痛、动物/蛇咬伤；来源 URL 逐条打开核对）；
- `medlineplus-nursing`：19 条（新增口腔护理、翻身/体位、吞咽困难喂食、家庭氧疗、造口、疼痛观察、哀伤支持、照护者喘息、发热居家观察）；
- `medlineplus-medication-safety`：10 条（新增降压药漏服、降糖药低血糖、他汀肌痛、中成药西药联用、药物过敏）；
- `minority-medicine-safety`：8 条（**新来源**；来源=中国政府网政策文件、国家中医药管理局公开答复、T/CEMA 045-2025 标准公开页、西藏自治区藏医院/内蒙古国际蒙医医院/新疆维吾尔自治区维吾尔医医院/贵州中医药大学第一附属医院官方公开信息；只做安全边界，不做疗效/处方；证据等级=政策/官方机构信息）；
- `openfda_drug_labels`：12 条自动入库（public domain，A 级；抽检 2/12 通过；英文标签，不作为中文用药安全基线）。

## 许可与边界补充（2026-12-06）

- 37/37 条策展来源 URL 在入库前实际打开核对（HTTP 200、标题匹配）；仍未取得 MedlinePlus 全文再分发许可，只存中文摘要+链接；
- 民族医药来源均为政府/官方医院公开信息，**不是临床试验/指南证据**；不写具体方药、剂量、疗效结论；
- 急症/护理/用药内容为患者教育，非个体化诊疗；急症红旗与高风险护理操作仍需临床/护理专业人员抽检。

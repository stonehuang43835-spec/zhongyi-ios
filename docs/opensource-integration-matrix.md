# 开源医学项目集成矩阵（灵动康养云）

> 目标：把用户列出的中医/西医开源项目"能内置的都内置、按需自动调用"，同时诚实标注哪些不能内置、为什么、以及替代路径。
> 判定原则：①许可是否允许闭源商用；②本机硬件（Intel Arc 集显，无 NVIDIA CUDA）能否跑；③是否与现有 FastAPI + LangGraph 架构匹配；④维护成本。
> 更新：2026-11-19（本工作区）

## 0. 本轮已内置的能力（可直接用）

| 能力 | 入口 | 说明 |
| --- | --- | --- |
| 中医知识库检索（PG） | `GET /api/v1/knowledge/herbs|prescriptions|classics|stats` | 614 本草 / 1855 方剂 / 5034 古籍条文，来自 LingYi 数据（许可风险见 §5） |
| 古籍向量检索（Qdrant） | `knowledge_service.search_classics_semantic` → knowledge 接口/对话 | 集合 `tcm_classics` 5034 点，bge-m3 1024 维，混合检索 |
| 十八反十九畏硬校验 | 对话 `safety_ok`/`safety_warnings`、`tcm_safety_engine` | 十八反 6 组 + 十九畏 12 组 + 111 别名 + 51 过敏原（源自 LingYi，Apache-2.0 引用） |
| 临床计算器 | `GET/POST /api/v1/clinical/calculators` | BMI/BSA/eGFR/CHA2DS2-VASc/HAS-BLED/CURB-65/qSOFA/Child-Pugh（自研确定性实现，无许可问题） |
| ICD-10 查询 | `GET /api/v1/clinical/icd10?q=` | 自建常见症状/病名映射（公版编码，无 SNOMED 授权问题） |
| FHIR R4 导出 | `GET /api/v1/interop/fhir/...` | Patient/Observation/Condition/Bundle/CapabilityStatement，可与 OpenEMR/OpenMRS/Medplum/HAPI FHIR 对接 |
| 医疗能力注册中心 | `GET /api/v1/capabilities` | 内置/外部能力统一发现、状态、健康摘要；外部适配器按 env 配置启用 |
| 舌象视觉 | `/api/v1/tongue/analyze`、`/tongue.html` | 当前为通用多模态 LLM + 中医提示词；CV 适配接口预留（见 §4） |

## 1. 中医 / 中西医应用与模型

| 项目 | 许可 | 内置方式 | 状态 | 说明 / 下一步 |
| --- | --- | --- | --- | --- |
| [gstaryu/LingYi 灵医](https://github.com/gstaryu/LingYi) | Apache-2.0 | **已内置（数据+规则+架构参考）** | ✅ 已用 | 本草/方剂/古籍数据已导入；十八反十九畏与过敏原规则已移植；可作为后续重构参考 |
| [TongueDiagnosis](https://github.com/TonguePicture-SKaRD/TongueDiagnosis) | AGPL-3.0 | 适配器 + 参考实现 | 🔶 待部署 | 舌象 CV（YOLOv5+SAM+ResNet50）需单独服务；因 AGPL 不直接并入闭源主仓，建议独立部署后由 `TONGUE_CV_URL` 调用（能力中心已登记） |
| [nihaixia-app](https://github.com/jangviktor-web/nihaixia-app) | 未声明 | 内容/交互参考 | 🔶 参考 | 六经辨证/经方知识可人工整理入库（不建议直接搬运代码/内容） |
| [JerryMazeyu/MCM](https://github.com/JerryMazeyu/MCM) | 无 | 外部模型适配 | 🔶 可选 | 多模态中医模型需 GPU；可作为外部 OpenAI 兼容服务接入（`LLAVA_MED_URL` 类适配器） |
| [releerr/Traditional_Chinese_Medicine_Agent](https://github.com/releerr/Traditional_Chinese_Medicine_Agent) | 未声明 | 参考 | 🔶 参考 | 问诊/望诊流程可对照，代码不并入 |
| [haowen6/herbmind](https://github.com/haowen6/herbmind) | 未声明 | 参考 | 🔶 参考 | 前端舌诊交互参考 |
| [tyang816/Awesome-TCM-LLM](https://github.com/tyang816/Awesome-TCM-LLM) | MIT | 索引（人工筛选） | ✅ 已用 | 用于挑选可导入数据/模型 |
| [ShenNong-TCM-LLM](https://github.com/michael-wzhu/ShenNong-TCM-LLM) | 无 | 数据/模型外部 | 🔶 可选 | 数据集许可不明，**不直接入生产**；可作研究参考 |
| [2020MEAI/TCMLLM](https://github.com/2020MEAI/TCMLLM) | 无 | 外部模型 | 🔶 可选 | 同上，需作者授权 |
| [Zlasejd/HuangDI](https://github.com/Zlasejd/HuangDI) | Apache-2.0 | 古籍问答（外部模型/数据） | 🔶 可选 | 古籍问答思路已由本地古籍库覆盖，无需再部署 |
| [llmkgqas-tcm](https://github.com/zhangheyi-1/llmkgqas-tcm) | 无 | 知识图谱数据（需授权） | 🔶 待评估 | 图谱数据结构可参考；数据许可不明，暂不导入 |
| [taohongjing](https://github.com/zhaoyanh/taohongjing) | 未声明 | KG/RAG 流水线参考 | 🔶 参考 | NER/关系抽取流程可借鉴，不并入 |
| [HuatuoGPT](https://github.com/FreedomIntelligence/HuatuoGPT) | Apache-2.0 | 外部 LLM 适配器 | 🔶 可选 | 权重需 GPU/大内存；建议独立推理服务，以 OpenAI 兼容协议接入（`HUATUOGPT_BASE_URL`） |

## 2. 西医 / 通用医疗系统

| 项目 | 许可 | 内置方式 | 状态 | 说明 |
| --- | --- | --- | --- | --- |
| [openemr/openemr](https://github.com/openemr/openemr) | GPL-3.0 | **不内置**，FHIR 互操作 | 🔷 外部部署 | 完整诊所 EHR（PHP+MySQL），与 FastAPI 架构不匹配且 GPL 传染；用我们的 FHIR 导出与其对接 |
| [openmrs/openmrs-core](https://github.com/openmrs/openmrs-core) | MPL-2.0 | **不内置**，FHIR/API 对接 | 🔷 外部部署 | Java 平台+生态；同理通过 FHIR 交换数据 |
| Bahmni | 未声明 | **不内置** | 🔷 外部部署 | OpenMRS 的医院套件，需整套 Java/ERP 栈 |
| GNU Health | AGPL-3.0 | **不内置** | 🔷 外部部署 | AGPL+Tryton，独立部署 |
| [medplum/medplum](https://github.com/medplum/medplum) | Apache-2.0 | **FHIR 互操作**（推荐对接方） | 🔷 可选外部 | FHIR 原生开发平台，适合作为我方数据下游；`HAPI_FHIR_URL`/Medplum URL 可配 |
| [hapifhir/hapi-fhir](https://github.com/hapifhir/hapi-fhir) | Apache-2.0 | **可选 FHIR 服务端** | 🔷 可选外部 | 若要"本地 FHIR 存储"，单独跑 HAPI FHIR 容器，我方导出/写入 Bundle |
| [ohcnetwork/care](https://github.com/ohcnetwork/care) | MIT | 不内置 | 🔷 外部部署 | 医院/ICU 管理 |
| [fasten-onprem](https://github.com/fastenhealth/fasten-onprem) | 未核 | 不内置 | 🔷 外部部署 | 个人病历聚合 |
| Orthanc | GPL-3.0 | 不内置 | 🔷 外部部署 | DICOM 服务器，影像场景 |
| [OHIF/Viewers](https://github.com/OHIF/Viewers) | MIT | 不内置 | 🔷 外部部署 | DICOM 阅片器 |
| [MONAI](https://github.com/Project-MONAI/MONAI) | Apache-2.0 | 不内置（需 GPU/影像数据） | 🔷 外部训练/推理 | 影像 AI 框架，本机无 CUDA |
| [MedSAM](https://github.com/bowang-lab/MedSAM) | Apache-2.0 | 外部推理适配 | 🔷 外部服务 | 分割基础模型需权重+GPU，作为外部 API |
| [LLaVA-Med](https://github.com/microsoft/LLaVA-Med) | NOASSERTION | 外部推理适配 | 🔷 外部服务 | 多模态医疗模型，需 GPU |
| [meditron](https://github.com/epfLLM/meditron) | Apache-2.0 | 外部推理适配 | 🔷 外部服务 | Llama-2 医疗模型，需 GPU |

## 3. "按需自动调用"的实现方式

1. **能力注册中心**：`/api/v1/capabilities` 列出所有内置/外部能力与状态；agent/前端可按 id 查询。
2. **意图 → 能力路由**：现有 LangGraph 意图路由（tcm-herb/tcm-prescription/tcm-diagnose/tcm-wellness…）命中后调用对应能力；新增临床计算器可用"数值+指标"关键词触发（如 BMI、eGFR、CHA2DS2、CURB-65）。
3. **外部适配器约定**：统一 env（`HUATUOGPT_BASE_URL`、`TONGUE_CV_URL`、`LLAVA_MED_URL`、`HAPI_FHIR_URL`、`OPENMRS_URL`、`OPENEMR_URL`），未配置自动降级/显示 unconfigured，不影响主流程。
4. **降级策略**：向量检索失败→PG 关键词；LLM 失败→返回结构化知识；外部服务失败→内置规则/计算器兜底。

## 4. 舌象 CV 的落地路径（建议）

1. 独立部署 TongueDiagnosis（AGPL，单独进程/容器）→ 暴露 HTTP（如 `http://tongue-cv:8080/analyze`）。
2. 在 `backend/.env` 配 `TONGUE_CV_URL=...`，能力中心状态变为 enabled。
3. 舌象分析优先调用 CV 服务取舌色/苔质特征，再交给 LLM 组织证型提示（当前 `tcm_image_analyzer.py` 已有 LLM 路径，可加 CV 前置）。
4. 如不愿引入 AGPL：用 MedSAM（Apache-2.0）做舌体分割 + 自训 ResNet 分类（需数据与 GPU，成本高）。

## 5. 许可与数据风险（商用前必读）

- 本草/方剂数据上游 `jobkoko/tcm-database` **无许可证**，且含 2015 版《中国药典》内容（有版权）→ **不可直接商用**，需替换为授权数据或由持证中医师重写复核。
- 古籍原文公版，但 ctext.org 等整理/标点成果有 ToS/汇编权风险；当前用的是 LingYi 清洗版，建议注明来源。
- 十八反十九畏/过敏原规则属中医公知规则，规则代码来自 LingYi（Apache-2.0），已保留 NOTICE。
- OpenEMR(GPL-3.0)/GNU Health(AGPL-3.0)/Orthanc(GPL-3.0)/TongueDiagnosis(AGPL-3.0) 有传染性，**不要链接进闭源主程序**，只能进程外调用。
- Neo4j Community(GPLv3)、Redis 7(RSALv2/SSPL) 已在用，商用分发需评估/替换。

## 6. 结论

- **能内置的都内置了**：知识检索、向量 RAG、安全规则、临床计算器、ICD-10、FHIR 导出、能力注册中心。
- **大模型/重系统不 vendoring**：受硬件（无 NVIDIA）、许可（AGPL/GPL）、架构（Java/PHP 整套系统）限制，改为"外部适配器 + 标准协议（FHIR/OpenAI 兼容）"，按需配置即用。
- **下一步优先级**：① 舌象 CV 独立服务（TongueDiagnosis）；② HAPI FHIR/Medplum 任选其一做互操作联调；③ 替换高风险数据源；④ 评测集。

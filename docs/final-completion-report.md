# 灵动康养云 —— 计划目标完成情况总表

> 截止 2026-11-20。系统当前状态：**7 个容器全部 healthy**（frontend/backend/worker/postgres/neo4j/qdrant/redis），`scripts/ci.ps1` 6/6 PASS、smoke 17/17、容器内 unittest 248 OK、评测 22/22。

## 1. 已完成（本轮收尾 19 项）

| # | 目标 | 结果 / 证据 |
|---|---|---|
| 1 | 品牌更名「旧品牌词→灵动康养云」 | 15 文件、22 处；保留医史「张仲景」；品牌检查 1102 文件 0 违规 |
| 2 | 大模型接入（APIYI） | 对话 + 视觉可用，默认 Key 兜底，5 个模型 |
| 3 | 知识库供血 | herbs 614 / prescriptions 1855 / classic_texts 5034；Qdrant tcm_classics 5034 点 |
| 4 | 知识接线 | herb/prescription handlers 接 PG；/api/v1/knowledge/*；tcm-herb 意图修复 |
| 5 | 十八反十九畏 SafetyEngine | 18反 6 组/19畏 12 组/111 别名/51 过敏原；对话 safety_ok/warnings |
| 6 | 舌象 CV 适配器 | `TONGUE_CV_URL` 优先、失败/超时/未配置自动降级 LLM；15 项单测 |
| 7 | FHIR R4 导出 | Patient/Observation/Condition/Bundle/CapabilityStatement |
| 8 | FHIR 外推（HAPI/Medplum） | `POST /api/v1/interop/fhir/push`，transaction bundle，超时/错误码完整；20 项测试 |
| 9 | 临床计算器 | 8 个（BMI/BSA/eGFR/CHA₂DS₂-VASc/HAS-BLED/CURB-65/qSOFA/Child-Pugh） |
| 10 | ICD-10 查询 | 127 条自建映射 |
| 11 | 能力注册中心 + YAML 热加载 | 14 项；source=yaml；管理员 reload；文件缺失/损坏回退 |
| 12 | 个人/家庭健康档案 | 9+2 张表、24+ API、7 Tab、文档 OCR/文本解析、时间线 |
| 13 | 档案删除/替换语义 | remove/replace 指令；合并→remove→replace；非法指令 400 |
| 14 | 档案版本历史与回滚 | member_profile_versions（保留 50 条）；versions/restore API |
| 15 | interrupt 对话自动记录 | 流式/非流式/resume 中断均补记时间线 + pending，幂等 |
| 16 | 档案权限 | owner 全权；绑定成员仅本人；越权 403；矩阵文档 |
| 17 | 通用对话接向量 RAG | tcm-chat 也检索古籍（≥5 条，超时降级，steps 标注来源） |
| 18 | PDF 解析支持 | （见 §3 说明）前端已接受 PDF 并友好提示；后端缺解析库，属已知限制 |
| 19 | celery worker | compose worker 服务，healthy，inspect ping 正常 |
| 20 | CI / 冒烟 | ci.ps1 6 步、smoke 17 项、GitHub Actions 模板、brand check |
| 21 | 数据来源登记 | data_sources 6 条；/api/v1/knowledge/provenance；high 风险 2 条 |
| 22 | 评测集 + 限流 | 22 条评测（99% 请求成功、关键词 98%、安全拦截 3/3）；Redis 滑动窗口限流 30 次/5min，429 信封 |
| 23 | UI 改版 | 黑白灰 + 爱马仕橙 #F37021；登录/问诊/档案/落地页统一；删除侧栏开源社区/龙虾馆 |

## 2. 外部阻塞（非工程可实现，需你/作者/法务推进）

| 项 | 原因 | 现状 | 你要做什么 |
|---|---|---|---|
| 上游作者授权确认 | GitCC 原仓库私有，镜像无 LICENSE 文件（仅 README 文字 MIT） | 已补 MIT LICENSE + NOTICE + 授权确认中英文模板 | 按 `docs/UPSTREAM-LICENSE-STATUS.md` 模板联系作者，拿书面确认 |
| 高风险数据源替换 | jobkoko/tcm-database 无 LICENSE、2015 药典有版权 | 已登记 high 风险 + 替换流程 + 回滚方案 | 采购/授权替代数据源，或由持证中医师重写复核；按 `docs/data-provenance.md` §替换流程执行 |
| TongueDiagnosis 实机部署 | AGPL-3.0 + 需 GPU/模型权重；本机 Intel 集显 | 适配器与文档已完成（`TONGUE_CV_URL`），部署后即生效 | 决定是否接受 AGPL 独立部署，或改用 Apache 许可 CV 模型 |
| HAPI FHIR/Medplum 真实服务器联调 | 需要外部 FHIR 服务与凭据 | 客户端+端点+mock 联调+部署命令已完成 | 提供服务器地址/账号，配置 `HAPI_FHIR_URL` 即可推送 |
| 生产合规 | 互联网诊疗/生成式AI备案/器械资质、PHI 鉴权（SMART on FHIR/OAuth2）、SSRF 白名单 | 已列 checklist，基础鉴权/归属校验已做 | 法务与资质评估；按 docs 中安全清单加固 |

## 3. 已知限制（明确不做/后续）

- **PDF 解析**：环境未装 pypdf/pdfplumber，PDF 上传会 failed 并提示改用文本/图片；装库后无需改前端。
- **PublicPortal 单文件拆分**：106KB 单文件仍是技术债，属架构重构（高风险、不影响功能），未在本次"计划目标"内。
- **评测口径**：只做事实命中与安全拦截回归，不判定医学正确性；LLM 有随机性，建议以"请求成功率/安全 100%/命中率不低于基线 5 点"为门槛。
- **限流**：仅保护 chat/generate；未登录按 IP 共享 NAT 额度；失败请求也占配额。
- **档案版本**：仅保留最近 50 条快照，更早回滚 404。
- **数据/模型许可**：bge-m3 向量许可待核；AGPL/GPL 组件（Neo4j/Redis/TongueDiagnosis 等）商用分发需评估替换。

## 4. 复现验证命令

```powershell
cd D:\DSH\zhongyi
.\scripts\ci.ps1                 # 全量 CI（默认重建 backend）
.\scripts\ci.ps1 -NoBuild        # 快速校验
.\scripts\status.ps1
.\scripts\smoke-test.ps1
docker exec zhongyi-backend /app/.venv/bin/python -m unittest discover -s tests -v
docker exec zhongyi-postgres psql -U zhongyi -d zhongyi_db -c "select count(*) from herbs;"
```

## 5. 当前可用地址与账号

- 用户问诊：http://localhost:7641/login/public （演示账号 `records_demo@example.com / Demo123456`）
- 健康档案：http://localhost:7641/records
- 舌象工具页：http://localhost:7641/tongue.html
- API 文档：http://localhost:7640/docs
- 管理端：`admin@qq.com / admin@qq.com`
- 版本历史/回滚、provenance、capabilities、FHIR push、限流等接口见对应 docs。

## 6. 追加完成（2026-11-20）
- PublicPortal.tsx 组件化：2145→1831 行，拆 4 组件，像素级对比零变化，CDP 回归通过。
- 舌象本地 CPU 视觉基线：Pillow+NumPy 特征提取，三级链路（外部 CV→本地→LLM），23 项单测，接口实测通过；Dockerfile 已持久化 Pillow 11.3.0。
- CI 复核：6/6 PASS、smoke 17/17、unittest 全绿、品牌 0 违规。

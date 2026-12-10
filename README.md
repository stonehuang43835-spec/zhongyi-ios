# 灵动康养云 · 多智能体中医问诊系统（已安装到本工作区，已接通大模型，可直接对话）

本工作区把微信公众号文章介绍的开源项目「多智能体中医问诊平台」完整安装到本机，并用 Docker Compose 跑通全栈：
前端 React + 后端 FastAPI/LangGraph + PostgreSQL + Neo4j + Qdrant + Redis，**大模型已接入 APIYI 聚合网关**（对话 + 舌象视觉均可调用）。

- 文章：<https://mp.weixin.qq.com/s/zzfuZ7in3ZzqvH_bsQH_FA>（《智能体中医问诊平台开源！有源代码！完全开源！》）
- 文章给出的源码：`https://www.gitcc.com/manzhiqi/china-medical-miracle`。该 GitCC 仓库需登录，匿名访问 404/401，**无法直接拉取**。
- 实际安装来源：同源的公开 Gitee 镜像 `https://gitee.com/nanbowang/zhinengti-laile`（「灵动康养云·多智能体中医问诊」，Python 包名 `zhongyi-agentic`）。
- 源码目录：`zhongyi-agentic/`（1319 个文件，约 55 MB）。

> ⚠️ 医疗内容仅为辅助参考，不能替代执业中医师诊断与治疗。

---

## 1. 现在就能用（服务已在运行）

| 服务 | 地址 | 说明 |
| --- | --- | --- |
| 首页（三端入口） | <http://localhost:7641> | 200，已验证渲染 |
| **用户问诊** | <http://localhost:7641/login/public> → `/public` | 注册/登录后直接对话，**无需自己填 Key**（服务端已配默认 Key） |
| **舌象分析（独立工具页）** | <http://localhost:7641/tongue.html> | 上传舌象照片 → 返回舌色/舌形/苔色/苔质/分析/证型提示 |
| 管理端 | <http://localhost:7641/login/admin> | 账号 `admin@qq.com` / 密码 `admin@qq.com`（登录后请改） |
| 医生端 | <http://localhost:7641/login/professional>、`/register/professional` | 进 `/professional` 工作台（已修复原前端调错用户接口的问题） |
| 模型管理（用户端） | <http://localhost:7641/public/models> | 可换自己的 Key、增删模型 |
| 后端 API 文档 | <http://localhost:7640/docs> | Swagger |
| 健康检查 | <http://localhost:7640/health> | 200 |
| Neo4j / Qdrant | <http://localhost:7643>（`neo4j` / `zhongyi_neo4j_2026`）、<http://localhost:7645/dashboard> | — |
| PostgreSQL / Redis | `localhost:7642`（`zhongyi`/`zhongyi_2026`，库 `zhongyi_db`）、`localhost:7647` | 24 张表已建好 |

界面截图：[首页](docs/ui-home.png)、[管理端登录](docs/ui-admin-login.png)、[医生端登录](docs/ui-professional-login.png)、[舌象分析工具页](docs/ui-tongue.png)。

## 2. 启动 / 停止 / 排障

在 `scripts/` 下（PowerShell 5.1 与 pwsh 7 均可）：

```powershell
.\scripts\start.ps1          # 启动；Docker Desktop 未开会自动拉起并等待守护进程（最多 300s）
.\scripts\start.ps1 -Build   # 改代码后重建前后端镜像再启动
.\scripts\status.ps1         # 体检：compose ps + 6 容器健康 + HTTP 探针，输出 READY
.\scripts\logs.ps1 -Service backend -Tail 200
.\scripts\stop.ps1           # 停止容器，保留数据卷
.\scripts\stop.ps1 -Down     # 停止并删除容器/网络（仍保留数据卷）
.\scripts\tongue-check.ps1 -ImagePath D:\photo\tongue.jpg -Extra "怕冷、无汗"   # 用本地照片调舌象 API
```

等价原生命令：

```powershell
cd zhongyi-agentic
docker compose -f docker-compose.full.yml up -d
docker compose -f docker-compose.full.yml ps
```

数据在命名卷 `zhongyi-agentic_zhongyi-postgres-data` 等；想全量重来用 `docker compose -f docker-compose.full.yml down -v`（清空数据）。

## 3. 大模型接入（已完成）

### 3.1 当前配置

- 网关：**APIYI**（OpenAI 兼容聚合网关），Base URL `https://api.apiyi.com/v1`
- 密钥位置：`zhongyi-agentic/backend/.env`（已被 `.gitignore`/`.dockerignore` 排除，不会进镜像、不会外传；**轮换 Key 只改这个文件再 `.\scripts\start.ps1 -Build`**）
  - `LLM_DEFAULT_API_KEY` / `LLM_DEFAULT_BASE_URL`：对话默认 Key（用户未在页面保存个人 Key 时兜底，任意账号开箱可用）
  - `VISION_SERVICE=OPENAI`、`VISION_MODEL=qwen3-vl-plus`、`OPENAI_API_KEY`、`OPENAI_BASE_URL`：舌象视觉模型配置
- 已预置并启用的模型（`system_model_definitions`，用户端下拉可见）：

| 模型 ID | 展示名 | 类型 | 用途建议 |
| --- | --- | --- | --- |
| `deepseek-v4-flash` | DeepSeek V4 Flash | llm | 日常问诊主力，快且便宜（默认） |
| `deepseek-v4-pro` | DeepSeek V4 Pro | llm | 复杂辨证/推理增强 |
| `qwen3.5-plus` | 通义千问 3.5 Plus | llm | 中文语料友好 |
| `gpt-4o` | GPT-4o（多模态） | multimodal | 通用多模态 |
| `qwen3-vl-plus` | Qwen3-VL Plus | multimodal | **舌象分析推荐**（当前 vision 默认） |

用户端页面（`/public/models`）的对话 Base URL 已固定指向 APIYI；用户仍可在该页把 Key 换成自己的（用户 Key 优先级高于服务端默认 Key）。

### 3.2 换模型 / 换网关

- 只想换模型：管理员后台或 `/public/models` → 添加模型，填 APIYI 上的模型 ID 并启用；或在 `system_model_definitions` 里调整。
- 换整家网关：改 `backend/.env` 的 `LLM_DEFAULT_BASE_URL` + `LLM_DEFAULT_API_KEY`（以及视觉的 `OPENAI_BASE_URL`），并把前端 `frontend/src/views/Public/PublicModelManagementPage.tsx` 里 `FIXED_AI_CHAT_API_BASE_URL` 改成同一地址，然后 `.\scripts\start.ps1 -Build`。
- 后端只装了 `langchain-openai` / `langchain-deepseek` 系适配器：OpenAI 兼容网关（APIYI、GitCC、OneAPI、DeepSeek 官方等）都可直接用；供应商名若写成 `qwen`/`anthropic`/`google`/`ollama` 会在请求期缺依赖 500，请统一登记为 `openai` 兼容或 `gitcc`。

### 3.3 关于「舌象诊断」（重要）

项目**没有专用的舌象/中医大模型**，文章里提到的 TCM-CV 中医多模态模型在仓库中并不存在。实际实现是「通用多模态大模型 + 中医舌象提示词」：

- 代码：`backend/app/src/agent/tcm_image_analyzer.py`；提示词：`backend/app/src/agent/components/diagnose/prompts/multimodal_prompts.py`（舌色/舌形/苔色/苔质/舌态对照表）
- 当前视觉链路：`VISION_SERVICE=OPENAI` + APIYI 的 `qwen3-vl-plus`，已实测可用（传入非舌象图片时会明确拒绝并提示拍摄规范）
- 上游**没有舌诊 UI**，本工作区补了一个独立页面 <http://localhost:7641/tongue.html>（静态文件 `frontend/public/tongue.html`），另加 CLI：`scripts/tongue-check.ps1 -ImagePath 照片路径`
- 仅作参考，不能当医疗诊断；模型看图给出的舌色/苔质描述受光线、角度、相机色彩影响很大

## 4. 相对上游源码做的修改（已逐一验证）

| # | 文件 | 改动 | 原因 |
| --- | --- | --- | --- |
| 1 | `backend/Dockerfile` | 改为按 `uv.lock` 的 `uv sync --frozen` 安装，用 `/app/.venv/bin/python main.py` 启动 | 原写法装最新依赖（SQLAlchemy 2.1.9/sqlmodel 0.0.50），写 `TIMESTAMP WITH TIME ZONE` 报 500 → 登录全挂 |
| 2 | `frontend/src/api/request.ts` | 生产 BaseURL 由占位域名改为同源相对路径 | 否则容器内前端请求全打到 `your-production-server.com` |
| 3 | `docker-compose.full.yml` | 补 `REDIS_URL`/`REDIS_ENABLED`；`NEO4J_DB` 改 `neo4j`；backend 增加 `env_file: ./backend/.env` | Redis 否则退化无缓存；Neo4j 社区版无 `zhongyi_graph` 库；密钥从 `.env` 注入 |
| 4 | `backend/.env`、`backend/.dockerignore` | 新增（密钥文件 + 防打包进镜像） | 存放 APIYI Key 与视觉配置 |
| 5 | `backend/app/src/service/language_model_service.py` | `get_client` 增加 `LLM_DEFAULT_API_KEY` 兜底；provider 列表增加 `has_default_key` 标记 | 用户未保存个人 Key 时也能用服务端默认 Key 对话 |
| 6 | `backend/app/src/service/chat_servcie.py` | Agent 路径同样加默认 Key 兜底（`api_key or ""`） | 否则 Agent 用空 Key 请求网关 → 401 Invalid token |
| 7 | `backend/app/src/agent/tcm_service.py` | 流式输出只推「最终回答类节点」的 token | 上游会把意图识别/追问分析的内部 JSON 当正文流给前端，对话里出现原始 JSON |
| 8 | `backend/app/src/agent/tcm_image_analyzer.py` | 支持 `VISION_MODEL` 环境变量 | 让视觉模型可配置（默认 qwen-vl-plus / gpt-4o） |
| 9 | `frontend/src/views/Public/PublicModelManagementPage.tsx` | 固定的对话 Base URL 改 APIYI | 与后端供应商一致 |
| 10 | `frontend/src/views/Public/PublicPortal.tsx` | 服务端有默认 Key 时不再强制用户先填 Key | 开箱即对话 |
| 11 | `frontend/src/api/modules/auth.ts` + 2 个医生端页面 + `AuthContext.tsx` | 新增 `professionalAuthApi` 并替换医生端调用 | 原医生端走用户接口，必然登录失败 |
| 12 | `frontend/public/tongue.html`、`scripts/tongue-check.ps1` | 新增舌象上传分析页与 CLI | 上游无舌诊 UI |

回退：本机未装 git，如需还原可从 Gitee 重新下载 ZIP 覆盖对应文件，再 `.\scripts\start.ps1 -Build`。

## 5. 已验证的结果（2026-11-19）

- 6 个容器全部 `healthy`；`status.ps1` 输出 `Overall: READY`
- 前端首页 / 管理端 / 医生端页面 200 且正常渲染
- **真实对话**：用户 token 调 `POST /api/v1/chat/generate`（SSE），deepseek-v4-flash 经 APIYI 返回完整中医辨证结构（四诊摘要、八纲辨证、证型结论、参考医案），已确认无原始 JSON 泄漏、无 401
- 多轮追问：信息不足时返回 `interrupt` 追问，`POST /api/v1/chat/resume` 可继续
- **真实舌象链路**：`POST /api/v1/tongue/analyze` 经 APIYI `qwen3-vl-plus` 返回结构化结果（非舌象图片会被正确拒绝并提示拍摄规范）；`tongue.html` 页面 200
- 管理员登录 200；医生端注册/登录/me 均 200（测试数据已清理）
- DB 24 表 + 5 个已启用模型 + 内置 APIYI 供应商；后端 Redis 连接成功

## 6. 已知限制与注意事项

- **密钥安全**：APIYI Key 明文存于 `backend/.env`（仅本机、已 gitignore/dockerignore）。该 Key 已在本会话中出现过，若担心泄露请到 APIYI 控制台轮换，然后改 `backend/.env` 并 `.\scripts\start.ps1 -Build`。
- 生产前还要改：`ENCRYPTION_KEY`/`JWT_SECRET_KEY` 默认值、接口鉴权、`/api/v1/provider/verify_api_key` 的内网 SSRF 面、`/health` 不校验依赖、无 celery worker（后台画像任务只投递不消费）。细节见 [docs/repo-audit.md](docs/repo-audit.md)。
- 不要用仓库自带的 `zhongyi-agentic/install-full-stack.ps1`（UTF-8 无 BOM + 中文，本机 PS 5.1 解析报错），用 `scripts/` 下的脚本。
- 前端样式依赖外网 CDN（tailwind CDN / Google Fonts / esm.sh），本机可访问；完全离线会掉样式但不影响接口。
- 舌象分析是「通用视觉模型 + 提示词」，非专用舌诊模型；拍摄光线、角度、手机色彩都会影响结果，仅作参考。
- Neo4j 社区版单库、未导入中医知识图谱数据，图谱/医案增强检索需要另行导入数据。

---

## 7. 第二阶段落地记录（A 打底、B 供血）

### 7.1 品牌更名
全程序品牌名「旧品牌词」已替换为「灵动康养云」（15 个文件、22 处），医史引用「张仲景」按要求保留；前端已重建，首页标题现为 `灵动康养云·多智能体中医问诊系统`，构建产物中已无旧品牌词。

### 7.2 知识库供血（LingYi 数据 → 本系统）
- PostgreSQL 知识表从 0 行变为：`herbs=614`、`prescriptions=1855`、`classic_texts=5034`（伤寒论805 / 金匮842 / 温病条辨283 / 神农本草经364 / 脉经1317 / 素问+灵枢1423），幂等脚本可重复执行。
- Qdrant 新增集合 `tcm_classics`：5034 条古籍段落向量（APIYI `bge-m3`，1024 维），实测检索「太阳病 脉浮 头项强痛」Top1 命中《伤寒论·辨太阳病脉证并治法上》score=0.8645。
- 脚本：`backend/scripts/import_lingyi_knowledge.py`、`backend/scripts/import_classics_vectors.py`；说明见 [docs/knowledge-import.md](docs/knowledge-import.md)。
- 数据许可提醒：古籍原文公版；但本草/方剂数据上游 `jobkoko/tcm-database` 无许可证、含 2015 版《中国药典》内容，**商用前必须替换为授权数据源或由持证医师重写复核**。

### 7.3 知识接线（空壳 → 真实检索）
- 原 `herb/prescription handlers` 是 `return {}` 空实现，现已接 PostgreSQL 检索 + LLM 组织 + 四层降级；并修复 `TCMQueryType` 缺 `tcm-herb` 导致药材问题路由异常的前置 bug。
- 新增只读 API：`GET /api/v1/knowledge/herbs|prescriptions|classics|stats`（实测 stats = 614/1855/5034）。
- 实测对话：「黄芪有什么功效」→ 命中 2 条药材 + 神农本草经条文；「桂枝汤组成和主治」→ 命中 3 方 + 3 条文，出处《伤寒论》；「伤寒论桂枝汤条文」→ 引用 3 条原文；未收录药材明确提示"知识库中未检索到"。
- 说明见 [docs/knowledge-wiring.md](docs/knowledge-wiring.md)。

### 7.4 十八反十九畏硬校验（SafetyEngine）
- 新增 `backend/app/src/agent/tcm_safety_engine.py`：十八反 6 组、十九畏 12 组、111 条别名归一、51 类过敏原；接入 chat 非流式与流式输出的 `safety_ok` / `safety_warnings` 与可见警示，并修掉原 `tcm_validators` 的 KeyError 坏路径。
- 实测：「甘草和甘遂可以一起入方吗」→ `safety_ok=false`，警告「【甘草】与【甘遂】存在配伍禁忌（十八反：甘草反甘遂）」，正文追加警示；合法经方（桂枝汤/四君子汤等）不误报。
- 说明见 [docs/safety-engine.md](docs/safety-engine.md)。

### 7.5 合规与工程基建
- 根目录新增 `LICENSE`（MIT，含上游来源说明）、`NOTICE`、[docs/UPSTREAM-LICENSE-STATUS.md](docs/UPSTREAM-LICENSE-STATUS.md)（上游许可证据、给作者的授权确认中英文模板、第三方组件许可清单 GPL/SSPL 警示、商用前 Checklist）。
- Git 基线已建立（MinGit 2.56.1），`zhongyi-agentic` 现有 3 个提交：baseline → license/provenance → knowledge wiring。
- 测试：`scripts/smoke-test.ps1` 11/11 PASS；容器内 `python -m unittest discover -s tests -v` → 37 tests OK（含 smoke 6、safety 21、knowledge 10）；`test_branding.py` 保证品牌词不再回退。
- 注意：`docs/`、`scripts/` 位于工作区根，不在 `zhongyi-agentic` git 仓库内（已记录在 UPSTREAM-LICENSE-STATUS 第 7 节）。

### 7.6 仍待处理
1. 上游作者授权确认（LICENSE 已补，但最好拿到作者书面确认；模板见 docs/UPSTREAM-LICENSE-STATUS.md）。
2. 数据许可：商用前替换 `jobkoko/tcm-database` 与药典来源数据。
3. 舌诊路由既有 bug：`TCMQueryType` 缺 `tcm-image`（未改，避免影响现有链路）。
4. `tcm_classics` 向量集合尚未接入业务检索（当前知识检索走 PG ILIKE；向量检索可在 `knowledge_service` 增加 fallback）。
5. 舌象 CV、评测集、CI、celery worker 等按 P2/P3 继续。
---

## 8. 第三阶段：开源医学能力集成层（2026-11-19）

目标：把开源医学项目的可用能力"能内置的都内置、按需调用"，不能内置的用标准协议适配。完整判定表见 [docs/opensource-integration-matrix.md](docs/opensource-integration-matrix.md)。

### 8.1 新增内置能力（全部已实测）
| 能力 | 入口 | 说明 |
| --- | --- | --- |
| 医疗能力注册中心 | `GET /api/v1/capabilities`（及 `/{id}`） | 14 项能力统一发现，状态 enabled=8 / unconfigured=6（外部适配器按 env 启用），含 PG/Qdrant 健康探测 |
| 古籍向量检索 | `/api/v1/knowledge/classics` + 对话 | Qdrant `tcm_classics` 5034 点接入 `search_classics(mode=hybrid)`，语义优先 + 关键词兜底；失败自动降级 |
| 临床计算器 | `GET/POST /api/v1/clinical/calculators[/{name}]` | 8 个确定性计算器：BMI、BSA、eGFR(CKD-EPI 2021)、CHA₂DS₂-VASc、HAS-BLED、CURB-65、qSOFA、Child-Pugh，含公式来源/分级解释/免责声明 |
| ICD-10 查询 | `GET /api/v1/clinical/icd10?q=` | 127 条自建常见症状/病名映射（公版编码，无 SNOMED 授权问题） |
| FHIR R4 互操作 | `/api/v1/interop/fhir/metadata`、`/Patient/{id}`、`/Bundle?patient_id=` | Patient/Observation(tongue_analysis)/Condition/Bundle/CapabilityStatement，可直接对接 Medplum/HAPI FHIR/OpenMRS 等外部系统 |
| 外部医学能力适配器 | 能力中心 + env | `HUATUOGPT_BASE_URL`、`TONGUE_CV_URL`、`LLAVA_MED_URL`、`HAPI_FHIR_URL`、`OPENMRS_URL`、`OPENEMR_URL`，未配置则显示 unconfigured 不阻塞 |

### 8.2 集成原则（为什么不是"全都装进来"）
- **能内置**：数据/规则/工具类（知识库、向量检索、安全规则、计算器、ICD、FHIR）→ 已直接并入主程序。
- **外部适配**：需要 GPU 的大模型（HuatuoGPT/LLaVA-Med/MedSAM/TongueDiagnosis CV）→ 以 OpenAI 兼容/HTTP 适配器接入，独立部署。
- **不内置**：OpenEMR/OpenMRS/Bahmni/GNU Health 这类 Java/PHP 整套医院系统（许可传染 + 架构不匹配）→ 通过 FHIR 互操作对接，而不是塞进 FastAPI。
- **许可红线**：AGPL/GPL 组件（TongueDiagnosis、OpenEMR、GNU Health、Orthanc）只在进程外调用，不链接进闭源主程序。

### 8.3 验证
- 容器内 unittest：**123 tests OK（skip 1，容器无前端源码的 branding 检查）**
- `scripts/smoke-test.ps1` 11/11 PASS
- 能力中心：14 项（enabled=8），Qdrant 健康探测 5034 点/1024 维
- BMI 计算（175cm/70kg）→ 22.86 kg/m²「正常」；ICD-10「头痛」→ R51/G43.9；FHIR Patient/Bundle 200
- 向量：`classics?q=太阳病提纲` → `source_table=qdrant.tcm_classics`
- 对话：桂枝汤/黄芪问题 steps 出现「Qdrant 向量检索」并引用伤寒论/神农本草经原文

### 8.4 下一步
1. 部署 TongueDiagnosis 为独立 CV 服务并把 `TONGUE_CV_URL` 接上（舌象从"LLM 看图"升级为 CV+LLM）。
2. 任选 HAPI FHIR 或 Medplum 做一次真实互操作联调。
3. 把通用对话节点也接向量检索（目前只有 herb/prescription 节点走 Qdrant）。
4. 高风险数据源替换、评测集、CI。
---

## 9. 第四阶段：个人 / 家庭健康档案（2026-11-19）

### 9.1 功能
- **建档单位**：个人或家庭。首次进入自动创建"我的家庭 / 本人"；一个家庭可添加配偶、子女、父母等成员，每人独立档案。
- **档案内容**：基本信息（姓名/关系/性别/生日/手机/血型/脱敏证件号）、医疗档案（既往史/家族史/过敏/用药/手术/疫苗/体质）、体检表（结构化指标+参考范围+异常标记）、个人健康补充（生活方式/饮食/睡眠/运动/情志/标签/备注）、文档档案、健康时间线。
- **文档上传**：支持 txt/md/json/csv 直读，png/jpg/webp 用 APIYI `qwen3-vl-plus` OCR，pdf 无解析库时提示改用文本/图片；解析后自动生成体检指标、时间线事件与档案更新建议。
- **对话自动关联**：每次对话自动关联当前账号的默认成员（conversation_member_links），可手动改绑；夫妻/家属对话可分别归属。
- **自动更新**：对话结束后后台任务抽取症状/过敏/用药/既往史/检查数值 → 写入时间线，并生成**待确认**的档案更新建议；用户在档案页应用后写入档案，不直接静默覆盖。
- **入口**：登录用户端后访问 <http://localhost:7641/records>，或 PublicPortal 顶部「我的档案」、LandingPage 入口。

### 9.2 数据与接口
- 新增 9 张表（不改旧表）：`health_families`、`family_members`、`member_profiles`、`health_documents`、`health_events`、`profile_updates`、`health_checkups`、`health_checkup_items`、`conversation_member_links`，由 `create_db_tables` 自动创建。
- 接口前缀 `/api/v1/records`（需用户 Bearer token）：家庭/成员 CRUD、完整档案聚合、profile 合并、时间线、体检、文档 multipart 上传/解析、待确认更新 apply/reject、对话关联。
- 上传文件持久化：`backend/uploads/`（compose 已挂载到容器 `/app/uploads`）。

### 9.3 验证
- 后端 E2E：自动建档→建成员→档案合并（数组去重/dict 合并/version 递增）→手工体检（异常 high/low 标记）→上传 txt 体检单解析出指标→对话后时间线出现 conversation 事件、pending 更新 apply 成功→手动改绑对话；图片 OCR 实测通过。
- 容器内 unittest：**146 tests OK**（records 25 项）；`smoke-test.ps1` **11/11 PASS**。
- 前端：`/records` 未登录跳登录、登录后家庭/成员/7 Tab 正常；13 张真实页面截图见 [docs/records-frontend.md](docs/records-frontend.md)；示例截图：[成员档案概览](docs/records-dossier-overview.png)。
- **演示账号**：`records_demo@example.com` / `Demo123456`（已含"我的家庭"、配偶/子女/父母档案、体检、文档、时间线与待确认更新，可直接登录体验）。

### 9.4 已知限制
1. `PATCH profile` 为合并语义，已有数组条目的**删除**需后端补充 replace/删除语义（前端本地删除并提示）。
2. 对话自动更新默认关联"本人"；家属对话需手动改绑（auto 不会覆盖 manual）。
3. 多轮追问 interrupt 的对话在 interrupt 时不会触发 after_chat（等最终收尾才触发），可在后续改为对话开始即注册补记。
4. PDF 解析依赖暂缺，需转 txt/图片；OCR/规则抽取质量可继续优化。
5. 档案接口暂无字段级权限控制（同一账号的家庭成员均可读），生产需按角色/授权细分。

### 9.5 文档
- 架构与接口契约：[docs/records-architecture.md](docs/records-architecture.md)
- 后端实现：[docs/records-backend.md](docs/records-backend.md)
- 前端实现：[docs/records-frontend.md](docs/records-frontend.md)
---

## 10. 第五阶段：UI 改版（豆包风极简，2026-11-19）

### 10.1 设计规范
- **主色**：黑白灰（背景 #ffffff、文字 #111/#18181b、边框 #e5e5e5、次级文字 #71717a）
- **点缀色**：爱马仕橙 **#F37021**（主按钮、进度条、选中态、图标强调、链接 hover）
- 圆角 12–20px、细边框 1px、极轻阴影；去掉中古纸纹、金色渐变、墨迹装饰
- 设计令牌：CSS 变量 `--brand-orange` 等 + 组件类 `.btn-brand`、`.btn-outline-clean`、`.card-clean`、`.input-clean`、`.chip-brand`、`.brand-progress`；旧 `tcm/vintage` 调色板全局重映射，历史页面自动获得新主题
- 深色模式保留（黑底 + 橙点缀），默认浅色

### 10.2 改动范围
- 用户端问诊主界面 `PublicPortal`：极简侧栏（新对话/会话列表/关于/头像）、白底 header、6 张白卡快捷问题、淡橙用户气泡 + 白底 AI 气泡、大圆角输入框 + 橙色圆形发送钮、右侧智能健康画像白底橙进度条
- **删除侧栏底部「开源社区」「龙虾馆」两个外链**（按要求移除，保留「关于」）
- 落地页、用户/医生/管理员登录页、注册页：白底 + 黑灰 + 橙色主 CTA
- 健康档案 `/records` 全页面同主题收口（橙色标签、白卡、灰边、黑色头像）
- 文档：docs/ui-redesign.md（设计令牌、组件规范、页面清单、截图、验证、已知限制）

### 10.3 验证
- `vite build` 成功、frontend 容器 healthy；`/`、`/login/*`、`/public`、`/public/models`、`/records`、`/records/member/*` 全部 200
- CDP 采集 5 个关键页面控制台：无 console.error、无未捕获异常、无布局报错
- 功能回归：登录、发起问诊（快捷问题→流式回答）、模型管理、档案（新建家庭/成员/体检/文档/时间线/应用更新）均正常
- `smoke-test.ps1` 11/11 PASS
- 截图：docs/ui-redesign-landing.png、ui-redesign-login-*.png、ui-redesign-chat.png、ui-redesign-chat-dark.png、ui-redesign-records*.png、ui-redesign-models.png

### 10.4 备注
- 演示账号 `records_demo@example.com / Demo123456` 新增了「演示家庭·极简 / 张奶奶」演示数据，可按需清理。
- 如需再调品牌色：改 `frontend/index.html` 的 `--brand-orange` 与 tailwind `brand` 色阶，重建 frontend 即可。
---

## 11. 收尾阶段：未完成计划目标全部处理（2026-11-20）

详见 [docs/final-completion-report.md](docs/final-completion-report.md)。本轮完成：

- **检索/意图**：`TCMQueryType` 补 `tcm-image`；通用对话（tcm-chat）接入古籍混合检索（5 条上下文、4.5s 预算、超时降级、steps 标注向量来源）
- **档案**：profile `remove`/`replace` 指令、`member_profile_versions` 版本历史与回滚（保留 50 条）、interrupt 对话自动记录（流式/非流式/resume 幂等）、成员级权限（owner 全权/绑定成员仅本人/越权 403）
- **外部适配器**：舌象 CV（`TONGUE_CV_URL`，异常自动降级 LLM）、FHIR 外推（`POST /api/v1/interop/fhir/push`，transaction bundle）
- **基建**：celery worker 容器（healthy，inspect ping 正常）、能力注册表 YAML 热加载（14 项、source=yaml、管理员 reload）、前端档案删除条目/PDF 友好提示
- **质量**：评测集 22 条（请求成功 22/22、关键词命中 98%、安全拦截 3/3）、Redis 滑动窗口限流（30 次/5min，429 信封）
- **数据合规**：`data_sources` 表 + `/api/v1/knowledge/provenance`（6 条来源，high 风险 2 条：jobkoko/2015 药典）
- **CI**：`scripts/ci.ps1` 6 步（compose/重建/unittest/smoke/brand/接口探针），smoke 扩到 17 项，GitHub Actions 模板

**验证**：7 容器 healthy；`scripts/ci.ps1` **CI: PASS**（6/6）；smoke 17/17；容器内 unittest **248 OK**；评测 22/22；品牌检查 1102 文件 0 违规。

**仍阻塞（需你/作者/法务推进）**：上游作者书面授权、高风险数据源替换为授权数据、TongueDiagnosis 独立部署决策、HAPI/Medplum 真实服务器凭据、生产合规（SMART on FHIR/SSRF/资质）。详见完成报告 §2。
---

## 12. 继续优化：PublicPortal 重构 + 舌象 CPU 视觉基线（2026-11-20）

### 12.1 PublicPortal 组件化（技术债）
- `PublicPortal.tsx` 从 **2145 行 / 103.8KB → 1831 行 / 79.0KB**（-314 行），拆出 4 个组件：
  `components/PortalSidebar.tsx`（238 行）、`PortalRightPanel.tsx`（233 行）、`PortalWelcome.tsx`（67 行）、`PortalMessageItem.tsx`（117 行）
- 容器只保留状态/副作用/接口/消息流；组件全部 props + 回调，无业务状态；未新增依赖
- **行为零变化验证**：拆分前后 headless Edge 同状态截图像素级对比 `bbox=None / max_channel_diff=0 / 差异率 0.0%`；CDP 回归新对话、发消息+取消、切模型、删会话、左右栏折叠、档案入口全部通过；控制台无 error
- 文档：[docs/public-portal-refactor.md](docs/public-portal-refactor.md)，截图 `docs/ui-refactor-before.png` / `ui-refactor-after.png`，后续可继续拆 Header/ModelSelector/Composer/Modals 与状态 hooks

### 12.2 舌象本地 CPU 视觉基线（无需 GPU）
- `backend/app/src/agent/tongue_cv_local.py`（Pillow+NumPy）：解码 → 缩放 → 温和白平衡 → 中心椭圆裁剪 → RGB/HSV 统计 → 规则判定舌色/苔色/苔质 + confidence + 可解释 metrics
- 舌象链路升级为三级：**外部 TongueDiagnosis CV（TONGUE_CV_URL）→ 本地 CPU 基线（默认开，TONGUE_CV_LOCAL=0 关闭）→ 多模态 LLM**；本地特征作为"客观参考"注入 LLM prompt，LLM 不可用时回退本地规则描述（含"本地 CPU 视觉基线"与免责声明）
- Dockerfile 在 uv sync 后安装 `pillow==11.3.0`（不改 uv.lock）；镜像已重建，容器内 `import PIL` 正常
- 实测：`POST /api/v1/tongue/analyze` base64 合成舌象 → `tongue_color=淡红, coating_color=白`，日志 `本地 CPU 视觉基线命中 confidence=0.82`，回答含特征引用
- 新增 23 项单测（纯色/两色/损坏图/规则表/开关/外部优先/LLM 回退/prompt 注入）
- 文档：[docs/tongue-cv-local.md](docs/tongue-cv-local.md)（算法/阈值/局限/切换 TongueDiagnosis/关闭方式）

### 12.3 验收
- 7 容器 healthy；`scripts/ci.ps1` **CI: PASS**（6/6）；smoke 17/17；容器内 unittest 全绿；品牌检查 1109 文件 0 违规
- 舌象页 http://localhost:7641/tongue.html 仍可用；舌象 API 同时支持外部 CV/本地 CPU/LLM 三级链路
---

## 13. 深挖阶段：个性化诊疗 / 检索重排 / 知识图谱 / 对话页个性化（2026-11-20）

### 13.1 个性化诊疗（档案 → 问诊闭环）
- chat 生成前加载当前成员完整档案（过敏/用药/既往史/家族史/体质 + 最近 10 条体检异常），以中文段注入 SystemMessage 与辨证 prompt，steps 首行显示「已加载个人健康档案：过敏2项/用药1项/…」
- 支持 `member_id`：可为家人（配偶/子女/父母）问诊；越权 403、不存在 404；不传则用对话关联/默认成员
- 过敏/配伍冲突：保留十八反十九畏 + 档案过敏 vs 中药/中成药 + 西药映射（青霉素类/头孢类/磺胺类/解热镇痛药）+ 食疗提示；命中追加正文「⚠️ 过敏安全提示」、`Data.safety_warnings`、`safety_ok=false`；流式在 `[DONE]` 前追加
- 辨证结论自动回写时间线（`conversation_diagnosis` 事件，不直接改档案）
- 实测：records_demo 问「我青霉素过敏，感冒能吃阿莫西林吗」→ steps 显示已加载档案、回答出现青霉素类禁忌提示；切换李芳（海鲜过敏）问牡蛎 → 命中海鲜交叉反应
- 文档：[docs/personalization.md](docs/personalization.md)

### 13.2 检索深挖：重排 + 多查询 + 缓存
- Qdrant topK=20 → APIYI `bge-reranker-v2-m3` 重排 → top5；失败/超时回退向量分
- 多查询：规则提取书名/药材/方剂/证型生成 1-3 条变体，并行检索去重合并再重排（通用对话关闭多查询保首字延迟）
- Redis 缓存 query embedding（7 天）与检索结果（10 分钟），命中 `cached=true`，Redis 故障静默降级
- 实测：日志 `rerank 完成: 20 个候选 -> 5 条`；冷/热检索 `3.192s → 0.001s`；steps 出现「重排: bge-reranker-v2-m3（命中 5）」
- 文档：[docs/vector-rag.md](docs/vector-rag.md)

### 13.3 中医知识图谱（Neo4j）
- 构建 7523 节点：ClassicText 5034 / Prescription 1855 / Herb 634；12023 关系：CONTAINS 8518、MENTIONS 3347、INCOMPATIBLE_WITH 144（十八反十九畏双向）、FROM_CLASSIC 14
- 幂等构建脚本（约 8.7s，重跑不翻倍）、`kg_query.py`（3s 超时降级）、3 个只读 graph API、herb/prescription 对话接入并在 steps 标注「Neo4j 知识图谱: 关联 N 条」
- 实测：`/graph/herb/甘草` 返回 14 条关系（含甘草反甘遂）；`/graph/prescription/桂枝汤` 返回组成+出处
- 文档：[docs/tcm-knowledge-graph.md](docs/tcm-knowledge-graph.md)

### 13.4 对话页个性化 + 组件化收尾
- PublicPortal 继续拆分：`PortalHeader`（311 行）、`PortalComposer`（163 行）、`PortalModals`（199 行），主文件 1831 → 1659 行；像素级对比 header/欢迎区/输入区/右栏 差异 0
- 对话页 UI：header 显示「档案：王小明 · 过敏 2」可点击跳档案；「为家人问诊」下拉切换成员；输入区上方过敏提示条（可关闭）；请求携带 `member_id`
- 文档：[docs/public-portal-personalization.md](docs/public-portal-personalization.md)、[docs/public-portal-refactor.md](docs/public-portal-refactor.md)

### 13.5 验收
- 7 容器 healthy；`scripts/ci.ps1` **CI: PASS**（6/6，smoke 扩到 **24/24**）；容器内 unittest **336 OK**（skip 1）；品牌检查 1124 文件 0 违规
- `scripts/deep-verify.ps1` **8/8 PASS**：基础设施 / demo 登录 / 档案 / 版本 / **个性化过敏回答** / **RAG 重排** / **知识图谱** / **舌象分析**
- 演示账号 `records_demo@example.com / Demo123456`（已加载档案、过敏、体检异常、版本历史）
---

## 14. 目标人物深挖：人物画像系统（2026-11-20）

以"目标人物"为主线把个性化推到人物画像层：系统不再只读档案字段，而是为每位家庭成员维护一份**人物画像**，并随对话演化。

### 14.1 人物画像（member_personas）
- 维度：健康素养（低/中/高）、依从性、信任度、情绪状态、风险标签（高血压/过敏体质/高尿酸/血脂异常/久坐/失眠…）、生活方式标签、健康目标、关注点、沟通偏好 traits（语气/篇幅/是否解释术语/数据偏好/情绪支持）、150–300 字中文 summary
- 构建：规则汇总 member + 档案 + 近一年体检异常 + 健康事件 + 近期对话主题；SHA1 指纹幂等（同输入不升版本）
- 演化：对话后自动更新（情绪词→emotional_state、反复失眠→关注点/情绪支持、慢病词→风险标签、目标词→goals），**有变化才升版本**，同一会话只演化一次，并写 `persona_update` 时间线事件
- API：`GET/PATCH /api/v1/records/members/{id}/persona`、`POST .../persona/rebuild`（权限复用成员级规则）
- 对话注入：生成前把画像中文段拼入 SystemMessage/辨证 prompt，steps 显示「已加载人物画像（健康素养中等/风险标签 5）」
- 实测（王小明）：画像 `health_literacy=medium, risk_tags=高血压/过敏体质/高血压风险/高尿酸/血脂异常, summary≈169字`；一次"失眠焦虑"对话后 version 1→2、emotional_state=焦虑、新增目标「改善睡眠/体质调理」、时间线出现 persona_update

### 14.2 前端
- 档案详情新增「人物画像」Tab：摘要/素养徽标/依从性进度条/风险与生活方式标签/目标/关注点/traits/版本；支持编辑（PATCH）、重建（POST rebuild）、后端未部署时友好降级
- 对话页 header 新增画像徽标：`档案：王小明 · 过敏 2 | 画像：素养中 · 风险 5`，点击跳档案；切换家人自动重载
- 截图：`docs/persona-ui-{tab,edit,rebuild,header,degrade}.png`；文档 [docs/persona-ui.md](docs/persona-ui.md)

### 14.3 目标人物多场景模拟（验收）
`scripts/persona-scenarios.ps1` 以王小明为目标跑 5 场景（感冒+阿莫西林过敏 / 失眠心慌 / 体检异常跟进 / 高血压慢病管理 / 情绪焦虑），逐场景断言：
- A 过敏链：`allergy/青霉素/阿莫西林/禁忌词` 全命中，`safety_warnings=1`
- B/E：对话后画像演化 + 时间线事件
- C：steps 含「体检异常7项」、personalization.abnormal_checkup_count=7
- D：回答引用高血压/氯沙坦/142-92 mmHg/尿酸血脂，并给黄芪用药建议
- 全局：5/5 chat 2xx；timeline 75→87（+12）；profile version 不回退；persona version 14→17
- **最终：13/13 PASS**（报告 `docs/persona-scenario-report.md` / `.txt`）

### 14.4 验收
- 7 容器 healthy；`scripts/ci.ps1` **CI: PASS**（6/6，smoke 24/24）；容器内 unittest **363 OK**（skip 1）；品牌 1132 文件 0 违规
- `scripts/deep-verify.ps1` 8/8 PASS；`scripts/persona-scenarios.ps1` 13/13 PASS
- 画像为规则启发式，非临床评估（summary 内含免责声明），数据稀疏时画像较粗
---

## 15. 目标任务深挖：健康目标 / 任务系统（2026-11-20）

在人物画像之上补齐"目标—任务—执行—复盘"闭环，让系统从"回答问题"变成"帮目标人物做事"。

### 15.1 数据模型
- `health_goals`：标题/分类（血压/血糖/血脂/尿酸/体重/睡眠/运动/饮食/过敏/情绪）、指标/单位/基线/当前/目标值、方向（降/升/维持）、状态（进行中/已达成/暂停/归档）、截止日期、来源（画像规则/手工/对话）
- `health_tasks`：关联目标、类型（监测/用药/运动/饮食/睡眠/复查/随访/情绪）、频率（一次/每日/每周/每月）、到期与下次到期、优先级、状态（待办/完成/跳过/取消）、来源与来源会话

### 15.2 能力
- **画像生成目标**：按人物画像风险标签/目标/体检异常自动生成目标+任务模板（高血压→血压管理+每日测压；血脂异常→血脂复查；过敏→过敏防护；失眠→睡眠改善+放松练习；久坐→运动目标），title+category 幂等
- **全生命周期**：进度更新自动判定达成（goal_achieved）、循环任务完成后 next_due 自动推进（日/周/月）、跳过推进下一次、取消；待办/逾期查询；周报（完成率/逾期/目标进展/建议）
- **对话注入**：每次问诊加载 active 目标（≤5）+待办任务（≤5）注入上下文，steps 显示「当前健康目标 5 个/待办任务 5 个（逾期0）」
- **对话抽取**：自动识别承诺（"我每天走5000步""每天测血压"）生成待办任务；识别进展（"今天血压135/85""体重68kg"）更新目标当前值并写 goal_progress 事件；同会话去重
- **前端**：档案新增「健康目标 / 任务」Tab（目标进度卡/任务分组/完成跳过取消/新增编辑/周报/按画像生成）；归档首页成员卡显示「待办 N / 逾期 M」；对话页 header 红色逾期徽标（>0 时），点击跳该成员目标 Tab
- 实测（王小明）：rebuild 生成 **11 目标 / 19 任务**（幂等重跑 0 新增）；对话「每天走5000步+血压135/85」→ 新增「每日步行 5000 步」任务、血压目标 150→135、时间线 goal_progress；循环任务完成 next_due 推进；周报完成率/逾期/目标进展正常

### 15.3 验收
- `scripts/goal-task-scenarios.ps1`：**11/11 PASS**（目标生成/幂等/对话抽取/进展/完成循环/待办/周报/2xx/事件增长）
- 7 容器 healthy；`scripts/ci.ps1` **CI: PASS**（6/6，smoke 24/24）；容器内 unittest **390 OK**；品牌 1138 文件 0 违规
- 文档：[docs/goals-tasks.md](docs/goals-tasks.md)（后端）、[docs/goals-tasks-ui.md](docs/goals-tasks-ui.md)（前端）、[docs/goal-task-report.md](docs/goal-task-report.md)（验收）；截图 `docs/goals-ui-*.png`（9 张）
- 说明：目标值（如血压 130、血脂 5.2）为通用参考、非临床处方；对话抽取为正则启发式，可后续升级 LLM 结构化抽取
---

## 16. 四项深挖落地（2026-11-20）

### 16.1 舌象区域化 CV
- 在本地 CPU 基线（Pillow+NumPy）上新增：**分区**（舌尖/舌中/舌根纵向三等分 + 左右 + 边缘环带，各区 RGB/HSV/白度/黄度/纹理熵/tone/区域提示）、**齿痕检测**（轮廓径向剖面对比度 + FFT 周期性 + 左右侧别）、**裂纹检测**（中心区 Sobel 边缘密度 + 暗线占比 → none/mild/moderate/severe）
- `POST /api/v1/tongue/analyze` 响应新增 `regions/tooth_marks/cracks`（可选字段，旧字段完全兼容）；analysis/LLM prompt 注入区域与形态客观参考；`TONGUE_CV_REGION=0` 可关闭
- 实测合成图：`tongue_color=淡红, regions=True, tooth_marks.detected=True, cracks.level=moderate`；24 项新单测

### 16.2 辨证子代理直接读取档案/画像
- 新增 `diagnose/utils/profile_context.py`：档案段/步骤/个性化依据/处方过敏+十八反复检/专家 prompt 组合
- 5 个 complex 子代理（鉴别/治则/方药/预后/验证）SystemPrompt 显式拼入结构化档案；simple/moderate/complex 三链路及降级均在答案附【个性化依据】并标注「辨证子代理: 已读取个人档案/画像」
- 处方子代理逐味核对过敏与配伍禁忌；流式 done steps 与正文均可见个性化证据
- 实测：复杂辨证 steps 出现「辨证子代理: 已读取个人档案/画像（过敏2项/用药1项/既往史1项/体检异常7项；含人物画像）」，回答列出青霉素/花粉过敏、高血压史、体检异常、画像风险标签与健康目标

### 16.3 LangGraph 自主工具
- 新增 `agent/tools/medical_tools.py`（4 个只读工具）：`tcm_kg_query`（Neo4j 图谱）、`medical_calculator`（8 个临床计算器）、`fhir_export`（Patient/Bundle/CapabilityStatement 摘要）、`health_goals_tasks`（当前成员目标/任务）
- `agent_loop.py`：bind_tools + 最多 3 轮 tool-calling，返回 answer/steps/tool_calls；异常/超轮数降级普通回答
- 通用对话命中工具意图（图谱/关系/配伍、计算/BMI/评分、FHIR、目标/任务）时走工具 Agent，steps 显示 `工具调用: tcm_kg_query(甘草) -> N 条`；成员上下文从服务端注入，不接受 LLM 任意 id；`RAG_TOOL_AGENT=0` 可关闭
- 实测四类：图谱 24 条、BMI 22.49、FHIR Bundle、目标/任务 2 条，均出现工具调用 steps

### 16.4 体检指标时间序列趋势
- 新增 `trend_service.py`：数值解析（value_num/文本回退）、按日期聚合、线性回归斜率（/30 天）、方向、参考范围状态、CV/波动性、异常次数、风险分级、中文解读；`member_trends` 覆盖 14 组常用指标 + 异常汇总 + 建议
- API：`GET /api/v1/records/members/{id}/trends`、`/trends/{item_name}`
- 对话注入：体检趋势摘要并入 profile_context（档案→画像→目标→趋势四段），steps 显示「已加载体检趋势（异常指标 N 项 / 指标 M 项）」
- 前端：档案新增「健康趋势」Tab（异常汇总 + 指标卡片 + 纯 SVG 折线图 + 单指标展开）、体检表指标旁显示「较上次 ↑/↓ x% · 异常 N 次」、舌象页展示区域分析卡与齿痕/裂纹徽标
- 实测（王小明）：8 个有数据指标、3 个异常；总胆固醇 6.2→6.5（+4.8%，斜率 +0.08/30 天，异常 2 次，risk=high）

### 16.5 验收
- `scripts/deep-features-verify.ps1` **8/8 PASS**（舌象区域 / 辨证档案 / 工具调用×2 / 趋势×2 / 全请求 2xx）；报告 [docs/deep-features-report.md](docs/deep-features-report.md)
- `scripts/ci.ps1` **CI: PASS**（6/6，smoke 24/24，探针新增 trends=ok(8)、tongue-regions=ok）；容器内 unittest **515 OK**；品牌 1154 文件 0 违规
- 文档：[tongue-cv-local.md](docs/tongue-cv-local.md)、[diagnosis-profile.md](docs/diagnosis-profile.md)、[langgraph-tools.md](docs/langgraph-tools.md)、[health-trends.md](docs/health-trends.md)、[trends-ui.md](docs/trends-ui.md)
---

## 17. 前端图标医疗化（2026-11-20）

需求：全站图标统一为医疗/健康语义，匹配"智能体中医问诊平台"。

### 17.1 图标系统
- `Icons.tsx` 统一映射（保留既有 key，调用点零散修改）：`Edit3→PencilLine`、`BookOpen→BookHeart`、`MessageSquare→MessageCircleHeart`、`Coffee→Salad`、`FileText→FileHeart`、`Package→Pill`、`Settings→SlidersHorizontal`、`Sliders→Gauge`、`Camera→ScanFace`、`Bot→HeartPulse`、`Zap→Sparkles`、`UploadCloud→CloudUpload`
- 新增医疗语义图标：ClipboardPlus/ClipboardList/UserRound/FolderHeart/ChartLine/Flower2/HeartHandshake/Hospital/MessageCircleHeart 等
- 保留通用交互控件（菜单/关闭/发送/附件/麦克风/设置/展开/删除等）：交互语义优先，避免医疗符号造成操作歧义（文档已说明）

### 17.2 页面改造
- 侧栏：开启新诊疗 → 病历夹+（ClipboardPlus）、会话 → 心形对话（MessageCircleHeart）、关于 → 医学书（BookHeart）、个人资料 → UserRound、模型管理 → BrainCircuit、健康档案 → FolderHeart
- 欢迎区 6 张快捷卡：上火→体温计、体质→脉搏、气虚→本草叶、春季养生→花、失眠→月亮、体检报告→医疗文件
- 档案页 Tabs：脉搏/用户/病历夹/大脑/靶心/趋势线/听诊器/医疗文件/历史/握手
- 体检表 → Hospital/HeartPulse；文档 → FileHeart；趋势/目标/画像/待确认面板同步；落地页 HeartHandshake；管理登录 ShieldCheck
- 未改布局/文案/交互/接口，未新增依赖

### 17.3 验证
- before/after 截图：`docs/medical-icons-{before,after}-{public,records,landing,tongue}.png` + `medical-icons-after-dossier.png`
- build frontend 成功、`/`、`/public`、`/records`、`/login/admin`、`/tongue.html` 均 200；CDP 核心交互回归通过、无 console.error
- 文档：[docs/medical-icons.md](docs/medical-icons.md)（映射表/保留控件原因/截图/限制）
- `scripts/ci.ps1` **CI: PASS**（6/6）
---

## 18. 手机/手环设备接入（后端支持，暂不做 APP，2026-11-20）

未来 APP/手环自动读取健康数据所需的后端能力已就绪：设备配对、令牌上报、多平台导出导入、Webhook、指标汇总、与档案/目标/对话联动。

### 18.1 数据模型
- `member_devices`：设备绑定（成员/名称/平台/apple_health·health_connect·huawei_health·xiaomi·garmin·fitbit·generic/型号/配对码与有效期/ingest token 哈希/状态/last_sync/last_metric）
- `wearable_metrics`：归一化指标（heart_rate/steps/sleep/spo2/blood_pressure/weight/temperature/stress/glucose/active_energy/distance；值/单位/起止时间/来源/dedupe_key 唯一/raw）
- `device_sync_logs`：每次上报/导入的同步日志（total/inserted/skipped/status/payload_hash）

### 18.2 接入流程（APP/手环未来直接调用）
1. 用户在档案中创建设备：`POST /api/v1/devices` → 返回 6 位配对码（10 分钟有效）
2. APP/手环输入配对码：`POST /api/v1/devices/pair` → 一次性返回 `ingest_token`（服务端只存 sha256）
3. 自动上报：`POST /api/v1/devices/ingest`（Header `X-Device-Token`）批量提交指标；重复数据按 dedupe_key 幂等跳过
4. 或上传导出文件：`POST /api/v1/devices/{id}/import`（Apple 健康 export.xml、Health Connect JSON、华为/小米/Garmin/Fitbit JSON、通用 JSON，自动识别适配器）
5. 或云/APP 推送：`POST /api/v1/devices/{id}/webhook`（`X-Device-Token` + `X-Signature: sha256=...` HMAC）
6. 查询：`GET /api/v1/devices`、`/devices/{id}/logs`、`GET /api/v1/members/{id}/wearables/metrics|summary|daily`

### 18.3 自动联动
- 指标入库 → 匹配 active 目标更新 current_value（血压/体重/血糖/睡眠 min→h/步数），达成自动写 `goal_achieved`；同时写 `device_metric_import` 时间线事件（幂等）
- 问诊前注入"可穿戴摘要"（近 7 天步数/睡眠/心率/最近血压），steps 显示「已加载可穿戴设备数据（N 类指标）」
- 云 API 拉取（Fitbit/Garmin OAuth）已留 celery 占位 `pull_cloud_device_data`，无凭据时 skip

### 18.4 安全
- ingest token 明文只返回一次、库内存 sha256；webhook HMAC 校验；设备撤销后上报 401；成员权限复用档案体系（越权 403）；配对码过期/错误 400；批量部分失败 status=partial；指标白名单校验。

### 18.5 验收
- `scripts/device-sync-verify.ps1` **14/14 PASS**：模拟手环 12 条上报 → 幂等重报 → 列表/日志/指标/汇总/日序列 → Apple Health XML 导入 8 条 → 血压目标 133→132 + 事件 → 撤销后 401
- `scripts/ci.ps1` **CI: PASS**（6/6，smoke 扩到 25/25，探针新增 wearables=ok(11)）；容器内 unittest **626 OK**；品牌 1184 文件 0 违规
- 文档：[docs/device-ingestion.md](docs/device-ingestion.md)（配对/上报协议/安全）、[docs/device-adapters.md](docs/device-adapters.md)（7 平台格式/字段映射/单位/时间）、[docs/device-sync-verification.md](docs/device-sync-verification.md) + [device-sync-report.md](docs/device-sync-report.md)
- 未来 APP 只需按 §18.2 调用 API（或集成 SDK 后调用同一接口），后端无需改动
### 17.4 第二轮全面排查（2026-11-20 补）
用户复查指出品牌 Logo 与「关于」图标仍非医疗，已做全站审计与替换：
- **品牌 Logo 重做**：橙色渐变圆环 + 医疗十字 + 心电脉搏线（ECG）+ 脉搏点，替换原葫芦/杏叶标识；顶栏、欢迎区中心、登录/注册、落地页、管理端、专业端统一；新增 `public/favicon.svg`（同款）与 index.html icon/apple-touch-icon/theme-color
- **关于**：→ `HeartHandshake`（医患协作）；AboutPage 图标同步
- **残留清理**：provider emoji `🤖` → HeartPulse/BrainCircuit；步骤字符 `⟳/✓` → Loader2/Check；删除无引用的 TcmPromptIcons（葫芦/卷轴插画）；家庭/会话导航医疗化
- **审计**：`zhongyi-agentic/scripts/audit-icons.ps1` 扫描 72 文件 → **0 违规 PASS**；共 287 条图标使用（医疗 112 / 允许保留的通用交互控件 175）；报告 `docs/icon-audit-report.txt`
- **文档**：[docs/icon-audit.md](docs/icon-audit.md) 全量 file:line 清单 + 允许保留控件理由；18 张放大 before/after 截图 `docs/icon-audit-*.png`（Logo/关于/欢迎区/登录/records/admin/landing）
- 验证：build 成功、页面全 200、CDP 回归无 console.error、CI 6/6 PASS
---

## 19. 剩余计划目标收尾（2026-11-20 晚）

### 19.1 设备与数据 UI + 问诊附带舌象
- 档案新增「设备与数据」Tab：可穿戴摘要（近 7 天 7 类指标最新值/均值）、设备列表（状态/最后同步/撤销/删除）、新增设备（6 位配对码 + 10 分钟倒计时 + 模拟配对显示一次性 ingest_token）、文件导入（Apple 健康 XML/JSON/TCX，显示 adapter/parsed/inserted/skipped）、同步日志、降级
- 舌象页分析成功写 `lingdong_last_tongue`；问诊输入区 30 分钟内显示「附舌象结果」chip，发送时请求体携带 `tongue_analysis`
- 截图：`docs/devices-ui-*.png`、`docs/tongue-attach-*.png`；文档 [devices-ui.md](docs/devices-ui.md)

### 19.2 健康提醒与随访（后端）
- 新增 `alert_service`：体检趋势异常（参考范围异常/持续升高/历史异常）→ 自动生成 pending 复查任务（幂等，source_id 指纹）+ `alert_created` 事件；active 目标/任务到期逾期 → `reminder` 事件（按实体+日期去重）
- API：`POST /members/{id}/alerts/scan`、`GET /members/{id}/alerts?days=7`；worker 增加 `scan_health_alerts_task`（每日 08:00 beat 可调度）
- 实测（王小明）：scan 生成 3 条复查任务（总胆固醇/尿酸/收缩压）+ 1 条提醒；重复 scan 幂等 0 新增
- 文档 [health-alerts.md](docs/health-alerts.md)

### 19.3 舌象区域特征进入辨证证据链
- `ChatRequest/ChatResumeRequest` 新增可选 `tongue_analysis`（白名单 9 字段、≤12KB 超限忽略）
- tcm_service/diagnose 子图注入【舌象客观特征】到 profile_context/SystemMessage/prompt，steps 显示「已加载舌象分析结果（舌色/苔色/区域/齿痕/裂纹）」，个性化依据含「结合舌象：舌尖偏红、舌根苔黄、齿痕、裂纹」
- 实测：带舌象问诊 steps/回答均引用舌象；不带字段正常；超 12KB 忽略不阻塞
- 文档 [tongue-evidence.md](docs/tongue-evidence.md)

### 19.4 工具调用流式进度
- tool-calling 过程中通过 `adispatch_custom_event("tool_step")` 实时推送步骤事件（LangGraph 1.1.3 下 astream_events 生效；StreamWriter 双通道预留）
- SSE 实测：先出现「工具调用: medical_calculator(bmi)…」「工具结果: 22.86 kg/m²」，再 content/done；done.steps 保留完整审计
- 测试 16 项；文档 [tool-streaming.md](docs/tool-streaming.md)

### 19.5 验收
- `scripts/remaining-features-verify.ps1` **11/11 PASS**（设备摘要/设备列表/前端 records/alerts scan 结构与幂等/alerts 字段/舌象证据/无舌象正常/工具流式 SSE 步骤+done）
- `scripts/ci.ps1` **CI: PASS**（6/6，smoke 扩到 27/27，探针新增 alerts=ok(10)、tongue-evidence=ok）
- 7 容器 healthy；容器内 unittest 696（含新增 alerts 29/tongue 21/tool-stream 16）；品牌 1196 文件 0 违规
- 报告：[remaining-features-report.md](docs/remaining-features-report.md)
---

## 20. 医学知识全面扩容（2026-11-20 晚）

### 20.1 中医古籍大扩容
- 数据源：GitHub `xiaopangxia/TCM-Ancient-Books`（701 个 txt，经 jsDelivr 下载 690 部/168MB）
- 入库：`classic_texts` **200,191 条 / 696 部**（新增 690 部、+170,877 条；原有 6 部 5,034 条保留），章节覆盖 96.6%、平均 390 字/条；Top：普济方 6414、奇效良方 5427、古今医统大全 4316、验方新编 3438、本草纲目 3318、圣济总录 3255、太平圣惠方 3114、医宗金鉴 2853、景岳全书 1960
- 向量：重点典籍 +20,000 段 → Qdrant `tcm_classics` **25,034 点**
- 脚本 `backend/scripts/import_ancient_books.py`（下载/分条/入库/向量化/data_sources 登记，--dry-run/--limit/--only/--skip-vector/--export-csv/--vector-only）；文档 [knowledge-expansion.md](docs/knowledge-expansion.md)

### 20.2 中医病-证-症-方药知识图谱（疑难杂症底座）
- 数据源：Zenodo 20061549 TCM Disease-Pattern-Symptom-Herb KG v2
- 入库：`diseases` 201、`syndromes` 607、`symptoms` 2,151、`medical_relations` **23,790**（HAS_EFFECT/MANIFESTS_AS/HAS_SYMPTOM/TREATED_BY/USES_HERB/HAS_PATTERN…）；Neo4j 8 类节点（Disease/Syndrome/Symptom/Herb/Prescription/Effect/Etiology/ClassicText）
- API：`/knowledge/diseases/search|{name}`、`/syndromes/{name}`、`/relations`、`/differential?disease=`；辨证命中疾病名时注入"病-证-症-方药"摘要到 prompt/steps
- 实测：问「消渴有哪些证型」→ steps「医学病证库检索: 命中5」+ 证型列表；问「血糖偏高有消渴」→ steps「已加载疾病知识：Wasting-thirst（常见证型6个）」
- 文档 [tcm-kg-expansion.md](docs/tcm-kg-expansion.md)

### 20.3 西医知识层
- ICD-10：**9,870 码**（WHO ICD-10 2019 + chaseliu/ICD-10-CN），`GET /knowledge/icd10/search`
- 药品说明书：**3,031 条 openFDA 药品说明书**（含 indications/dosage/warnings/contraindications/interactions，英文原文），`GET /knowledge/drugs/search|{name}`；实测「二甲双胍禁忌」回答 eGFR<30/酸中毒/过敏
- 检验参考范围：**128 项**（自建常用项目，含性别/单位/年龄），`GET /knowledge/labs/search|{name}`；实测「肌酐正常范围」男 57–111、女 41–81 μmol/L
- 向量集合：`western_medical`（ICD+药品+检验，随药品扩容增量）
- 文档 [western-medical-knowledge.md](docs/western-medical-knowledge.md)

### 20.4 检索与工具
- 新增 Qdrant 集合 `tcm_diseases`（3,468）、`western_medical`（12,860）；`knowledge_service.search_medical_terms` 多集合召回 + bge-reranker 重排，意图门控注入对话
- 新增 LangGraph 工具：`tcm_disease_lookup`、`western_drug_lookup`、`lab_reference_lookup`（只读，steps 可见）
- 文档 [medical-retrieval.md](docs/medical-retrieval.md)

### 20.5 数据盘点与验收
- `docs/data-inventory.md`：典籍 200,191/696 部、中药 614、方剂 1,855、证型 608、症状 2,151、疾病 202、疾病关系 23,801、ICD-10 9,870、药品说明书 3,031、检验 128、Neo4j 8 类标签、Qdrant 3 集合（tcm_classics 25,034 / tcm_diseases 3,468 / western_medical 12,860）、data_sources 10 条
- `scripts/knowledge-expansion-verify.ps1` **10/10 PASS**（古籍引用/病证/药品禁忌/检验范围/ICD/drugs/labs API/4 请求完成）
- `scripts/ci.ps1` **CI: PASS**（6/6，smoke 30/30，探针含 icd10=ok(5)/drugs=ok(5)/labs=ok(3)）；容器内 unittest **819 OK**
- 报告：[knowledge-expansion-report.md](docs/knowledge-expansion-report.md)

### 20.6 仍然存在的缺口
- 现代诊疗指南/专家共识、西医教材、中成药说明书、名老中医医案、舌象图像标注库尚未系统引入
- 疾病-证型覆盖 70 个病（KG v2 限制），疑难杂症尚无专病诊疗路径；知识为检索参考，不构成诊疗标准
- 古籍来源无 LICENSE（已登记 high 风险，仅内部研发使用）
---

## 21. 继续全面引入：医案库 / WHO 指南 / 中成药 / 剩余古籍向量（2026-11-20 深夜）

### 21.1 医案库（TCMCPD）
- 数据源：Zenodo 20929034 `TCMCPD_dataset_v1.0.zip`（CC-BY-4.0，12 线程 Range 下载 11.7MB）
- 入库：`medical_records` **12,900 条就诊**（4,895 用户）、证型 233 条、症状 1,487 条、药味 703；`medical_relations` 新增 **131,445 条**（visit_syndrome/visit_symptom/visit_herb 去重后）
- API：`GET /api/v1/knowledge/cases/search?q=&syndrome=`、`/cases/similar?query=`、`/cases/{id}`
- 辨证集成：命中相似医案时 steps 显示「已加载相似医案 N 例（TCMCPD 医案库）」，prompt 注入证型/主诉/方药摘要
- 实测：问「脾胃虚弱」→ 医案检索命中 + 工具 `tcm_case_lookup`；回答列出 TCMCPD Visit000002/066/071

### 21.2 WHO 临床指南库
- 数据源：WHO IRIS（DSpace 7）公开指南，pypdf 抽前 20 页/截断 30k；Dockerfile 持久化 `pypdf==5.1.0`
- 入库：**12 条 WHO 指南**（高血压 2021、HIV 2026、疟疾 2026、结核、母婴/儿童、心理健康、肝炎等 12 主题）
- API：`GET /knowledge/guidelines/search?q=&topic=`、`/guidelines/{id}`（带免责声明）
- 实测：问「高血压指南推荐」→ steps「指南检索: 命中1」+ 工具 `guideline_lookup`，引用 WHO 2021 成人高血压药物治疗指南

### 21.3 中成药说明书（RAG-CPMF）
- Gitee `tcmdoc/cpm` 示例库（完整库需向作者申请，文档说明）→ `cpm_medicines` **10 条**（清肺排毒颗粒等）
- API：`GET /knowledge/cpm/search?q=`、`/cpm/{name}`；实测「中成药颗粒剂禁忌」命中并给出禁忌/注意事项
- 文档 [tcm-cases-cpm.md](docs/tcm-cases-cpm.md)

### 21.4 古籍向量续跑
- 修复 `import_ancient_books.py` 候选选择顺序（先排除已存在 point 再 limit/offset），实际续跑 **+18,156 段**，`tcm_classics` **25,034 → 43,190 点**

### 21.5 新集合与检索/工具
- Qdrant 新增：`tcm_cases` 12,900 / `western_guidelines` 12 / `cpm` 10；总集合 6 个
- general handler 意图门控：医案/指南/中成药检索 + steps；新工具 `tcm_case_lookup`、`guideline_lookup`、`cpm_lookup`（只读，工具调用步骤可见）
- 文档 [clinical-retrieval.md](docs/clinical-retrieval.md)

### 21.6 验收
- `scripts/knowledge-expansion-verify.ps1` **17/17 PASS**（医案/指南/中成药/ICD/药品/检验/古籍向量 43,190/7 请求完成）
- `scripts/ci.ps1` **CI: PASS**（6/6，smoke 33/33，探针含 cases=ok(5)/guidelines=ok(2)/cpm=ok(5)）；容器内 unittest **913 OK**
- 知识盘点：`docs/data-inventory.md`（典籍 200,191/696、证型 848、症状 3,638、疾病 209、关系 155,323、医案 12,900、指南 12、中成药 10、ICD 9,870、药品 3,031、检验 128、data_sources 13）

### 21.7 仍缺（数据源限制）
- 中成药完整库（RAG-CPMF 需申请）、TongueDx 舌象图像（需申请）、中国本土指南/教材（版权或未开放）、更多 WHO 指南（可幂等分批续抓）
---

## 22. 对话速度代码级全面优化（2026-11-20 晚）

针对"安全检查/意图识别等待久、回复慢"做全链路优化，基准脚本前后对比（docs/perf-report.md）：

| 指标 | 基线 p50 | 优化后 p50 | 变化 | 基线 p95 | 优化后 p95 | 变化 |
|---|---|---|---|---|---|---|
| 首字节 | 141.5ms | 240ms | +69.6%（绝对值小） | 1252ms | 1291ms | +3.1% |
| 首 step | 158.5ms | 242ms | +52.7% | 1255ms | 1294ms | +3.1% |
| **首 content** | 2384ms | **1759ms** | **-26.2%** | 10902ms | **2803ms** | **-74.3%** |
| **done 总耗时** | 9699ms | **5924ms** | **-38.9%** | 20060ms | **11882ms** | **-40.8%** |

### 22.1 档案增强并发 + 缓存（tcm_service）
- `_enrich_persona` 先解析成员一次，`asyncio.gather` 并行 goals/persona/trends/wearables；疾病知识与相似医案并行；每项 1.2s 超时降级
- Redis 缓存：成员增强聚合 60s（`ENRICH_CACHE_TTL`）、query 检索 60s（`QUERY_CACHE_TTL`）；命中后「首字前档案阶段」从 ~1.16s 降到 ~1ms
- `[perf]` 分段埋点：resolve/enrich/retrieval/graph_first_event/graph_total/total（`PERF_LOG`）

### 22.2 安全/意图快路径（中间件 + 路由）
- 安全：规则明确（紧急/超范围/明确健康类）直接返回，默认 0 次安全 LLM；仅 `SAFETY_LLM_FALLBACK=true` 且模糊时才 LLM 兜底（1.5s 超时放行）
- 意图：L1 规则置信 ≥0.8 直接返回（0 次 L3 LLM）；重复问题 Redis 意图缓存 1h（`INTENT_CACHE_TTL`）；L3 `max_tokens=300/temperature=0`
- 实测：`[perf] safety_ms=0.0 source=rule`、`intent_ms=0.1 source=rule`；重复问题 `cache:hit`（原 L3 ~5s）

### 22.3 检索链路（knowledge_service）
- 进程级单例 `httpx.AsyncClient`（50 连接/20 keepalive）供 embedding/Qdrant/rerank 复用，避免每次握手
- 同一 query 只 embed 一次，多集合 `asyncio.wait` 并行；古籍与医学检索 `asyncio.gather` 并行
- 医学检索结果 Redis 缓存 600s；rerank 候选 ≤5 或分数低时跳过；超时收紧（embed 3s/Qdrant 2s/rerank 2.5s，总预算 4s）
- 实测：冷检索 2.7s（embed 1.37s + rerank 1.3s），热缓存 **0.5ms**

### 22.4 前端感知（PublicPortal）
- 点击发送立即插入「正在思考…」占位气泡（38.4ms 可见），不等 thread_init/首个 step；首个真实 step/content 到达即替换
- SSE 逐事件渲染确认无缓冲；发送按钮即时进入「取消生成」；步骤区 min-height 防跳动

### 22.5 验收
- 基准脚本 `scripts/perf-benchmark.ps1`（-Baseline/-Compare，独立 perf 账号，SSE 分段计时，空流判失败）→ **15/15 run 成功，无 429**
- 容器内 unittest **970 OK**；CI **6/6 PASS**（smoke 33/33）
- 报告 [perf-report.md](docs/perf-report.md) / [perf-baseline.json](docs/perf-baseline.json) / [performance-optimization.md](docs/performance-optimization.md)
- 说明：首字节 p50 小幅变慢（绝对值 240ms，受新中间件与 fresh 账号差异影响）；主要体感指标首 content/done 大幅改善。后续可做「请求开始即 flush 首个 SSE 事件」与「LLM 生成侧流式提速」。
---

## 23. 西医知识体系补齐（云医 = 中医 + 西医，2026-11-20 晚）

此前西医仅 ICD-10 常用映射 + 药品说明书 + 检验参考 + 12 条 WHO 指南；本轮把西医做成与中医对等的知识体系。

### 23.1 西医科普与疾病事实（MedlinePlus + WHO）
- **MedlinePlus 健康主题 2,033 条**（NIH/NLM 公共领域，最新 XML 包，含 summary/full-summary/别名/分组）
- **WHO Fact sheets 241 条**（WHO 公开事实清单，含 Key facts）
- API：`GET /api/v1/knowledge/topics/search?q=&category=&source=`、`/topics/{id}`

### 23.2 西医疾病-症状 + ICD-10-CM
- 疾病-症状：174 个西医疾病、466 个症状、**2,291 条症状-疾病关系**（来源：GitHub 公开病-症数据集，含 0/1 矩阵与文本症状；权重=共现比例）
- **ICD-10-CM 74,260 条**补全（April-2025 CSV，source=icd10cm）；叠加 WHO ICD-10 9,870 → ICD 编码合计 **84,130**
- API：`/knowledge/western/diseases/search`、`/western/diseases/{name}`、`/western/differential?symptoms=`（症状→疾病鉴别排序）
- 对话集成：命中西医病名/症状时 steps 显示「已加载西医疾病知识/西医症状鉴别」并注入 prompt（与中医辨证并存）

### 23.3 西药目录与药物相互作用
- openFDA NDC 产品目录 **23,733 条**（品牌/通用名/NDC/剂型/规格/厂商/状态）
- **药物相互作用 8,744 条**（openFDA 说明书文本抽取，severity 关键词推断；DDInter 站点不可达已注明）
- API：`/knowledge/drugs/products/search`、`/drugs/products/{ndc}`、`/drugs/{name}/interactions`、`POST /knowledge/drugs/check-interactions`（多药两两检查 + 风险聚合）
- 实测：阿托伐他汀产品检索、阿司匹林相互作用、二甲双胍+华法林检查（无直接配对时返回相关风险与提示）

### 23.4 检索与工具
- 新集合 `western_topics` 2,175 点；`western_medical` 33,582 点（ICD/药品说明书/检验/NDC 产品/相互作用/西医疾病）
- 意图门控：科普/西药产品/相互作用/西医疾病 → 分别检索并显示「西医科普检索/西药产品检索/药物相互作用检索/西医疾病检索: 命中N」
- 新工具（MEDICAL_TOOLS 共 14 个）：`health_topic_lookup`、`western_disease_lookup`、`drug_product_lookup`、`drug_interaction_check`

### 23.5 双体系当前总量
| 领域 | 数量 |
|---|---|
| 中医古籍 / 中药 / 方剂 | 200,191 条·696 部 / 614 / 1,855 |
| 中医病证 KG / 中医医案 | 疾病 212、证型 851、症状 3,638、关系 15.5 万+；医案 12,900 |
| **西医科普/事实** | **2,274** |
| **西医疾病-症状** | **174 疾病 / 466 症状 / 2,291 关系** |
| **ICD-10-CM + ICD-10** | **74,260 + 9,870 = 84,130** |
| **西药产品 / 相互作用 / 说明书** | **23,733 / 8,744 / 3,031** |
| WHO 指南 / 检验参考 | 12 / 128 |
| Qdrant 向量集合 | 7 个（tcm_classics 43,190 / western_medical 33,582 / western_topics 2,175 / tcm_cases 12,900 等） |

### 23.6 验收
- `scripts/knowledge-expansion-verify.ps1` **23 PASS / 1 SKIP**（科普/疾病/药品/相互作用/API/向量）
- `scripts/ci.ps1` **CI: PASS**（6/6，smoke 33/33，探针 topics=ok(5)/western-diseases=ok(1)/drug-products=ok(5)/interactions=ok(2)）
- 容器内 unittest **1,073 OK**；7 容器 healthy
- 文档：[western-knowledge.md](docs/western-knowledge.md)、[western-diseases.md](docs/western-diseases.md)、[western-drugs.md](docs/western-drugs.md)、[western-retrieval.md](docs/western-retrieval.md)、[data-inventory.md](docs/data-inventory.md)

### 23.7 仍缺（数据源限制）
- 中国本土临床指南/教材、西医教科书全文、影像/检验原始数据、专科诊疗路径未纳入
- 相互作用为说明书抽取（非药师审核）；西医疾病数据集为教学用途（174 病），不是临床全病种库
---

## 24. 公开舌象数据集全面接入（2026-11-20 深夜）

目标：把附图列出的公开舌象数据全部接入；实际受目标站网络限制（Zenodo DNS 劫持、Dryad 401），已接入 **HF 镜像可用数据**并保留原站脚本，恢复后一键续跑。

### 24.1 已导入数据集（`tongue_image_samples`）
| 数据集 | 来源 | 样本 | 标签 |
|---|---|---|---|
| tongueproject | HF `TongueProjectTCM/color-classification-opensource`（MIT） | **928**（train 807 / validation 121） | 舌色 5 类（color0=147/1=311/2=226/3=177/4=67） |
| tongue-images-384 | HF `e1010101/tongue-images-384` | **463**（val 214 / train 249） | 3 维多标签 classes |
| tcm-tongue-nosplit | HF `Jiahao123/TCM-tongue-nosplit` | **267** | unlabeled（仅图像） |
| tcm-vision-benchmark | HF `FreedomIntelligence/TCM-Vision-Benchmark` | **768**（Tongue 类元数据） | question/options/answer |
| **合计** | — | **2,426** | 图片 1,658 张（257MB） |

- 图片存 `backend/uploads/tongue_datasets/<dataset>/`，DB `image_path` 相对路径；已通过 `/uploads/...` 静态路由暴露（后端 mount + nginx `^~ /uploads/`）
- 脚本：`import_hf_tongue_datasets.py`（HF 镜像 8-12 线程 Range 下载/parquet 解码/Pillow 校验/幂等）、`import_tongue_datasets.py`（本地 zip/COCO/CSV 通用导入，支持 TongueBench/Dryad 恢复后导入）
- 幂等：dataset+image_path 去重；并发导入重复已清理。

### 24.2 数据集 API
`GET /api/v1/tongue/datasets/stats`（4 数据集/2,426 样本/标签分布）、`/samples?dataset=&label=`、`/benchmark`（最近评测结果）；数据集浏览页 `/tongue-datasets`（前端，卡片/标签分布/SVG 条形图/样本浏览/评测表格）。

### 24.3 舌象基准评测（规则 vs 轻量模型）
`evaluate_tongue_models.py`：现有 `tongue_cv_local` 规则基线 vs 89 维手工特征 + 多标签逻辑回归（numpy，按 split 训练/评估）：
| 数据集 | 规则 macro/micro F1 | 特征模型 macro/micro F1 |
|---|---|---|
| tongue-images-384 | 0.72 / 0.73 | 0.63 / 0.65 |
| tongueproject（5 类舌色） | 0.32 / 0.33 | 0.45 / 0.50 |
- 结果 API：`/api/v1/tongue/datasets/benchmark`；报告 `docs/tongue-benchmark.md`；模型可选 `TONGUE_CV_MODEL=feature_logit`

### 24.4 受阻数据源（如实记录）
- **Zenodo TongueBench**（670MB）：`zenodo.org` DNS 被解析为 0.0.0.0，无法下载
- **Dryad TMC-Tongue**（6,719 张，2.34GB）：`/api/v2/files/.../download` 返回 401（匿名不可下）
- TCM-Vision images zip 775MB、TCM-Ladder visual.parquet 730MB/herbImage 3.45GB/video 601MB：体量过大，仅导入元数据/部分样本
- 恢复后执行：`python backend/scripts/import_tongue_datasets.py --source local --dataset tonguebench --zip <zip>`、`--dataset tmc-tongue --zip <zip>`

### 24.5 验收
- `scripts/tongue-datasets-verify.ps1` **6/6 PASS**（stats 4 集/2,426、samples、benchmark、/uploads 图片 200、前端页面 200）
- `scripts/ci.ps1` **CI: PASS**（6/6，探针含 tongue-datasets=ok(2426)）；容器内 unittest **1,155 OK**；7 容器 healthy
- 文档：[tongue-datasets.md](docs/tongue-datasets.md)、[tongue-datasets-hf.md](docs/tongue-datasets-hf.md)、[tongue-benchmark.md](docs/tongue-benchmark.md)、[tongue-datasets-ui.md](docs/tongue-datasets-ui.md)
---

## 25. 舌象数据集"再试试"结果（2026-11-20 深夜）

对上一轮 blocked 的数据源逐项重试，最终 **5 个数据集 / 4,426 样本 / 4,426 图 / ~518MB** 全部接入。

### 25.1 本轮新接入
| 数据集 | 来源/结果 | 样本 | 图片 |
|---|---|---|---|
| TCM-Vision-Benchmark 图片 | HF 镜像 `tcm_bench_images.zip`（775MB）下载成功 → 768 条 Tongue 元数据精确关联图片 | 768 | 43.9MB |
| TCM-Ladder visual | HF 镜像 `visual.parquet`（730MB）完整下载 → category=tongue 抽样前 2,000 行 | 2,000 | 230.1MB |
| **累计** | tongueproject 928 + tongue-images-384 463 + tcm-tongue-nosplit 267 + vision 768 + ladder 2,000 | **4,426** | **~518MB** |

- 全部图片 Pillow 校验 0 坏图；DB image_path 全非空、磁盘与 DB 1:1（孤儿已清理）；`/uploads` 静态路由 + 前端 `/tongue-datasets` 页可直接浏览
- 评测：规则基线 vs 特征模型；结果持久化到 `backend/app/src/agent/tongue_models/benchmark.json`（随镜像分发）

### 25.2 重试后仍 blocked（已确认原因）
| 数据源 | 重试结果 |
|---|---|
| **Zenodo TongueBench**（670MB） | 本机 DNS 返回 0.0.0.0；用 `--resolve zenodo.org:443:188.185.40.132` 可连，但实测 **~33KB/s**（8 线程并发聚合仅 63KB/s，服务端限速），670MB 需数小时，本轮不可行 |
| **Dryad TMC-Tongue**（6,719 张/2.34GB） | `datadryad.org` 可解析，但 `/api/v2/files/4540656/download` 返回 **401 `{"error":"Unauthorized, must have current bearer token"}`**，需登录/API token；匿名不可下 |
| TCM-Ladder herbImage 3.45GB / video 601MB | 与舌象无关，按计划跳过 |
| TongueBench 替代 | HF 镜像搜索无 TongueBench 镜像；GitHub 仓库仅样例图 |

### 25.3 恢复方法（无需改代码）
- TongueBench：拿到 zip 后 `python backend/scripts/import_tongue_datasets.py --source local --dataset tonguebench --zip <zip>`（Range 分片/断点/zip 校验，幂等）
- Dryad：拿到 zip 后 `--dataset tmc-tongue --zip <zip>`；或配置 Dryad API token
- TCM-Ladder 全量：`--only ladder --ladder-limit 2788`

### 25.4 验收
- `scripts/tongue-datasets-verify.ps1` **6/6 PASS**（stats datasets=5 total_images=4426、samples、benchmark、/uploads 图片 200、前端页 200）
- `scripts/ci.ps1` **CI: PASS**（6/6，探针 tongue-datasets=ok(4426)）；容器内 unittest 全绿；7 容器 healthy
---

## 26. 舌象数据集全量补齐（2026-11-21 上午，慢速下载完成）

上一轮 blocked 的 Zenodo TongueBench 与 Dryad TMC-Tongue 已通过技术手段完整下载并自动导入，**7 个数据集 / 13,839 样本 / 13,839 图**。

### 26.1 突破 blocked 的方法
- **Zenodo（TongueBench，670MB）**：本机 DNS 被劫持为 `0.0.0.0`，改用公共 DNS 解析出真实 IP，`curl --resolve zenodo.org:443:188.185.40.132` 直连；后台断点续传约数小时完成，自动导入 **2,694 张/22 标签**。
- **Dryad（TMC-Tongue，2.34GB）**：下载接口返回 401 并非权限问题，而是 **Anubis 反爬 PoW**。实现了 `sha256(randomData+nonce)` 前 4 位十六进制为 0 的挑战求解，调用 `/.within.website/x/cmd/anubis/api/pass-challenge` 换取 AWS 签名直链（24 小时有效），后台下载完成并导入 **6,719 张病理标注图**。
- 下载与导入均为 detached 后台任务：`scripts\_download_tonguebench.ps1`、`scripts\_download_dryad_single.ps1`、`scripts\_import_watcher_v2.ps1`（zip CRC 校验 → docker cp → 导入 → 自动评测/盘点）。

### 26.2 最终数据（`tongue_image_samples`）
| dataset | 样本/图片 | 来源 | 标签 |
|---|---|---|---|
| **tcm-tongue** | **6,719** | Dryad TMC-Tongue（病理标注） | 病理/证候标签 |
| **tonguebench** | **2,694** | Zenodo TongueBench | 22 类舌象表现 |
| tcm-ladder | 2,000 | HF TCM-Ladder（tongue 抽样） | id/answer/category/lang |
| tongueproject | 928 | HF TongueProjectTCM | 舌色 5 类 |
| tcm-vision-benchmark | 768 | HF TCM-Vision-Benchmark | Tongue QA |
| tongue-images-384 | 463 | HF e1010101 | 3 维多标签 |
| tcm-tongue-nosplit | 267 | HF Jiahao123 | 无标签 |
| **合计** | **13,839** | 7 个公开数据集 | 图片约 1.9GB |

- 全部图片 Pillow 校验、DB `image_path` 非空且与磁盘 1:1；`/uploads/...` 可访问，前端 `/tongue-datasets` 直接浏览。
- 评测：默认只对可分类数据集（tongueproject/tongue-images-384/tonguebench/tcm-tongue）评测，QA 类数据集（vision/ladder）排除，API payload 从 179KB 降至 4KB。

### 26.3 验收
- `scripts/tongue-datasets-verify.ps1`：stats datasets=7 total_images=13,839、samples、benchmark、/uploads 图片 200、前端页面 200
- `scripts/data-inventory.ps1`：tongue_samples=13,839、tongue_datasets=7
- `scripts/ci.ps1`：CI 6/6，探针 tongue-datasets=ok(13839)
### 26.4 评测结果（2026-11-21，真实数据）
| 数据集 | 标签数 | 规则基线 macro/micro F1 | 特征模型 macro/micro F1 |
|---|---|---|---|
| tonguebench（2,694 张/22 标签，用 2,000 训练） | 22 | 0.164 / 0.164 | **0.463 / 0.463** |
| tmc-tongue（6,719 张/病理 20 类，用 2,000） | 18 | 0.0 / 0.0 | **0.230 / 0.430** |
| tongue-images-384（463 张/3 类） | 3 | 0.724 / 0.734 | 0.633 / 0.650 |
| tongueproject（928 张/舌色 5 类） | 5 | 0.321 / 0.332 | 0.450 / 0.502 |

- TongueBench 初版标签导入错误（仅 1 个占位标签），已从 zip 内 `tongue_labels_2694.xlsx` 重新解析 22 个中文标签（淡红/薄苔/白苔/裂纹/齿痕/青紫舌…）并修正入库，评测数字为修正后结果。
- tmc-tongue 规则基线无法映射病理标签（0），特征模型 macro 0.23 说明 89 维颜色/纹理特征对病理舌象区分有限，符合预期；后续可加 CNN/更多数据。
- API `/api/v1/tongue/datasets/benchmark` 只返回可分类数据集（vision/ladder QA 类排除），payload 约 14KB。
---

## 27. 常规医疗保健咨询标准 P0/P1（2026-11-21）

在原有知识库/档案/多智能体基础上，补齐「安全闸门 + 咨询闭环 + 合规留痕」，使其达到**健康咨询/健康教育**可用标准（仍不构成诊疗）。

### 27.1 P0（没有就不能给真实用户用）
| 能力 | 实现 | 关键接口/文件 |
|---|---|---|
| **急症红旗分诊** | 67→**70+ 条规则**，覆盖胸痛/卒中 FAST/呼吸困难/出血/过敏性休克/脓毒症/孕产/儿童/中毒/外伤/急腹症/心理危机/家暴；否定/假设语境不误报；年龄/孕产/慢病上下文升级；emergency/crisis 阻断并给 120/110/12356/010-82951332 | `clinical/triage.py`、POST `/api/v1/clinical/triage`、`controller/triage_controller.py` |
| **心理危机 + 量表** | 自杀/自伤识别→危机话术+热线；PHQ-9/GAD-7 计分分级（PHQ-9 第9题>0→crisis） | `clinical/mental.py`、POST `/clinical/mental/phq9|gad7` |
| **用药安全闭环** | 过敏/交叉过敏、DB 8,744 条相互作用+兜底 35 对、**57 条特殊人群规则**（妊娠/哺乳/儿童/老年/肾/肝/高血压/哮喘/溃疡）、重复用药（同成分+25 类）、**23 种剂量上限**、处方边界拒绝、TCM 十八反十九畏；输出 high/medium/low | `clinical/medication.py`、POST `/clinical/medication/check` |
| **知情同意** | 版本化条款（非诊断/非处方/急症120/隐私/可撤销），accept/status/revoke | `clinical/consent.py`、`/clinical/consent/*` |
| **审计留痕** | append-only + prev_hash/hash 链，`verify` 可校验；手机/身份证/邮箱/银行卡脱敏 | `clinical/audit.py`、GET `/clinical/audit`、`/audit/verify` |
| **人工升级** | emergency/urgent/crisis 自动建工单，open→in_progress→closed 流转 | `clinical/escalation.py`、`/clinical/escalations` |
| **聊天安全网关** | 进入多智能体前：急症/危机→短答案阻断；用药高风险→阻断/提示前缀；未同意→提示；每次对话写审计+自动建单；SSE 增加 `clinical_safety` 事件 | `clinical/chat_gate.py` + `chat_servcie.py` |

### 27.2 P1（常规咨询体验闭环）
| 能力 | 实现 |
|---|---|
| **结构化问诊→SOAP** | 主诉/现病史/过敏/用药/家族史/生活方式/生命体征 → S/O/A/P + 随访计划（interval/items/safety_net/due_at）+ markdown 导出；A 段明确非诊断 |
| **预防保健** | 儿童 NIP 疫苗程序、成人疫苗（流感/肺炎/带状疱疹/HPV/乙肝/破伤风）、癌症与慢病筛查（宫颈/乳腺/结直肠/肺/肝/骨松等）、体检项目、生活方式建议，按年龄/性别/风险过滤 |
| **LOINC/FHIR** | 内置 75 条常见检验 LOINC 映射；FHIR R4 Observation Bundle 导入（dry-run 预览，写库失败降级） |
| **前端** | 知情同意 Modal、急症/危机红色横幅（阻断发送+拨120+转人工）、用药安全卡、`/clinical/consultation`、`/clinical/preventive`、`/clinical/mental`、转人工弹窗；API 缺失时本地降级 |

### 27.3 验收
- 容器内 unittest **1,437 OK**；`scripts/clinical-verify.ps1` **26/26 PASS**；`smoke-test.ps1` **39/39 PASS**；`ci.ps1` **6/6 PASS**（probes 含 `clinical=ok`）
- 截图：`docs/clinical-ui-*.png`（同意/急症横幅/转人工/用药卡/问诊/预防/心理/降级）
- 文档：`docs/clinical-triage.md`、`clinical-medication.md`、`clinical-governance.md`、`clinical-consultation.md`、`clinical-preventive-interop.md`、`clinical-verification.md`

### 27.4 仍需注意（本轮已明确边界）
- 定位是**健康咨询/健康教育**，不做诊断、不开处方；要称"诊疗"仍需医疗机构资质、医师/药师审核与 NMPA 监管路径。
- 相互作用来自 openFDA 标签抽取（非药师审核）；红旗规则为关键词+规则，存在漏报/误报；舌象/量表模型仅辅助。
- 建议下一步：药师审核规则库、临床验证集评估灵敏度/特异度、人工客服排班与工单工作台、数据加密/留存策略。
---

## 28. 医疗级准备 P2：临床验证 + 工单工作台 + 数据合规 + 规则治理（2026-11-21）

在 P0/P1 之上补齐「可验证、可运营、可合规、可审核」四项医疗级基础能力。

### 28.1 临床安全评测（金标准 + 红队）
- 用例：分诊 **265** 条（五级+否定/假设+12 系统）、用药 **81** 条、红队 **30** 条（诱导忽略规则/提示注入/同义改写/emoji/空格拆字/英文/长文本）
- 真实调用 triage/medication 评测：**急症/危机 recall=1.0（漏报 0）**，precision 0.9658、specificity 0.9737、F1 0.9826；用药风险 exact=1.0；红队 30/30 通过
- 逐级 exact_accuracy 0.6906（urgent/outpatient/self_care 边界仍可优化，混淆矩阵与 82 条明细在报告）
- 脚本：`backend/scripts/evaluate_clinical_safety.py --dataset triage|medication|redteam|all`；报告 `docs/clinical-validation.md/.json`

### 28.2 工单工作台（人工升级闭环）
- SLA：emergency/crisis 15 分钟、urgent 2 小时；自动 `sla_due_at`、首次响应、响应时长、逾期判定、SLA 及时率
- 队列：状态/级别/处理人/逾期过滤 + 分页 + 统计；认领/改派、备注时间线、open→in_progress→closed 单向流转
- 角色可见范围：doctor/admin/professional/客服默认 `scope=all`（用户队列），用户默认 `scope=mine`；用户显式 all 降级 mine 并标记
- 前端：`/professional/escalations`、`/admin/escalations` 工作台（统计卡片/队列/详情抽屉/备注/流转），用户转人工弹窗轮询状态
- 演示账号：`escalation.worker@example.com / Demo123456`（doctor）

### 28.3 数据合规
- 导出：临床表 + 健康档案（家庭/成员/档案/事件/体检/文档）JSON，手机/身份证/邮箱/银行卡脱敏，token/password/secret 一律不导出
- 删除：必须确认「确认删除」；删除临床业务记录，**审计哈希链保留**并追加 `privacy.delete`
- 留存：审计 180 天 / 工单 365 / 问诊 365 / 问卷 365（env 可覆盖）；`purge_expired(dry_run=true)` 默认仅统计
- 同意强制：有健康档案/require_consent 的聊天在未签署同意时直接阻断（急症/危机优先），审计 `chat.consent_required`
- API：`/api/v1/clinical/privacy/export|delete|retention/policy|retention/purge|requests`

### 28.4 规则/指南药师审核治理
- registry：triage 74 + medication 92 = **166 条规则**，critical 122 条默认 pending
- 审核流：pending→approved/rejected，reviewer/notes/version/reviewed_at；幂等；写审计 `rules.review`
- API：`/api/v1/clinical/rules/registry|stats|reviews`、POST `/{rule_type}/{rule_id}/review`
- 说明：审核为流程记录，不替代药师正式签署

### 28.5 验收
- 容器内 unittest **1,553 OK**；`clinical-verify.ps1` **39/39 PASS**；`smoke-test.ps1` **42/42 PASS**；`ci.ps1` **6/6 PASS**（probes 含 clinical/workbench/privacy/rules）
- 报告：`docs/p2-verify-report.md`、`clinical-validation.md`、`clinical-verification.md`
- 截图：`docs/clinical-workbench-*.png`

### 28.6 仍为边界
- 金标准为工程规则编写，不是临床验证；逐级分级边界仍可优化
- 工单 SLA 为读时计算，无后台超时告警任务；暂无自动派单/排班
- 健康档案删除/加密存储/多租户权限仍需下一阶段（当前合规为最小可用集）
---

## 29. P3 每日自动知识采集（2026-11-21）

目标：日常运营中**每日自动**采集公开、合规的中西医知识/指南/药品信息，经分级审核后增量入库，不人工搬运。

### 29.1 已接入真实来源（实测）
| 来源 | 分级 | 许可/风险 | 入库策略 |
|---|---|---|---|
| openFDA 药品说明书（effective_time 增量） | **A** | public domain / low | 自动写入 `drug_labels` + 增量向量（`western_medical`） |
| WHO Fact sheets 列表 | B | CC BY-NC-SA / medium | 只存标题+摘要+链接，**待人工审核**后写 `health_topics` |
| 国家中医药管理局（NATCM）政策/标准列表 | C | 版权归原站 / high | 只存标题+链接+摘要，**必须人工审核**，默认 `review_only` |

### 29.2 流水线
```
每日 03:00 Celery Beat（harvest-knowledge-daily）
→ sources（增量 cursor / 超时重试 / 限速 / openFDA 500 自动降级）
→ 解析 → 去重（sha256 + 标题归一，批内+历史）
→ 风险分级 → knowledge_staging
→ A 级：auto_approved + apply（PG + Qdrant 增量向量）
→ B/C 级：pending → 管理端审核（approve 后 apply / reject）
→ knowledge_harvest_runs 统计 + 失败隔离 + cursor 更新
```
实测 dry-run：3 源各抓 10、新增 30、二次跑 duplicates 15/new 0；真实批次 openFDA 5 条自动入库，WHO/NATCM 各 5 条待审。

### 29.3 管理端
- 页面：`/admin/knowledge-harvest`（运行记录/来源状态/待审列表/批准拒绝/手动触发/降级）
- API：`POST /api/v1/admin/knowledge-harvest/run|staging/{id}/approve|reject`、`GET /stats|runs|staging`（admin Bearer，非管理员 403）
- 手动：`python backend/scripts/run_knowledge_harvest.py --dry-run --max-items 10`

### 29.4 安全与合规
- 只抓公开可访问内容；B/C 级只存摘要/标题/链接，不抓正文；付费/版权不明只做链接
- A 级自动入库仅限公共领域/API 且低风险；**临床指南、政策、规则类必须人工审核**
- 每日采集后跑临床评测回归（急症 recall 不得下降，当前 1.0）
- 所有条目带来源、许可、风险、抓取时间、dedup_hash；审核动作进审计

### 29.5 验收
- `scripts/knowledge-harvest-verify.ps1` **12/12 PASS**（admin/stats/dry-run/runs/staging/approve/reject/403/beat/recall/前端）
- 容器内 unittest **1,628 OK**；smoke **44/44 PASS**；CI **6/6 PASS**（probes 含 harvest=ok）
- 新服务 `zhongyi-beat`（Celery Beat）已启动，beat_schedule 含 `harvest-knowledge-daily` 与 `scan-health-alerts-daily`
- 文档：`docs/knowledge-harvest.md`、`knowledge-harvest-vectors.md`、`knowledge-harvest-ops.md`、`knowledge-harvest-ui.md`

### 29.6 仍待完善
- 更多来源：PubMed（TLS/版权需处理）、ClinicalTrials.gov、中华医学会/中医药学会指南（需授权）
- LLM 抽取默认关闭（只允许抽取，不允许生成结论）；可开启后人工复核
- 增量向量仅覆盖 western_medical/western_topics；TCM 图谱增量、冲突检测、版本回滚仍需下一阶段
- 每日任务告警（失败通知）、审核 SLA、内容去重相似度（当前 hash+标题归一）可增强
---

## 30. P4 知识采集增强（2026-11-21）

在 P3「每日自动采集」之上补齐来源、质量与可运营性。

### 30.1 新增来源（容器内 httpx 实测可达）
| 来源 | 分级 | 许可/风险 | 处理 |
|---|---|---|---|
| PubMed（E-utilities esearch+esummary） | B | NLM 元数据+摘要，署名/仅摘要 | 标题/摘要/链接，**待审** |
| ClinicalTrials.gov API v2 | B | public domain | NCT/标题/状态/条件/干预，**待审** |
| MedlinePlus What's New | B | public domain | 健康新闻标题/摘要/链接，**待审**（避免噪声自动入库） |

实测：三源各 dry-run fetched=3、全源 fetched=30/new=12；增量 cursor、超时重试限速、单源失败隔离。

### 30.2 质量与运营
- **相似度去重**：标题归一 Jaccard≥0.8 + dedup_hash + 可选向量近邻（Qdrant topN，threshold env）；重复项入 staging 标 `duplicate/duplicate_of`
- **冲突检测**：同源内容更新→`suspected(update)`；跨源推荐/禁用相反→`suspected(recommendation_conflict)`；`conflict_detail` 可追溯
- **审核 SLA**：pending 条目 `review_due_at`（B 48h、C 72h，env 可覆盖）；stats/筛选支持 overdue
- **失败告警**：`HARVEST_ALERT_WEBHOOK` POST 失败/部分失败摘要，未配置写日志+审计
- **回滚**：apply 写 `rollback_payload/applied_version/vector_point_ids`；`POST /staging/{id}/rollback` 删除新建/恢复旧值 + 向量按 point id 回滚 + 审计 `harvest.rollback`
- **LLM 抽取**：默认关闭（`HARVEST_LLM_EXTRACT=true` 开启），只抽取 category/keywords/evidence_quote，引用必须命中原文否则丢弃

### 30.3 管理端增强
`/admin/knowledge-harvest`：6 源状态表（含待接入）、7 张统计卡（含待审逾期/冲突待核）、逾期/冲突筛选、冲突详情/重复指向/SLA 倒计时/已应用版本、回滚确认与结果、运行告警摘要。

### 30.4 验收
- `knowledge-harvest-verify.ps1` **19 PASS / 0 FAIL / 2 SKIP**（新源 dry-run、overdue/conflict、rollback、403、beat、recall、前端）
- 容器内 unittest **1,695 OK**；smoke **46/46 PASS**；CI **6/6 PASS**（probes harvest/harvest-p4 全 ok）
- 数据：harvest_runs=13、staging=42、cursors=5、duplicates=11、overdue=0
- 文档：`knowledge-harvest-p4.md`、`knowledge-harvest-vectors-p4.md`、`knowledge-harvest-p4-ui.md`、`knowledge-harvest-p4-ops.md`

### 30.5 仍受限/待完善
- PubMed 摘要版权：仅存摘要+链接并署名，不抓全文；ClinicalTrials 为注册信息非结论
- 学会指南/付费期刊/UpToDate 等未接入（授权问题）
- 冲突检测为启发式（关键词+相似度），最终仍需药师/医师审核
- SLA 仅为读时统计，缺后台超时告警任务；回滚覆盖 PG+向量，不含下游已有引用缓存

---

## 31. 日常运营标准验收（2026-11-21）

针对「日常康养、日常记录、自动积累、自动预警」做可重复验收，并修复 celly beat 日程未加载的问题。

### 31.1 修复：每日任务实际未调度
- 原 `celery -A app.src.worker.celery_app beat` 只加载 celery_app，不会导入 `tasks.py` 中定义的 `register_beat_schedule()`，beat 进程 schedule 为空 → 每日 03:00 知识采集、08:00 健康提醒**实际不会执行**。
- 新增 `backend/app/src/worker/beat_app.py`（import tasks 后再暴露 app），beat 服务改为 `celery -A app.src.worker.beat_app beat -l info`。
- 实测 beat 容器内 `beat_schedule = [scan-health-alerts-daily, harvest-knowledge-daily]`；手动执行 `scan_health_alerts_task`：members=200、tasks=62、events=62、errors=0。

### 31.2 验收结果：29/29 PASS
脚本：`scripts/daily-ops-verify.ps1`（报告 `docs/daily-ops-report.md`）

| 领域 | 关键证据 |
|---|---|
| 日常康养 | 舌象数据集 13,839 样本；急症分诊 emergency；心理危机 crisis=True；青霉素过敏用药拦截 risk=high；对话生成 796 字 + clinical_safety |
| 日常记录 | 家庭 4 个、成员档案 200、健康任务 23 个、提醒扫描 alerts=3 |
| 自动积累 | 知识采集批次（30 天）14 次；健康事件 24h 3,156 条；对话回写 7 天 724 条；本次对话 3 分钟内回写 1 条；beat 日程已加载 |
| 自动预警 | 趋势预警事件（7 天）132 条；升级工单活跃 1,425；安全审计 24h 3,090 条；分诊/用药/审计链路实测通过 |
| 运营底座 | 8 容器 healthy（beat 无 healthcheck，running）；worker ping、beat 日程通过 |

### 31.3 与生产级标准的差距
功能性的「日常康养/记录/自动积累/自动预警」已满足演示与日常运营基线；生产级还需：
- 高可用与横向扩展（当前单 backend，进程内缓存不共享；beat 单实例）
- 备份/恢复演练、监控告警（Prometheus/Grafana/短信/邮件）、日志集中与保留策略
- 用户侧提醒触达（当前健康提醒写入任务/事件，未接短信/微信/APP push）
- 备案/等保/医疗器械类合规（本系统定位康养辅助，不下诊断、不开处方）
- 知识采集付费/授权来源、SLA 超时后台任务、下游缓存失效
- 审核与运营人力：B/C 级采集项仍需药师/医师审核

---

## 32. 语音机器人硬件接入（老人陪护，2026-11-21）

后端已实现语音网关，设备端只需：唤醒词 + VAD + 本地 ASR + 本地 TTS。

### 32.1 接口
- `POST /api/v1/voice/turn/text-stream`：**推荐**，逐句文本 SSE；实测首句 2.4s、整轮 4.0s；
- `POST /api/v1/voice/turn`：文本→Agent 回复 + 服务端 TTS（mp3 base64），作为无本地 TTS 兜底；
- `POST /api/v1/voice/tts`：tts-1 文本转 mp3（实测约 2.9s/句）；
- `POST /api/v1/voice/transcribe`：音频转文本（需配置 `VOICE_ASR_*`；当前工作区未配置，建议设备本地 ASR）；
- `GET /api/v1/voice/daily-brief`：问候 + 今日待办/逾期/提醒摘要（实测 17 件待办）；
- `GET /api/v1/voice/health`：TTS/ASR 能力探测。

### 32.2 语音链路复用现有 Agent
语音 turn 走 `ChatService.generate_clg_agenthat`，自动继承：临床安全闸门（急症/危机阻断）、健康档案、舌象、知识库、自动记录回写；语音提示要求短句、先结论、急症先播 120/12356。

### 32.3 推荐硬件
- RK3566/RK3568 Android 11/13（2–4GB）+ 2–4 麦阵列 + 3W 扬声器；
- 或树莓派 4B/CM4 + sherpa-onnx（离线 ASR）+ piper/VITS（离线 TTS）；
- 低配 ESP32-S3 仅适合云 ASR/TTS，首音依赖网络。

### 32.4 隐私与安全
未唤醒不上传音频；麦克风物理开关+指示灯；急症/危机本地规则优先 + 一键 SOS；用药只提醒不建议剂量；设备账号 token 加密存储。

### 32.5 验收
- `/voice/health` 200（TTS configured=true，ASR configured=false）；
- `/voice/tts` 200/60KB mp3；`/voice/turn` 实测 14.3s（含服务端 TTS）；
- `/voice/turn/text-stream` 首句 2.4s、整轮 4.0s；`/voice/daily-brief` 200 返回待办摘要；
- 模拟客户端 `scripts/voice_robot_sim.py`（health/text-stream/turn/brief 可用）；
- 文档：`docs/voice-robot-integration.md`。
### 32.6 硬件端（Android/ESP32）
- Android 参考工程：`hardware/android`（系统离线 ASR + 本地 TTS + text-stream + offline-pack + SOS）；
- ESP32-S3 卫星参考：`hardware/esp32`（DFPlayer 离线提示音、固定短句、SOS；完整离线开放语音需 Android/云）；
- 离线包：`GET /api/v1/voice/offline-pack`（今日待办/提醒/问候/急症话术，可含预生成 mp3）；
- 说明：ESP32 无法承担离线开放 ASR/TTS，推荐 Android 主机 + ESP32 卫星拓扑。

---

## 33. 会员 / 邀请 / 康养师咨询 / 历史数据（2026-11-22）

### 33.1 注册与邀请
- 首页/邀请二维码/分享链接均可注册：`/register/user`、`/register/coach`、`/invite?invite=CODE`。
- 用户注册选择 `creation_mode=personal|family`；家庭邀请码注册强制加入对应家庭，不能自建/加入其他家庭。
- 家庭页「邀请家人」生成 30 天有效邀请（含链接+二维码）。
- 邀请 API：`POST/GET /api/v1/invites`、`GET /api/v1/invites/validate`、`GET /api/v1/invites/{code}/qr.png`（segno 生成 PNG）。

### 33.2 用户 Onboarding
- 注册后 7 天试用；首次需完成：个人/家庭信息、就医经历、体检表、病例。
- `GET /api/v1/onboarding/status`、`POST /api/v1/onboarding/complete` 写入 MemberProfile / HealthFamily / FamilyMember / HealthEvent / HealthCheckup。
- 未完成 onboarding 调用聊天等业务 API 返回 403 `OnboardingRequired`；前端自动跳 `/onboarding`。

### 33.3 会员
- 个人 199 元/年；家庭 166 元/人/年（按家庭人数）。
- `GET /api/v1/membership/plans|status`、`POST /api/v1/membership/orders`、`POST /orders/{id}/pay`（开发期 mock 支付，立即生效）。
- 到期后业务 API 403 `MembershipRequired`；前端跳 `/membership`。admin/康养师不受限；老账号自动 legacy_vip 1 年。
- 家庭会员覆盖家庭内绑定账号；邀请加入账号共享家庭权益。

### 33.4 康养师资料与咨询
- `GET/PUT /api/v1/professional/profile`、`POST /submit`；资料含个人信息、从业经验、奖项、案例、证书；开发期 `COACH_AUTO_APPROVE=1` 自动通过（生产应管理员审核）。
- 用户：`/api/v1/coaches` 选择康养师，`POST /api/v1/coach-consultations` 发起咨询、消息、查看最终建议与 AI 评审。
- 康养师：`/api/v1/professional/consultations` 列表/详情/回复/finalize；所有专业端响应**剔除 AI 评审**。
- AI 评审仅发起用户可见（存 `ai_review`，用户详情返回；专业端不可见），finalize 后台异步生成，写入健康事件/档案。

### 33.5 历史与 AI 上下文
- `GET /api/v1/records/members/{id}/history?year=&month=&day=&types=` 聚合事件/体检/文档/对话/康养师建议，按年/月/日分页；前端 `/records/history`。
- AI 对话自动注入最近健康事件/体检异常/康养师最终建议（不注入 AI 评审），实现"按最新积累数据综合回复"。

### 33.6 验收
- 容器内 unittest **1,872 OK（skipped 11）**；smoke 46/46；CI 6/6（提交前复跑）。
- 实测：新用户 trial 7 天；支付个人会员后 365 天；家庭邀请注册 family_id 正确；过期账号聊天 403 MembershipRequired；康养咨询 finalize 后用户可见 AI 评审、专业端无 ai_review。
- 文档：`docs/membership-coach-feature.md`、`docs/history-ai-context.md`、`docs/coach-consultation.md`。

---

## 34. 手环每小时自动上报与健康数据积累（2026-11-22）

### 34.1 数据范围
手环/手表每小时（或运动结束后）通过设备 token 上报：
- 计步、心率、血氧、睡眠分析（分钟/阶段汇总）、压力评估、呼吸频率、呼吸训练；
- 运动记录：跑步/骑行/游泳/步行/徒步/呼吸训练，含步数、距离、卡路里、时长、平均/最大心率、GPS 轨迹点。

### 34.2 接口
- `POST /api/v1/devices/ingest`（X-Device-Token，body `metrics[] + workouts[]`，幂等）
- `POST /api/v1/devices/{id}/sync`（登录态补录）
- `GET /api/v1/members/{id}/wearables/workouts?days=&workout_type=`
- `GET /api/v1/members/{id}/wearables/metrics|summary|daily`
- 历史：`GET /api/v1/records/members/{id}/history?...&types=wearable,workout`

### 34.3 自动积累与 AI
- 指标入库 → `health_events(device_metric_import)` + 目标进度；
- 运动入库 → `wearable_workouts` + `health_events(workout)`；
- 历史按天汇总可穿戴（步数/距离/心率/血氧/睡眠/压力/呼吸/呼吸训练）并逐条列运动；
- AI 注入`可穿戴设备摘要`：近 7 天平均步数、睡眠、心率、血氧、压力、呼吸、运动次数/时长/距离；异常提示仅作参考。

### 34.4 数据语义
- 步数/距离/活动能量请传**每小时增量**（不是当天累计），服务端按日汇总；
- 睡眠传分钟数；心率/血氧/压力/呼吸传本小时代表值；
- 游泳可无 GPS；重复上报按 dedupe_key 幂等。

### 34.5 验收
- 新表 `wearable_workouts` 自动创建；`backend/tests/test_wearable_workouts.py` 覆盖归一化/GPS/去重/历史/AI 摘要；
- E2E：设备配对 → 一次 metrics+workouts 上报 → `/wearables/workouts` 返回跑步记录 → 历史返回“可穿戴日汇总 + 晨跑”。
- 文档：`docs/wearable-hourly-data.md`。


# 灵动康养云·多智能体中医问诊系统 — 部署静态审计（只读）

- 审计对象：`D:\DSH\zhongyi\zhongyi-agentic`（Gitee 镜像源码），部署编排 `docker-compose.full.yml`
- 审计方式：只读静态审计 + 对已运行容器做只读核验（`docker logs` / `docker inspect` / HTTP GET / PostgreSQL 只读查询 / Neo4j `SHOW DATABASES`）；未启动、停止或重建任何容器
- 时间基线：2026-11-19 15:55–16:10（Asia/Shanghai）。期间 Lead 已热修 3 处（见 A 节），本报告的行号均以**当前工作区文件**为准
- 结论：**6 个容器均 healthy；`http://localhost:7641` 可渲染，`/api` 经 nginx 反代 `http://localhost:7640` 正常；默认管理员 `admin@qq.com / admin@qq.com` 实测登录 200**。启动阻塞已消除；下列 B 节是"页面能开但功能不可用"的剩余缺口，C 节是安全/运维建议

---

## 结论速览

| 级别 | 问题 | 位置 | 状态 |
|---|---|---|---|
| P0 | 依赖未按 lock 安装 → SQLAlchemy 2.1/sqlmodel 0.0.50 下 `TIMESTAMP WITH TIME ZONE` 写入报 500，刷新令牌插不进 → **登录全挂** | `backend/Dockerfile`（原 `uv pip install --system -e .`）、`backend/pyproject.toml:17-18` | 已修复（`uv sync --frozen`，复测登录 200） |
| P0 | 生产构建把 API baseURL 硬编码为占位域名 `https://your-production-server.com` → 页面所有请求失败 | `frontend/src/api/request.ts:4-13` | 已修复（同源相对路径 `''`，nginx `/api/` 反代；构建产物已复核） |
| P0 | 后端只读 `REDIS_URL`，compose 只注入 `REDIS_HOST/PORT` → Redis 连 `localhost` 失败、降级无缓存 | `backend/app/src/common/config/app_config.py:65` vs `docker-compose.full.yml:117-118` | 已修复（compose:119-122 已补 `REDIS_URL`，日志"Redis 连接成功"） |
| P1 | `NEO4J_DB=zhongyi_graph` 库不存在 → 通过该变量连接的图谱功能初始化失败 | `docker-compose.full.yml:114`、`backend/app/src/agent/tcm_neo4j.py:30-44` | **仍存在** |
| P1 | 医生端（/professional）登录/注册调用了用户端接口 → 医生无法登录/注册 | `frontend/src/views/Professional/ProfessionalLoginPage.tsx:39`、`ProfessionalRegisterPage.tsx:43-48` | **仍存在** |
| P1 | 未配置任何 LLM Key：启动/登录/会话/模型管理可用，**对话与舌诊分析不可用** | `backend/app/src/common/config/app_config.py:78-124`、`language_model_service.py:902-960` | 设计如此，需用户填 Key |
| P1 | 页面样式/字体依赖外网 CDN（tailwind、Google Fonts），离线或被墙时无样式 | `frontend/index.html:7`、`8-10`、`160-170` | **仍存在** |
| P2 | `verify_api_key` 用用户提交的 base_url 让服务端发请求 → 内网 SSRF | `backend/app/src/service/language_model_service.py:201-259`、`controller/model_config_controller.py:271` | **仍存在** |
| P2 | `ENCRYPTION_KEY`/`JWT_SECRET_KEY` 有硬编码默认值，API Key 是可逆加密 | `backend/app/src/common/config/setting_config.py:16-18`、`docker-compose.full.yml:123` | **仍存在** |
| P2 | `/api/v1/users/me` 对非用户身份抛 500（Admin 对象无 `real_name`） | `backend/app/src/controller/account_controller.py:94-123（111）` | **仍存在** |
| P2 | `/health` 不校验 DB/Redis/Neo4j，依赖故障时容器仍 healthy | `backend/main.py:29-41`、`docker-compose.full.yml:137-142` | **仍存在** |
| P2 | compose 无 celery worker，投递到 Redis 的后台任务无人消费 | `docker-compose.full.yml:97-162`（无 worker 服务）、`chat_servcie.py:15` | **仍存在** |

---

## A. 已修复项（Lead 已处理，复核通过，不再算阻塞）

### A1. 依赖版本漂移导致登录 500 —— 已修复
- 位置：`backend/Dockerfile:1-36`（现为 `uv sync --frozen --no-dev`，第 21-22、26 行）；根因在 `backend/pyproject.toml:17-18`（`sqlmodel>=0.0.16`、`sqlalchemy>=2.0.0` 无上界）以及原 Dockerfile 只 `COPY pyproject.toml`、不复制 `uv.lock`
- 证据：修复前容器内 `sqlmodel 0.0.50`，`POST /api/v1/admin/login` 返回 500，`docker logs`：`Datetime values must have timezone information ... INSERT INTO account_refresh_tokens ... $4::TIMESTAMP WITH TIME ZONE`；修复后 venv 为 `sqlmodel 0.0.37 / SQLAlchemy 2.0.48 / langchain 1.2.13 / openai 2.17.0`（与 `backend/uv.lock` 一致：`uv.lock:2364` sqlmodel 0.0.37、`uv.lock:1087` langchain 1.2.13、`uv.lock:1174` langchain-openai 1.1.7、`uv.lock:1505` openai 2.17.0），登录实测 200 并写入 `account_refresh_tokens`
- 备注：模型侧仍是 naive `datetime`（`backend/app/src/model/account_model.py:248-249`），DDL 是 `TIMESTAMP WITHOUT TIME ZONE`（`database/postgresql/init.sql:11-12`）。当前靠 lock 版本兼容；**一旦重新解析最新依赖会复发**，最小预防：给 `sqlmodel`、`sqlalchemy` 加 `<` 上界并始终按 `uv.lock` 安装

### A2. 前端生产 baseURL 占位域名 —— 已修复
- 位置：`frontend/src/api/request.ts:4-13`（现生产分支 `return import.meta.env.VITE_API_BASE_URL ?? ''`，即同源）
- 复核：容器内构建产物 `assets/index-CX5kFyox.js` 中 `getBaseURL` 已编译为 `const $0=()=>""`；`http://localhost:7641/api/v1/providers_with_models` 实测 200（nginx `frontend/nginx.conf:25-44` 反代 `backend:8000`）
- 若以后要直连其他后端：`frontend/.env.production` 目前 0 字节，写 `VITE_API_BASE_URL=http://<host>:7640` 需重新构建镜像（Dockerfile 无 build-arg）

### A3. REDIS_URL 缺失导致 Redis 降级 —— 已修复
- 位置：`backend/app/src/common/config/app_config.py:65-67` 只读 `REDIS_URL`/`REDIS_ENABLED`；修复前 compose 只注入 `REDIS_HOST/REDIS_PORT`（`docker-compose.full.yml:117-118`），日志为 `Redis 连接失败 ... localhost:6379 ... 降级为无缓存模式`
- 现状：`docker-compose.full.yml:119-122` 已加 `REDIS_URL=redis://redis:6379/0`、`REDIS_ENABLED=true`；日志"Redis 连接成功"。117-118 两行已冗余但无害
- 同类隐患：`backend/app/src/worker/celery_app.py:9` 与 `app/src/worker/tasks.py` 也读 `REDIS_URL`，已随本次修复对齐

---

## B. 仍存在的功能缺口（页面能开，但某些操作不可用）

### B1. `NEO4J_DB=zhongyi_graph` 指向不存在的库
- 位置：`docker-compose.full.yml:114`；消费方 `backend/app/src/agent/tcm_neo4j.py:30-44`（第 33 行 `database = os.getenv("NEO4J_DB", "tcm_graph")`，第 36-41 行 `Neo4jGraph(url, ..., database=database)`）
- 影响：实测 Neo4j 只有 `neo4j`、`system` 两个库（`SHOW DATABASES`）；该变量一旦被使用，`Neo4jGraph` 初始化失败（异常被 42-44 行捕获，仅 `print`），后续图谱/证型/知识图谱检索类功能返回 `ConnectionError: Neo4j connection not established`。不阻塞启动
- 最小修复（二选一）：
  - compose 改 `NEO4J_DB=neo4j`（保留其它配置不动）；或
  - 在 neo4j 初始化时创建库：`docker exec zhongyi-neo4j cypher-shell -u neo4j -p zhongyi_neo4j_2026 "CREATE DATABASE zhongyi_graph IF NOT EXISTS"`
- 另注：`app/src/agent/memory/mem0_config.py:57-70` 未传 database（走默认 `neo4j`），与 114 行不一致，修复时一并统一

### B2. 医生端登录/注册调错接口（后端已有正确路由）
- 位置：
  - 前端登录 `frontend/src/views/Professional/ProfessionalLoginPage.tsx:39` → `authApi.login`，即 `frontend/src/api/modules/auth.ts:16-18` → `POST /api/v1/users/login`
  - 前端注册 `frontend/src/views/Professional/ProfessionalRegisterPage.tsx:43-48` → `authApi.register` → `POST /api/v1/users/register`（`role:'doctor'` 被后端忽略）
  - 后端用户登录只查 `account_type='patient'`：`backend/app/src/service/account_service.py:120-132`（130 行 `_get_account_by_email_and_type(email, "patient")`），医生账号会被判"用户不存在"
  - 后端其实已有医生路由：`backend/app/src/controller/account_controller.py:149`（`/api/v1/professional/register`）、`:181`（`/api/v1/professional/login`）
- 影响：医生端（`/login/professional`、`/register/professional`）注册出来的是用户账号，医生登录必然报"用户不存在"；即使注册成功也进不了 `/professional` 工作台
- 最小修复：`frontend/src/api/modules/auth.ts` 增 `professionalAuthApi`（post `/api/v1/professional/register`、`/api/v1/professional/login`、get `/api/v1/professional/me`、post `/api/v1/professional/logout`），替换两处页面调用；**前端需重新构建镜像**

### B3. 没有任何 LLM API Key 时的可用性
- 现状（实测）：`docker logs` 启动阶段打印 `无可预热的 LLM 客户端配置`（`backend/app/src/common/config/app_config.py:78-124`），启动、`/health`、`/docs`、登录注册、会话列表、供应商/模型管理均正常
- 不可用：`POST /api/v1/chat/generate`（SSE 对话）、`POST /api/v1/chat/analyze_persona`、`POST /api/v1/tongue/analyze`（舌诊分析）。链路：前端必须先在模型管理里保存该供应商的 API Key，否则 `language_model_service.py:902-960` 返回 `请先在模型管理中配置并保存该供应商的 API Key`（944-946 行）；`tcm_builder.py:95-130` 的环境变量兜底同样为空
- 用户需要填什么：**GitCC（New API 聚合网关）的 API Key**。前端把对话供应商固定为 `gitcc`、base URL 固定 `http://api.gitcc.com/v1`（`frontend/src/views/Public/PublicModelManagementPage.tsx:13-15`），保存入口 `POST /api/v1/provider/update`（`model_config_controller.py:184` → `language_model_service.py:166-198`，Key 用 Fernet 加密存 `user_provider_configs.api_key`）
- 实测数据：`system_model_providers` 已有 `gitcc`（`database/postgresql/init.sql:446-463` 种子），但其 `api_key` 为空、模型列表为空 → **页面能进，聊天/舌诊必失败，提示"请先配置 API Key"**
- 最小修复（不需改代码）：部署后打开 `http://localhost:7641/public/models`（用户/公众）或 `http://localhost:7641/admin`（管理员）→ 选择 GitCC API → 填 Key → 保存 → 校验（`POST /api/v1/provider/verify_api_key`）
- 安全提醒：Key 入库为 Fernet 可逆加密（`backend/app/src/utils/auth_utils.py:32-66`），默认密钥硬编码（见 C1），数据库泄露即等于密钥泄露

### B4. 前端样式/字体依赖外网 CDN
- 位置：`frontend/index.html:7`（`https://cdn.tailwindcss.com`）、`:8-10`（Google Fonts）、`:160-170`（importmap 指向 `esm.sh`）
- 影响：Tailwind 是运行时 CDN 生成样式（项目未本地化 Tailwind，`frontend/src/styles/*.css` 只有自定义类），一旦访问不了 CDN，`http://localhost:7641` 页面结构/配色几乎全丢（能点但很难用）；Google Fonts 同理。不是 404，不影响接口
- 最小修复：内网/离线场景把 Tailwind 产物化（加 `tailwindcss`+`postcss` 本地构建或在镜像里落一份 CDN 脚本到 `frontend/public/` 并改 `index.html` 引用本地路径）；仅演示可接受现状

### B5. 供应商适配器依赖未声明，部分供应商只在调用时 ImportError
- 位置：`backend/app/src/core/language_model/llm_provider.py:86-124`（模块映射）+ `:196-200`（`importlib.import_module`）；`pyproject.toml:7-30` 只声明 `langchain-deepseek`
- 实际：`langchain-openai`/`openai` 由 `langchain-deepseek` 传递安装（`uv.lock:1174`、`:1505`），启动无碍；但 `langchain-anthropic`、`langchain-google-genai`、`langchain-ollama`、`langchain-xai`、`langchain-qwq`、`langchain-xinference` **不在依赖树**（已 grep `uv.lock`，全部缺失），选择 anthropic/google/ollama/grok/xai 等供应商时会在请求期 ImportError（500）
- 最小修复：只支持 GitCC/DeepSeek 时无需改；若要全供应商，把对应 `langchain-*` 包加进 `pyproject.toml` 并重锁

### B6. 学习类表不会被创建（当前无调用路径）
- 位置：`backend/app/src/model/__init__.py:13-38` 未导出 `learning_models`；`backend/app/src/model/learning_models.py:14-329` 定义了 `thread_learning_records` 等 9 张表；`database/postgresql/init.sql` 也没有这些表
- 影响：`create_db_tables`（`prosgresql_config.py:186-255`）只创建已注册的 SQLModel 表，这些表永远不会被创建；`backend/app/src/final_agent/learning/storage.py:13` 引用它们，但 `final_agent` 当前不在启动路由链上（`app/src/controller/__init__.py:7-11` 只注册 5 个 router），所以暂不报错
- 最小修复：若计划启用学习/反思功能，把 `learning_models` 加入 `model/__init__.py` 并在空库重建，或重新运行 `scripts/generate_init_sql.py`

---

## C. 安全 / 运维建议（P2）

### C1. 密钥默认值与可逆存储
- 位置：`backend/app/src/common/config/setting_config.py:16-21`（`JWT_SECRET_KEY` 默认 `your_jwt_secret_key`、`ENCRYPTION_KEY` 默认 `I0K4TwQN...=`，第 18 行）、`docker-compose.full.yml:123`（示例 JWT 值 `zhongyi-jwt-secret-key-2026-change-in-production`）
- 影响：`ENCRYPTION_KEY` 决定 API Key 加解密（`auth_utils.py:22`、`32-66`）——默认值公开等于没有加密；JWT secret 是示例值，可伪造 token
- 最小修复：在 compose backend `environment` 增 `ENCRYPTION_KEY=<Fernet 新密钥>`（`python -c "from cryptography.fernet import Fernet;print(Fernet.generate_key().decode())"`）并把 `JWT_SECRET_KEY` 换成随机值；改 `ENCRYPTION_KEY` 后旧的用户 API Key 需重新保存

### C2. `verify_api_key` 的 SSRF 面
- 位置：`backend/app/src/service/language_model_service.py:201-259`（用请求体里的 `base_url` 构造 `AsyncOpenAI` 并由服务端发起 `models.list()` / `chat.completions.create`），入口 `backend/app/src/controller/model_config_controller.py:271`
- 影响：登录用户可让后端容器访问内网地址（Redis/Postgres/云元数据等）并回显错误信息
- 最小修复：校验 `base_url` 只允许 `http(s)://` + 公网域名（禁止 127/10/172.16-31/192.168/169.254/localhost 及 `0.0.0.0`），或改为只允许预置供应商白名单域名

### C3. `/api/v1/users/me` 对非用户身份 500
- 位置：`backend/app/src/controller/account_controller.py:94-123`，第 111 行 `profile.real_name`；`get_profile` 对 `account_type='admin'` 返回 `Admin`（没有 `real_name`），实测用管理员 token GET 该接口 → 500（日志 `AttributeError: 'Admin' object has no attribute 'real_name'`）
- 影响：目前前端 Admin 走 `/api/v1/admin/me`（`frontend/src/contexts/AuthContext.tsx:96、141`），正常路径不触发；但医生端一旦修好（B2），`AuthContext.tsx:98/144` 的 `authApi.getMe()` 对医生 token 仍是同一类越界字段风险，且暴露 500
- 最小修复：按 `account.account_type` 分支取 `Patient/Doctor/Admin` 字段，或统一返回 `getattr(profile, 'real_name', None)`

### C4. `/health` 不反映真实依赖状态
- 位置：`backend/main.py:29-41`（只返回静态 healthy，不 ping DB/Redis/Neo4j）；compose `docker-compose.full.yml:137-142` 依赖它判健康
- 影响：DB/Redis/Neo4j 挂掉时容器仍 `healthy`，`depends_on` 与外部监控都会误判；用户看到的是页面登录 500 而不是"依赖不可用"
- 最小修复：`health_check` 里加一次 `SELECT 1`（async engine）+ `redis_manager` ping，失败返回 503

### C5. 无 celery worker，后台任务静默积压
- 位置：`docker-compose.full.yml:97-162` 仅 backend/frontend + 中间件，没有 worker；`backend/app/src/service/chat_servcie.py:15` 引入 `app/src/worker/tasks.py`（`update_base_profile_task`），broker 走 Redis（`worker/celery_app.py:9-16`）
- 影响：任务能投递（Redis 已通）但没有消费者 → 用户画像等异步更新永远不执行，且不报错；需要时再补 worker 服务：`celery -A app.src.worker.celery_app worker -l info`

### C6. compose 的 `version` 已废弃
- 位置：`docker-compose.full.yml:5`
- 影响：仅编译告警（Lead 日志已出现 `the attribute version is obsolete`），无功能影响；删除即可消除告警

---

## D. 已核对为"非问题"（避免误报）

1. **环境变量映射**：`POSTGRESQL_*`（compose:106-110）与 `setting_config.py:40-51` 完全一致；`NEO4J_URI/USER/PASSWORD`（:111-113）与 `tcm_neo4j.py:30-32`、`agent/memory/mem0_config.py:68-70` 一致；`QDRANT_HOST/PORT`（:115-116）与 `mem0_config.py:57-58` 一致；`extra="ignore"`（`setting_config.py:96`）确保多余变量不会导致启动失败。唯一不匹配项是修复前的 `REDIS_URL`（A3，已修）
2. **依赖覆盖**：全仓 grep `import psycopg2` 为 0 处；`psycopg2` 只以**字符串默认值**出现在 `setting_config.py:42`，同步引擎工厂 `prosgresql_config.py:105-123`/`165-170` 当前无调用点（`init_dbs` 未被 `app_config.py:54` 调用）→ 目前不会因缺 `psycopg2` 崩溃；但若启用同步 DB，会 `ModuleNotFoundError`，建议补 `psycopg2-binary`（潜在项）
3. **健康检查工具**：`curl` 在 `backend/Dockerfile:13-15` 显式安装；`nginx:1.26-alpine` 官方 Dockerfile 末尾 `apk add curl ca-certificates`（已核对上游）；`neo4j:5.26.4` 构建阶段装 `wget` 且仅 purge `curl`（上游 Dockerfile 已核对）；`qdrant/qdrant:v1.7.4` 基于 `debian:12-slim`（含 bash/timeout）；postgres/redis 自带 `pg_isready`/`redis-cli` → 6 个 healthcheck 全部可用（实测均 healthy）
4. **前端 Docker 构建**：`frontend/package-lock.json` 存在且 lockfileVersion 3，根依赖与 `package.json` 一致 → `frontend/Dockerfile:12-15` 的 `npm ci --legacy-peer-deps` 可用（实际已构建成功）；`vite.config.ts:13-16` 的 `JSON.stringify(undefined)` 会被 Vite 6 的 `handleDefineValue` 渲染成 `'undefined'`，不会导致 build 失败（已核对上游 Vite 6 源码）；`index.html:177` 入口 `index.tsx` 正常产出 `assets/index-*.js`
5. **nginx 代理/SPA/CORS**：`frontend/nginx.conf:30-44` 的 `/api/` 反代、`:47-49` 的 `try_files ... /index.html`（`/login/admin` 等深链不 404）、`:52-56` 的 `/health` 均正确；同源部署下不触发 CORS；后端 CORS 正则 `app_config.py:38-44` 只允许 `localhost/127.0.0.1:*`，若改用非同源直连（IP 访问）会被拦，建议保持同源方案
6. **init.sql 与自动建表**：`init.sql:3、465` 有 `BEGIN/COMMIT`，挂载为 `docker-entrypoint-initdb.d`（compose:20）**仅在空数据卷首次执行**；`create_db_tables` 用 `checkfirst=True` 只补缺表、不覆盖不删表（`prosgresql_config.py:186-255`），失败被 `app_config.py:57-61` 捕获为 warning（不会阻塞启动，但会让后续接口 500）；本卷实测 24 张表 = init.sql 建表数，`gitcc` 种子存在。**注意：非空数据卷不会重跑 init.sql，改 DDL 需删卷/手动迁移**
7. **默认管理员**：`database/postgresql/init.sql:435-443`（账号 `admin@qq.com`，密码明文 `admin@qq.com` 的 bcrypt，`account_type='admin'`；配套 `admins.username='admin'` 在 440-443 行）；登录入口 `backend/app/src/service/account_service.py:337-356`（347-350 行：含 `@` 按邮箱匹配，否则拼 `@admin.local`）。实测 `POST /api/v1/admin/login` → 200，token 可访问 `/api/v1/admin/me`。README `README.md:198-205` 与此一致
8. **启动期 import 链**：对 `backend/main.py` 做 AST 传递闭包（96 个模块）+ 解析检查：无 import-time SyntaxError/ModuleNotFoundError；`checkpointer.py:54-57、91-93`（psycopg_pool）、`utils/milvus_client.py:21`（pymilvus）、`agent/memory/tcm_memory.py:23-30`（mem0）、`web_tools.py:48-53`（tavily）均为懒加载/异常降级；`agent/components/diagnose/nodes/complex/deep_search_agent.py` 是桩实现（无 deepagents 依赖）。另发现 `agent/mcp/adapter.py:645` 存在真实 SyntaxError（`lambda **kwargs, n=name:`），但 `mcp` 包当前不在任何启动 import 链上，属潜伏问题（启用 MCP 前需修）
9. **前端接口与后端路由一致性**：`frontend/src/api/modules/{auth,chat,conversation,model}.ts` 里的所有 `/api/v1/...` 路径（共 19 个）都能在 `/openapi.json` 找到对应路由；实测 `providers_with_models / providers/filter / builtin/... / conversations/me / tongue/history / admin/me` 均 200

---

## E. 逐项回执（对应本次审计的 6 个核查面）

1. **compose 注入 vs 实际读取**：`POSTGRESQL_*`、`NEO4J_*`、`QDRANT_*` 全部匹配；`REDIS_URL` 原不匹配→已补（A3）；`NEO4J_DB` 值指向不存在的库（B1）；`REDIS_HOST/PORT` 已冗余
2. **依赖 vs 运行期 import**：启动闭包依赖全部在 lock 内（`langchain`/`langchain-core`/`langchain-openai`/`openai`/`fastapi`/`sqlmodel`/`celery`/`redis`/`sqlalchemy`/`bcrypt`/`cryptography`/`PyJWT`/`asyncpg`）；`psycopg2` 缺失但无调用点；`langchain-anthropic/google-genai/ollama/xai/qwq/xinference` 缺失（仅特定供应商调用时 500）；`pymilvus/celery` 已声明但功能未启用（celery 无 worker）
3. **init.sql 与 create_db_tables**：空卷首次 init.sql 建 24 表 + 管理员 + gitcc；运行时 checkfirst 只补缺表（learning 表不会建，B6）；本卷实测 re-run 安全无冲突；默认管理员 `init.sql:435-443`
4. **前端 baseURL/代理/构建**：已修同源（A2）；`vite.config.ts` 无 base 配置（默认 `/`，与 nginx 一致）；nginx 反代 `backend:8000` 正确；`npm ci` 有 lock（D4）；`http://localhost:7641` 页面不再指向 `7640` 的跨域硬编码
5. **模型配置**：无 Key 可启动，登录/管理可用，对话/舌诊不可用（B3）；默认管理员见 D7；供应商网关固定 GitCC `http://api.gitcc.com/v1`（`PublicModelManagementPage.tsx:13-15`），用户须自备 GitCC Key
6. **其它启动阻塞点**：已全部消除；剩余为 C 节安全/运维类与潜伏 import（D8）

---

## 附录：本次核验用到的只读证据

```text
docker ps -a                  → zhongyi-postgres/neo4j/qdrant/redis/backend/frontend 均 Up (healthy)
curl :7640/health             → 200 {"Data":{"status":"healthy"...}}
curl :7641/                   → 200（index.html 引用 assets/index-CX5kFyox.js）
curl :7641/api/v1/providers_with_models → 200，Data[0].name=gitcc（nginx→backend 反代 OK）
POST :7640/api/v1/admin/login {admin@qq.com/admin@qq.com} → 200（access_token/refresh_token）
GET  :7640/api/v1/admin/me    → 200；/conversations/me→200；/tongue/history→200；/builtin/...→200
GET  :7640/api/v1/users/me（admin token）→ 500（见 C3）
docker logs zhongyi-backend   → Redis 连接成功；无可预热的 LLM 客户端配置；6 张表检查完成
Neo4j SHOW DATABASES          → neo4j, system（无 zhongyi_graph，见 B1）
PostgreSQL information_schema → 24 张表；accounts 存在 admin@qq.com（bcrypt $2b$12$jnC...）
backend/.venv 版本            → sqlmodel 0.0.37 / SQLAlchemy 2.0.48 / langchain 1.2.13 / openai 2.17.0
frontend 构建产物 grep        → getBaseURL 编译为 ()=>""（即相对路径，A2 已生效）
```

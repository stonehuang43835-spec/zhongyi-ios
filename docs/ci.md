# CI 与冒烟测试（本地 + GitHub Actions）

- 适用项目：`D:\DSH\zhongyi`（「灵动康养云」多智能体中医问诊系统；代码仓库根为 `zhongyi-agentic\`）
- 本机环境：Windows 10/11 + Windows PowerShell 5.1（ANSI 936 控制台）+ Docker Desktop
- 相关文件：
  - `scripts\ci.ps1` — 本机端到端 CI（唯一权威 CI，6 步）
  - `scripts\smoke-test.ps1` — 只读冒烟（23 项 + 可选 worker/graph）
  - `zhongyi-agentic\.github\workflows\ci.yml` — GitHub 托管 CI 模板（实际生效路径；`D:\DSH\zhongyi\.github\workflows\ci.yml` 为交付工作区副本，内容相同）
  - `docs\ci-last-report.txt` — 最近一次 CI 运行报告（每次运行覆盖）
  - `%TEMP%\zhongyi-ci-<时间戳>\` — 每次运行的详细日志（build / unittest / smoke / brand）

> 一句话：**日常提交前跑 `scripts\ci.ps1 -NoBuild`；要验证“从源码重建后仍可用”跑不带 `-NoBuild` 的完整模式。GitHub Actions 只做静态 + 纯单元，不启 Docker。**

---

## 1. 快速开始

```powershell
# 只读验证（不重建、不重启任何容器；适合日常/提交前/验收前）
powershell -NoProfile -ExecutionPolicy Bypass -File D:\DSH\zhongyi\scripts\ci.ps1 -NoBuild

# 完整模式：先 docker compose up -d --build backend（会重建并 recreate backend 容器）
powershell -NoProfile -ExecutionPolicy Bypass -File D:\DSH\zhongyi\scripts\ci.ps1

# 只跑冒烟（更快，23 项左右）
powershell -NoProfile -ExecutionPolicy Bypass -File D:\DSH\zhongyi\scripts\smoke-test.ps1
```

退出码：全部步骤通过 → `CI: PASS` + exit 0；任一步失败 → `CI: FAIL` + exit 1。
输出为 ASCII 英文（控制台代码页可能是 936，中文提示会乱码），报告文件为 UTF-8 无 BOM。

### 参数

| 参数 | 默认值 | 说明 |
|---|---|---|
| `-NoBuild` | 关（即默认重建） | 跳过第 2 步 rebuild，容器完全不动 |
| `-ApiBase` | `http://localhost:7640` | 后端地址 |
| `-WebBase` | `http://localhost:7641` | 前端地址 |
| `-ComposeFile` | `<root>\zhongyi-agentic\docker-compose.full.yml` | compose 文件 |
| `-BackendContainer` | `zhongyi-backend` | 执行 unittest 的容器 |
| `-PythonExe` | 自动找 PATH 里的 `python`/`python3`/`py` | 品牌检查用的宿主 Python（3.12 即可，无第三方依赖） |
| `-TimeoutSec` | `30` | 单次 HTTP 探针超时 |
| `-ReportPath` | `<root>\docs\ci-last-report.txt` | 报告输出路径 |

---

## 2. CI 六步覆盖项

| 步骤 | 检查内容 | 通过条件 | 失败含义 |
|---|---|---|---|
| 1 | `docker compose ps` 六服务（backend/frontend/postgres/neo4j/qdrant/redis）+ 可选 `worker` | 均 `State=running` 且 `Health=healthy`；worker 若已部署也须 running（无 healthcheck 的 worker 接受 `none`） | 容器没起/不健康/worker 异常；先 `docker ps`、`scripts\status.ps1`、`scripts\logs.ps1` |
| 2 | 重建 backend（默认模式）：`docker compose up -d --build backend` 后轮询 `/health` 最多 300s | 构建成功且 `/health` 返回 `status=healthy` | 构建失败看 `%TEMP%\zhongyi-ci-*\build-backend.log`；镜像/依赖/网络问题 |
| 3 | 把 `backend\tests\` 拷进容器 `/app/tests`，执行 `python -m unittest discover -s tests -v` | exit 0；输出 `OK`（允许 skip） | 真实单测失败或“容器代码比宿主机旧”（见第 5 节） |
| 4 | `scripts\smoke-test.ps1`（23 项：6 容器 + 可选 worker + /health + 首页 + admin 登录 + providers + 舌象页 + capabilities + clinical + FHIR + knowledge stats + records 页 + qdrant/neo4j HTTP + provenance + capabilities(health=false) + 舌象校验 + records versions + KG herb 可选） | 23 passed / 0 failed（缺失的 KG 端点会 INFO 跳过，不计数） | 页面/接口回归；看 smoke 日志定位具体项 |
| 5 | 品牌检查：`backend/tests/test_branding.py`（`BRANDING_ROOT=zhongyi-agentic`） | exit 0 且 `violations=0`；除医史引用「张仲景」外不得出现旧品牌词 | 有人在源码/数据里写回了旧品牌词；按报错文件:行修复 |
| 6 | 关键接口探针：`/api/v1/capabilities?health=false`、`/api/v1/clinical/calculators`、`/api/v1/interop/fhir/metadata`、`/api/v1/knowledge/stats`、`/api/v1/knowledge/provenance`、舌象参数校验 422/400、`/records/members/{id}/versions`（demo token）、`/api/v1/knowledge/graph/herb/黄芪`（可选）、Qdrant `/collections`、Neo4j HTTP、前端 `/records`、`/tongue.html` | 全部 200 且关键字段存在（capabilities 非空、FHIR `resourceType=CapabilityStatement`、herbs>0、provenance items>0、versions items>0、KG relations>0（端点已部署时）、records 返回 SPA shell 等） | 新能力/档案/舌象/KG 页面或路由回归；后端代码未同步进容器 |

报告示例（`docs\ci-last-report.txt`）：

```
zhongyi local CI report
====================================================
time    : 2026-11-20 09:00:00 +08:00
mode    : NoBuild (no docker build/recreate)
...
1. [PASS] compose services running/healthy - services: backend,frontend,...; worker=state=running health=healthy
2. [PASS] rebuild backend - skipped (-NoBuild: no docker build/recreate)
3. [PASS] container unittest - exit=0 ran=336 result=OK skipped=1 log=...
4. [PASS] smoke test - exit=0 passed=24 failed=0 total=24 log=...
5. [PASS] brand check - exit=0 files=1125 violations=0 scope=zhongyi-agentic log=...
6. [PASS] key endpoint probes - capabilities=ok clinical=ok fhir=ok knowledge=ok records=ok tongue=ok provenance=ok tongue-validation=ok qdrant=ok(1) neo4j-http=ok records-versions=ok(versions=4) graph-herb=ok(1)
total   : 6 passed, 0 failed, 6 checks
overall : PASS
```

---

## 3. smoke-test.ps1 扩展说明

在原 11 项（6 容器 + `/health` + 首页 + admin 登录 + providers + 舌象页）之上新增：

| 编号 | 检查 | 判定 |
|---|---|---|
| 12 | `GET /api/v1/capabilities` | 200 且 `Data.capabilities` 非空 |
| 13 | `GET /api/v1/clinical/calculators` | 200 且 calculator 数 ≥ 1 |
| 14 | `GET /api/v1/interop/fhir/metadata` | 200 且 `resourceType=CapabilityStatement`（body 是 `application/fhir+json`，PS 5.1 下为 byte[]，脚本已按 UTF-8 解码） |
| 15 | `GET /api/v1/knowledge/stats` | 200 且 `herbs>0` 且 `available=true` |
| 16 | 前端 `GET /records` | 200 且是 SPA shell（含 `id="root"`、>500 字节） |
| 17 | Qdrant `GET /collections`（`:7645`） | 200 且集合数 ≥ 1 |
| 18 | Neo4j HTTP（`:7643`） | 200（HTTP/browser 连接器在线） |
| 19 | `GET /api/v1/knowledge/provenance` | 200 且 `Data.items` 非空（数据来源登记） |
| 20 | `GET /api/v1/capabilities?health=false` | 200 且能力列表非空（快速路径，不触发外部探测） |
| 21 | `POST /api/v1/tongue/analyze`（空 body） | 422 或 400（参数校验，不调用 LLM） |
| 22 | records versions（demo 用户登录 → `/records/families` → `/members/{id}/versions`） | 200 且版本 items ≥ 1；demo 登录失败时 INFO 跳过 |
| 23 | `GET /api/v1/knowledge/graph/herb/黄芪` | 200 且关系数 ≥ 1；端点未部署（404）时 INFO 跳过（属环境未就绪） |
| 可选 | 容器 `zhongyi-worker` | 存在时要求 running（有 healthcheck 则须 healthy）；不存在时打印 `[INFO] ... skipped`，不参与判定 |

语义保持不变：全过 → `Overall: PASS` + exit 0；任一失败 → `Overall: FAIL` + exit 1。
`/docs` 仍只作为 `[INFO]` 行输出，不参与判定。

---

## 4. GitHub Actions（托管 CI）

文件：`zhongyi-agentic\.github\workflows\ci.yml`（GitHub 会读取仓库根下的这个路径）。
`D:\DSH\zhongyi\.github\workflows\ci.yml` 是同一份内容的交付副本；如果以后把工作区作为仓库推送，请以仓库内那份为准。

- Runner：`ubuntu-latest`，Python `3.12`
- 触发：push（master/main）、pull_request、workflow_dispatch
- 覆盖：
  1. `python -m compileall -q -x 'adapter\.py$' app tests main.py`（静态语法）
  2. 品牌检查：`python -m unittest tests.test_branding -v`（`BRANDING_ROOT=${{ github.workspace }}`）
  3. 纯单元：`python -m unittest tests.test_safety_engine tests.test_clinical_tools -v`
- **不启动 Docker**，因此不运行以下集成套件（需要真实栈）：`test_smoke`、`test_records`、`test_knowledge_api`、`test_vector_rag`、`test_provenance`、`test_tongue_cv` 等；`test_rate_limit` 虽然是 mock Redis 的纯单元测试，但它 import 了后端运行栈（starlette/redis），也不在托管 job 内，由本机 CI 覆盖。完整 CI 请在本机跑 `scripts\ci.ps1`；更深一层的端到端验收（真实 LLM/RAG/KG/舌象/档案个性化）跑 `scripts\deep-verify.ps1`，见 `docs\deep-verification.md`。
- 已知静态例外：`backend/app/src/agent/mcp/adapter.py:645` 是上游遗留的语法错误（`lambda` 参数在 `**kwargs` 之后，`app.src.agent.mcp` 运行时未被导入）。该文件在 compileall 里显式排除，注释与本文档均已说明；如未来修复，可删除 `-x` 参数。

---

## 5. 失败排查

| 现象 | 常见原因 | 处理 |
|---|---|---|
| 步骤 1 失败：`xxx: not running` / `health=starting` | 容器未起、正在重启、或刚刚被其他任务 recreate | 等 10–30s 重跑；`docker ps`；`scripts\status.ps1`；必要时 `scripts\start.ps1`（注意会启动容器） |
| 步骤 1 失败：`worker: state=...` | worker 容器异常（task-16 引入） | `docker logs zhongyi-worker --tail 100`；`docker compose up -d worker` 由对应负责人处理 |
| 步骤 2 失败：build 日志报 uv/npm 错误 | 网络、lock 变更、Dockerfile 改动 | 看 `build-backend.log`；确认 `backend/uv.lock` 未被破坏；必要时先手动 `docker compose build backend` |
| 步骤 3 失败：`ModuleNotFoundError` / `ImportError` / `FileNotFoundError: /app/...` | **容器代码比宿主机旧**（其他 teammate 刚改了宿主机文件但没用 `docker cp` 同步/没重建），或测试引用了尚未同步的模块 | 默认模式重跑（会重建 backend）；或让改动方先同步代码；`-NoBuild` 只验证“当前运行容器” |
| 步骤 3 失败：断言失败 | 真实单测回归 | 看 `container-unittest.log` 的 `FAIL:/ERROR:` 段；修代码/测试后重跑 |
| 步骤 4 失败：某个 `[FAIL]` | 页面/接口回归 | 直接跑 `scripts\smoke-test.ps1` 看具体项；前端刚重建时注意 7641 是否已更新 |
| 步骤 5 失败：`violations=1` 等 | 源码/数据里出现旧品牌词（非「张仲景」） | 按报错 `文件:行` 修改；本仓库交付文档（工作区根 README/NOTICE/docs）**可能有意引用旧品牌词做审计说明**，CI 品牌检查只扫产品源码树 `zhongyi-agentic`，不扫这些交付文档 |
| 步骤 6 失败 | 新能力/路由未注册、或后端代码未同步进容器 | 对照失败项 curl 手工验证；默认模式重建 backend 后再试 |
| 所有 HTTP 步骤失败：`connection failed or timed out` | 栈没起 / 端口被改 | `docker ps`；检查 `docker-compose.full.yml` 端口映射；`scripts\start.ps1` |

补充：`-NoBuild` 模式下所有失败都可能是“容器旧代码 vs 宿主机新代码”造成的；默认模式（重建 backend）才是从源码验证的完整 CI。

---

## 6. 提交前建议

```powershell
# 1) 先跑只读 CI（30s 内）
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\ci.ps1 -NoBuild

# 2) 若改了 backend 代码/依赖/tests，再跑完整模式（会重建 backend，几分钟）
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\ci.ps1

# 3) 查看最近报告
Get-Content D:\DSH\zhongyi\docs\ci-last-report.txt
```

提交信息里可附：`CI: PASS (docs/ci-last-report.txt, time=...)`。

---

## 7. 已知限制与设计说明

1. **默认模式会重建 backend 容器**（`docker compose up -d --build backend`），UI 前端容器不受影响；数据库容器不会被重启/删除。只想验证运行栈时用 `-NoBuild`。
2. 步骤 3 会**覆盖容器内 `/app/tests`**（先 `rm -rf` 再 `docker cp`）。容器文件系统是临时的，源码真源是宿主机 `backend\tests\`。
3. 品牌检查范围是**产品源码树**（`zhongyi-agentic`，含 backend/frontend/compose/README）。工作区根的交付文档（`README.md`、`NOTICE`、`docs/`）为了审计说明可能引用旧品牌词，不纳入 CI 扫描；若要严格全工作区检查，直接跑 `python -m unittest tests.test_branding -v`（不带 `BRANDING_ROOT`）并先修正文档措辞。
4. GitHub Actions 是**纯静态 + 纯单元**模板，不能替代本机完整 CI；集成测试需要 PostgreSQL/Neo4j/Qdrant/Redis/LLM Key。
5. 并行开发期间（多个 teammate 同时改 backend 并 hot patch 容器）CI 可能瞬时见红：`-NoBuild` 反映的是**运行中的容器**，不代表宿主机源码状态；以完整模式或最终统一重建后的结果为准。
6. 脚本只做只读探测 + 一次 admin 登录（写 refresh token 行）+ 容器内测试文件拷贝；不会调用会写业务数据的接口。

---

## 8. 最近一次运行记录

见 `docs\ci-last-report.txt`（每次运行覆盖，含时间戳、模式、每步 PASS/FAIL、耗时、日志目录）。

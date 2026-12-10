# Celery Worker 部署与运维（基础设施）

> 任务：task-16（基建收尾）｜服务名：`worker`｜容器名：`zhongyi-worker`
> 镜像：与 backend 同构建（`./backend` Dockerfile，依赖含 celery/redis）｜状态：已落地并实测 healthy

---

## 1. 作用

后端异步任务队列（Celery + Redis broker）：

- 对话结束后更新用户基础画像（`app.src.worker.tasks.update_base_profile_task`）；
- 后续新增的耗时任务（文档解析重试、批量导出、定时巡检等）统一走该 worker，避免占用 FastAPI 请求线程。

当前注册任务（`celery inspect registered`）：

```
app.src.worker.tasks.update_base_profile_task
```

---

## 2. Compose 服务定义（节选）

`docker-compose.full.yml` 中新增 `worker` 服务：

```yaml
worker:
  build:
    context: ./backend
    dockerfile: Dockerfile
  container_name: zhongyi-worker
  command:
    - /app/.venv/bin/celery
    - -A
    - app.src.worker.celery_app
    - worker
    - -l
    - info
    - --concurrency=2
  volumes:
    - ./backend/uploads:/app/uploads
  env_file:
    - ./backend/.env
  environment:            # 与 backend 相同的数据库/Redis/向量库地址与 JWT 配置
    - REDIS_URL=redis://redis:6379/0
    - POSTGRESQL_HOST=postgres
    # …（完整列表见 compose 文件，与 backend 服务保持一致）
  depends_on:
    postgres:
      condition: service_healthy
    redis:
      condition: service_healthy
  restart: unless-stopped
  networks:
    - zhongyi-network
  healthcheck:
    test: ["CMD-SHELL", "/app/.venv/bin/celery -A app.src.worker.celery_app inspect ping -d celery@$$HOSTNAME --timeout 5 || exit 1"]
    interval: 30s
    timeout: 15s
    retries: 3
    start_period: 30s
```

设计说明：

- **同镜像构建**：不单独维护 worker 镜像；`docker compose build backend worker` 共用构建缓存；
- **broker/result backend**：均为 `REDIS_URL`（`app/src/worker/celery_app.py` 读取），默认 `redis://localhost:6379/0`，compose 内注入 `redis://redis:6379/0`；
- **健康检查**：通过 `celery inspect ping -d celery@$HOSTNAME` 向 broker 询问本 worker 是否存活；`start_period: 30s` 给冷启动留时间；
- **重启策略**：`unless-stopped`，Docker Desktop 重启后自动拉起；
- **上传目录**：与 backend 共用 `./backend/uploads`，后台任务可直接读取档案文档。

---

## 3. 启动 / 停止 / 状态

```powershell
cd D:\DSH\zhongyi\zhongyi-agentic

# 首次（或代码变更后）构建并启动 worker（backend 已启动时会自动跳过依赖健康等待）
docker compose -f docker-compose.full.yml up -d worker

# 只重建 worker 镜像
docker compose -f docker-compose.full.yml build worker
docker compose -f docker-compose.full.yml up -d worker

# 查看状态（7 个容器，worker 显示 Up ... (healthy)）
docker compose -f docker-compose.full.yml ps
docker ps --filter name=zhongyi-worker

# 查看日志（应包含 Connected to redis://… / ready.）
docker logs -f zhongyi-worker

# 停止 / 重启
docker compose -f docker-compose.full.yml stop worker
docker compose -f docker-compose.full.yml restart worker
```

实测启动日志关键行：

```
[tasks]
  . app.src.worker.tasks.update_base_profile_task
[INFO/MainProcess] Connected to redis://redis:6379/0
[INFO/MainProcess] mingle: searching for neighbors
[INFO/MainProcess] mingle: all alone
[INFO/MainProcess] celery@<container-id> ready.
```

> 日志中的 `SecurityWarning: running the worker with superuser privileges` 属于 celery 对 root 用户的既有提示（容器默认 root），不影响运行；生产可加 `--uid` 降权。

---

## 4. 健康检查与验收命令

```powershell
# 1) compose 状态：worker 应为 running / healthy
docker compose -f docker-compose.full.yml ps worker

# 2) inspect ping（healthcheck 同款命令；返回 pong + 1 node online 即正常）
docker exec zhongyi-worker sh -c '/app/.venv/bin/celery -A app.src.worker.celery_app inspect ping -d celery@$HOSTNAME --timeout 5'

# 3) inspect registered（确认任务已注册）
docker exec zhongyi-worker /app/.venv/bin/celery -A app.src.worker.celery_app inspect registered

# 4) 日志断言（CI 可用）
docker logs zhongyi-worker 2>&1 | Select-String 'Connected to redis|ready\.'

# 5) 容器健康字段
docker inspect zhongyi-worker --format '{{.State.Status}} {{.State.Health.Status}}'
```

实测输出样例：

```
->  celery@<container-id>: OK
        pong
1 node online.
```

---

## 5. 给 smoke / CI 的检查方式（供 repo-hygiene 引用）

`scripts/smoke-test.ps1` / `scripts/ci.ps1` 中可直接复制：

```powershell
# 容器存在且运行
$worker = docker ps --filter 'name=zhongyi-worker' --format '{{.Names}} {{.Status}}'
if (-not $worker) { Write-Error 'worker 容器未运行'; exit 1 }

# 日志 connected（启动 30s 内）
$logOK = docker logs zhongyi-worker 2>&1 | Select-String 'Connected to redis|ready\.'
if (-not $logOK) { Write-Error 'worker 未连接 Redis'; exit 1 }

# inspect ping（可选，失败降级为日志检查）
docker exec zhongyi-worker sh -c '/app/.venv/bin/celery -A app.src.worker.celery_app inspect ping -d celery@$HOSTNAME --timeout 5'
if ($LASTEXITCODE -ne 0) { Write-Error 'celery inspect ping 失败'; exit 1 }
```

验收记录（2026-11-20）：

| 检查 | 结果 |
| --- | --- |
| `docker compose up -d worker` | ✅ Image zhongyi-agentic-worker Built；Container zhongyi-worker Started |
| `docker compose ps worker` | ✅ `Up ... (healthy)`，镜像 `zhongyi-agentic-worker` |
| `docker logs zhongyi-worker` | ✅ `Connected to redis://redis:6379/0`、`celery@<id> ready.`、任务已注册 |
| `celery inspect ping` | ✅ `pong`、`1 node online.` |
| `docker inspect` | ✅ `running` + `healthy`（start_period 后） |

---

## 6. 环境变量

worker 使用与 backend 相同的环境（`env_file: ./backend/.env` + compose environment），关键项：

| 变量 | 作用 |
| --- | --- |
| `REDIS_URL` | Celery broker/result backend（必须，容器内 `redis://redis:6379/0`） |
| `POSTGRESQL_*` | 任务读写档案/用户数据 |
| `LLM_DEFAULT_API_KEY` / `OPENAI_*` | 画像更新任务调用模型（与 backend 共用） |
| `JWT_SECRET_KEY` / `JWT_ALGORITHM` | 与 backend 保持一致（任务里若需解析令牌） |
| `CAPABILITIES_YAML`（可选） | 能力注册表 YAML 路径（worker 一般不需要，但环境保持一致） |

---

## 7. 常见问题排查

| 现象 | 排查 / 处理 |
| --- | --- |
| worker 反复重启 | `docker logs zhongyi-worker` 看 import/连接错误；确认 `REDIS_URL` 指向 `redis://redis:6379/0`，redis 容器 healthy |
| healthcheck 一直 starting/unhealthy | 确认容器 hostname 与 `celery@$HOSTNAME` 一致（默认一致）；`inspect ping` 手动验证；冷启动可调大 `start_period` |
| 任务不执行 | `celery inspect active / reserved / registered` 查看；确认 producer（backend）与 worker 使用同一 Redis db（均为 `redis://redis:6379/0`） |
| 修改 backend 代码后 worker 未生效 | worker 使用镜像内代码：`docker compose build worker && docker compose up -d worker`；开发期可临时 `docker cp` 后 restart |
| 并发过高 | 调整 `--concurrency=2`（CPU 密集可 `--prefetch-multiplier=1`），或 `docker compose up -d --scale worker=2` 后由前置负载均衡（当前不需要） |
| 清理积压任务 | `docker exec zhongyi-worker /app/.venv/bin/celery -A app.src.worker.celery_app purge -f`（谨慎，清空队列） |

---

## 8. 已知限制

- worker 与 backend 共用镜像，因此 worker 容器也会包含 FastAPI 入口（不监听 8000 端口，仅作为镜像复用）；
- 任务日志目前仅写容器 stdout，未接入集中式日志；
- 无 Flower 监控面板（如需可另行部署 `mher/flower` 并指向同一 Redis）；
- `celery_app.conf.timezone = Asia/Shanghai`、`enable_utc=True`，定时任务（beat）尚未启用（当前仅按需任务）。

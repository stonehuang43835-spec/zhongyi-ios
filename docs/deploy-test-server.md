# 测试服部署记录（腾讯云 2C4G / Ubuntu 24.04）

## 1. 当前环境
| 项 | 值 |
|---|---|
| 公网 IP | `43.142.53.224` |
| 系统 | Ubuntu 24.04.5 LTS x86_64 |
| 规格 | 2 核 / 3.6GB 可用内存 / 443GB 系统盘 / 2GB swap |
| 域名 | `tend.ldityun.com` → A 记录已指向服务器 |
| 访问地址 | **http://tend.ldityun.com/** |
| 部署目录 | `/opt/zhongyi-agentic` |
| Docker | 29.1.3 + Compose v2.40 |

后端、定时任务、数据库均只绑定本机/Docker 内网；公网只开放 **80**（以及 SSH 22）。

## 2. 服务器初始化（已执行）
```bash
sudo apt-get update
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y docker.io docker-compose-v2
sudo systemctl enable --now docker
```
腾讯云机器 Docker Hub 直连超时，已配置内网镜像：
```json
{ "registry-mirrors": ["https://mirror.ccs.tencentyun.com"] }
```
后端 Dockerfile 的 APT/PyPI 也已改为腾讯云镜像（`backend/Dockerfile`）。

## 3. 部署
```bash
cd /opt/zhongyi-agentic
sudo docker compose -f docker-compose.full.yml -f docker-compose.prod.yml up -d --build
sudo docker compose -f docker-compose.full.yml -f docker-compose.prod.yml ps
```
- 前端 Nginx 监听 `80`；
- Nginx 通过 Docker 网络 `backend:8000` 访问后端，后端不再发布 7640；
- PostgreSQL/Neo4j/Qdrant/Redis 仅监听 `127.0.0.1`；
- Neo4j heap 512m / pagecache 256m；PG shared_buffers 256m，适配 4GB。

## 4. 初始化数据
- `database/postgresql/init.sql` 会创建管理员：`admin@qq.com / admin@qq.com`（登录 `/login/admin`）。
- 已补充默认模型：`deepseek-v4-flash`、`deepseek-v4-pro`、`qwen3.5-plus`、`gpt-4o`、`qwen3-vl-plus`，提供商 `APIYI 聚合网关`。
- 模型密钥来自 `backend/.env`（已被 git 忽略，部署时必须单独上传，不能提交仓库）。

## 5. 验证
```bash
curl -I http://tend.ldityun.com/                       # 200
curl http://tend.ldityun.com/api/v1/membership/plans   # 200
```
- 注册 → onboarding → 问询链路已实测通过；
- 浏览器打开域名后：用户登录/注册、康养师、管理后台均可访问；
- 管理后台 `/admin` 默认账号见上，**上线前请立即修改默认密码**。

## 6. 功能数据同步（已完成）
测试环境已从本地同步完整功能数据，避免“页面能开、功能为空”：
- PostgreSQL 全量：知识库、模型、账号、会员定价、档案数据；
- 舌象数据集：**7 个数据集 / 13,839 张图 / 约 2.1GB**；
- Qdrant：**7 个 collection**（tcm_classics 43,190 点等）；
- Neo4j：**14,287 节点 / 35,705 关系**；
- `backend/uploads/records` 档案附件。

验收已通过：
```bash
curl http://tend.ldityun.com/api/v1/knowledge/stats       # classics=200191
curl http://tend.ldityun.com/api/v1/tongue/datasets/stats # 7 数据集 / 13839 条
```

同步规范见 `docs/data-sync.md`，正式环境按同一清单执行。

## 7. 待办（测试阶段）
1. **HTTPS**：当前仅 HTTP，正式对用户开放前建议加域名证书（443 + 强制 HTTPS）；
2. 管理员/`.env` 默认密钥更换；
3. 定期备份 PostgreSQL：`docker exec zhongyi-postgres pg_dump -U zhongyi zhongyi_db | gzip > backup.sql.gz`；
4. 服务器磁盘 443GB，测试期充足；建议监控 `docker system df` 与数据库增长。

# 功能数据同步清单（测试 / 正式环境通用）

> 原则：**代码之外，凡会影响功能的数据，都必须随环境同步**。只同步代码会导致“页面能开、功能是空的”。

## 1. 必须同步的数据

| 数据 | 位置 | 说明 |
|---|---|---|
| PostgreSQL 全量数据 | `zhongyi-postgres` volume | 知识库（经典/医案/药材/西药/ICD10/指南）、舌象样本元数据、模型配置、账号、会员定价、档案等 |
| 舌象数据集图片 | `backend/uploads/tongue_datasets` | 7 个数据集、13,839 张图，约 2.1GB；数据集页面与样本图依赖它 |
| 档案上传文件 | `backend/uploads/records` | 体检报告/文档等 |
| Qdrant 向量库 | `zhongyi-agentic_zhongyi-qdrant-data` | 7 个 collection（tcm_classics 43,190 点等），语义检索依赖 |
| Neo4j 图谱 | `zhongyi-agentic_zhongyi-neo4j-data` | 约 14,287 节点 / 35,705 关系，知识图谱依赖 |
| 后端密钥配置 | `backend/.env` | 大模型/视觉 API Key，必须单独安全传输，不能提交仓库 |
| 模型文件 | 仓库内的 feature_logit / 数据集模型 | 随源码/镜像同步 |

**不需要同步**：Redis 缓存（可重建）、Docker 镜像（目标机重新 build/pull）、构建缓存、`__pycache__`。

## 2. 同步顺序（停服操作）

```bash
# 1) 备份目标库
docker exec zhongyi-postgres pg_dump -U zhongyi -d zhongyi_db -Fc -f /tmp/before_sync.dump
docker cp zhongyi-postgres:/tmp/before_sync.dump ./before_sync.dump

# 2) 目标机停业务（前端可保留）
docker compose -f docker-compose.full.yml -f docker-compose.prod.yml stop backend worker beat

# 3) 还原本地库（本地 dump 自定义格式）
docker exec zhongyi-postgres psql -U zhongyi -d postgres -c "DROP DATABASE zhongyi_db WITH (FORCE);"
docker exec zhongyi-postgres psql -U zhongyi -d postgres -c "CREATE DATABASE zhongyi_db OWNER zhongyi;"
docker cp ./sync.dump zhongyi-postgres:/tmp/sync.dump
docker exec zhongyi-postgres pg_restore -U zhongyi -d zhongyi_db --no-owner --clean --if-exists /tmp/sync.dump

# 4) 同步上传文件
tar -xf tongue_datasets.tar -C backend/uploads
tar -xf records_uploads.tar -C backend/uploads

# 5) 同步图/向量库（停对应容器后整卷替换）
docker compose ... stop neo4j qdrant
docker run --rm -v zhongyi-agentic_zhongyi-neo4j-data:/data alpine sh -c 'rm -rf /data/*'
docker run --rm -v zhongyi-agentic_zhongyi-neo4j-data:/data -v "$PWD":/backup alpine tar xzf /backup/neo4j_data.tgz -C /data
# qdrant 同理；Qdrant 需要 ulimits nofile=65535，否则大数据量启动报 Too many open files
docker compose ... up -d neo4j qdrant
docker compose ... up -d backend worker beat
```

## 3. 验收清单

```bash
curl -s http://域名/api/v1/knowledge/stats
# 期望：herbs=614, prescriptions=1855, classics=200191

curl -s http://域名/api/v1/tongue/datasets/stats
# 期望：7 个数据集 / 13,839 条

curl -s -o /dev/null -w '%{http_code}\n' "http://域名/uploads/tongue_datasets/tongueproject/train/tongueproject_train_000000.jpg"
# 期望：200

# Qdrant 7 个 collection、Neo4j 有节点/关系；管理端模型列表非空
```

## 4. 正式环境同样执行

正式环境上线前，用同一套清单从**已验证的测试环境快照**同步到正式环境，而不是只部署代码；同步前先做正式库备份，变更窗口内停写。舌象数据集/Qdrant/Neo4j 均为功能数据，不能省略。

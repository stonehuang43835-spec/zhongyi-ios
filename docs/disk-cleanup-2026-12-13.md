# 服务器磁盘清理与容量治理（2026-12-13）

> 触发：用户问「磁盘里是否是镜像比较多了，可以删除旧的重复镜像」。
> 结论：**镜像确实多，但真正占满磁盘的是 build cache**。已清理，磁盘从 **82% → 19%**。

## 1. 清理结果总览

| 阶段 | 动作 | 回收 | 磁盘占用 |
|---|---|---|---|
| 起始 | — | — | 348G / **82%** |
| ① | `docker builder prune -af`（清 build cache） | **246.1GB** | 121G / 29% |
| ② | `docker image prune -f`（清 39 个 dangling 旧镜像） | **9.71GB** | 99G / 24% |
| ③ | `docker container prune -f`（清已退出容器） | **147MB** | 90G / 22% |
| ④ | 清旧发布包（207 apk / 46 hap → 5 apk / 3 hap） | **10GB** | 80G / **19%** |

**合计回收约 266GB。**

清理后所有容器保持 healthy：backend/worker/xiaozhi-mcp/frontend/beat/livekit/qdrant/postgres/redis/neo4j。
APK/HAP 实际下载验证：线上 1.5.478 apk、1.2.63 hap、native 别名 **全部 200**。

## 2. 一个重要的认知修正

用户猜「镜像多」，实际排查看：

| 项目 | 大小 | 说明 |
|---|---|---|
| **Build Cache** | **246.1GB**（542 条，0 条在用） | **真正的元凶**；每轮 `docker compose build` 都会累积 |
| Images | 198GB（49 个，9 个在用） | 其中 39 个 dangling（无标签旧镜像，每个 ~6GB） |
| Containers / Volumes | 3.1GB | 很小 |

`docker system df` 在清理前就明确写着 `Build Cache 246.1GB / RECLAIMABLE 246.1GB`。
**只看 `docker images` 会误判**——那 49 个镜像里有 39 个是同一批构建的历史产物。

另一个易踩的坑：`/var/lib/docker` 只有 2.6G，而 `docker info` 显示 `Docker Root Dir: /var/lib/docker`。
真正的大头在 **`/var/lib/containerd`（275G）**——该机用的是 containerd snapshotter，
`du -sh /var/lib/docker` 会严重低估。

## 3. 保留了什么（可回滚）

- **镜像**：10 个全部保留（4 个 zhongyi + neo4j/postgres/qdrant/livekit/redis/alpine）。
- **容器**：10 个运行中的全部保留；只清了 Exited 的临时容器（`kb-*` 一次性任务、`_old`）。
- **数据卷**：6 个全部保留（2.492GB）。
- **发布包**：保留当前线上 1.5.478 + native 别名 + 最近 3 个 apk（1.5.475/476/477）；
  Harmony 保留 1.2.61/62/63。**删掉的 202 个 apk / 43 个 hap 都是 ≥12-05 的历史版本。**
- **KB 索引**：`kb_v2.sqlite3` 本体（1.79GB，`KB_V2_INDEX` 指向它）**未动**。
- 用户选择**不清** KB 历史快照（30 个 × ~1.6G，约 43G 仍占着）。

## 4. 后续仍可回收（需用户决策）

| 项目 | 大小 | 风险 |
|---|---|---|
| `backend/data/kb_v2_*.sqlite3` 历史快照（30 个） | ~43G | 不可恢复；保留最近 2 个作回滚即可 |
| `/opt/moss-tts/swapfile` | 4.0G | 是 swap 文件，不能删 |
| `journal` 日志 | 501.9M | `journalctl --vacuum-size=200M` |
| `/var/log` | 657M | 可轮转压缩 |

## 5. 为什么会产生 246GB build cache（根因）

`_scratch/deploy_backend_fix.py` 每轮部署都执行：
```bash
docker compose ... build <services>        # ← 每次 build 都新增一层 cache
```
而本轮排查发现，**同一台机器有多个会话在并发部署**（见 `docs/full-sweep-2026-12-13-evening.md` OPS-001），
`knowledge_v2/store.py` 每 6–8 分钟一轮、每轮 6.3GB 镜像 → build cache 迅速膨胀。

### 建议的周期化治理

```bash
# 每周一次（可加到 cron）：只清无引用的 build cache，保留最近用于增量构建
docker builder prune -f --filter until=168h

# 每月一次：清超过 30 天的 dangling 镜像
docker image prune -f --filter until=720h

# 日志封顶
journalctl --vacuum-size=200M
```

**部署脚本侧**：`deploy_backend_fix.py` 现已加部署互斥锁（OPS-001），
并发被串行化后 build cache 增速会显著下降。

## 6. 本次使用的脚本（可复用）

| 脚本 | 用途 |
|---|---|
| `_scratch/diag_disk_usage.py` | 只读诊断：一级目录 / docker df / 镜像列表 |
| `_scratch/diag_docker_root.py` | 定位真实 data-root、找 >1G 大文件 |
| `_scratch/calc_reclaimable.py` | 算可回收空间、dangling 数量 |
| `_scratch/pre_cleanup_check.py` | **清理前安全检查**（有无 build 在跑、部署锁、在用镜像） |
| `_scratch/cleanup_disk.py [1\|2\|3\|all]` | 分阶段清 build cache / dangling 镜像 / 退出容器 |
| `_scratch/cleanup_data.py [kb\|releases\|all]` | 清旧发布包（kb 分支默认不跑） |
| `_scratch/verify_releases_alive.py` | 验证 APK/HAP 下载仍 200 |

## 7. 安全边界（照此执行不会误删）

1. **先诊断再删**：`docker system df` + `du` 定位，不要直接 `docker system prune -a`。
2. **`docker system prune -a` 会删掉所有未使用镜像**（包括还能回滚的旧版本），本机未用此命令。
3. 删镜像前先 `docker ps --format '{{.Names}} -> {{.Image}}'` 确认在用清单。
4. 删发布包前先从线上 `app-version.json` 取当前版本，**当前版本 + native 别名必须保留**。
5. `kb_v2.sqlite3` 本体永远不删（容器内 `ls -l /app/data/kb_v2.sqlite3` 可确认）。
6. 清理期间若另一会话正在部署，先等部署锁过期（`/tmp/zhongyi_deploy.lock`，窗口 360s）。

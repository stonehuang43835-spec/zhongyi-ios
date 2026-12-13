# 小智 MCP 接入点：一设备一绑定 + 常驻在线 + 自动巡检恢复（2026-12-11）

## 一、结论：断线不是“代码写坏”，是五个问题叠加

**先说最关键的认知纠正**：小智控制台的「未连接」多数时候不是我们的连接断了，而是
**控制台页面认的那个智能体（agentId）不是我们当前连的那个**。证据：

| 时间 | 事件 |
|---|---|
| 2026-12-10 08:56 | 用户在控制台新建智能体，签发 `agentId=2813568`，我们改 `.env` 连它 |
| 2026-12-11 10:35 | 用户截图的卡片仍是旧智能体，显示「未连接」 |
| 2026-12-11 11:25 | 用户贴出的接入点 token 解出 `agentId=2779051`（当天新签发） |

即：**小智控制台每打开一个智能体的 MCP 卡片，都会为该 agent 单独签发一个接入点，
且旧地址继续有效。** 我们只连了 2813568，所以 2779051 的页面永远显示未连接；
反过来，如果只连 2779051，2813568 又显示未连接。同时连接多个才是正解。

| # | 问题 | 证据 | 后果 |
|---|---|---|---|
| 1 | MCP 连接跑在 backend 进程里 | `app_config.life_span` → `await start_xiaozhi_mcp()` | backend 每次重建/重启（08:27–10:41 共 10 次 `_backup_*` 部署）都会把连接一起断掉 |
| 2 | 启动被 25s 预热阻塞 | `_warm_answer_stack()` 内 KB v2 预热，日志 `[kb-v2] startup warmup done` 在启动后约 25s | 启动慢 → 连接晚、健康检查窗口长，滚动重建时反复掉线 |
| 3 | 没有心跳/半开检测 | 原 `_serve_once` 只有 `open_timeout=15`，无 `ping_interval` | 云厂商 NAT 静默丢弃后 socket 仍是 ESTABLISHED，代码以为在线，实际已死 |
| 4 | 一台设备与接入点无对应关系 | 只有 `.env` 一行 `XIAOZHI_MCP_URL`；`_identity()` 全局回退 | 多设备无法判断归属，极端情况下把 A 的数据答给 B |
| 5 | 首问 16s 冷启动 | 实测 `tools/call ... ms=16251`；同一进程第二问 3.4s | 超过官方 broker 等待上限 → 表现为“连上了但问了没反应” |

排查要点（可复现）：

- `docker logs zhongyi-backend | grep xiaozhi-mcp` → 只有 `answer stack warmed / started / connected`，
  **全库 0 条 `tools/call`**，说明连接建立后官方 broker 从未真正调用过工具。
- 用同一 token 另开一条 WS 探针，broker 0.0s 就发 `initialize/tools/list/ping` → **接入点本身是好的**。
- `.env` 与 `docker-compose.mcp.yml` 的 URL 一致（sha256 `af9b104e…`）、token `exp=2027-12-10` → **不是 token 过期**。
- 那条到 `120.77.35.162:443` 的长连接由 pid 1（`main.py`）持有 → 连接确实在 backend 里，随 backend 生死。

## 二、改造成什么样

```
设备(ESP32) ──WS /api/v1/xiaozhi/v1/──► backend 网关（会话：ASR/LLM/TTS）
                                              │ 复用 _answer()
小智 broker(agent 2779051) ──WS──┐
小智 broker(agent 2813568) ──WS──┼─► zhongyi-xiaozhi-mcp（独立常驻容器）
其它 agent（可选）           ──WS──┘         │ 同一个 _answer()
                                              ▼
                                   一设备一绑定（xiaozhi_mcp_bindings）
```

1. **独立常驻容器 `zhongyi-xiaozhi-mcp`**（`docker-compose.full.yml`）
   - 入口 `python -m app.src.service.xiaozhi_mcp`，与 backend 生命周期彻底解耦；
   - `restart: unless-stopped` + healthcheck（读状态文件：manager 心跳新鲜 + 至少一个接入点 ready），
     **卡死/假死会被 docker 自动重启**；
   - backend 侧 `XIAOZHI_MCP_IN_BACKEND=0`，不再抢连接（两条连接同一 agent 会互相顶掉）。
2. **多接入点管理器**（`xiaozhi_mcp._run`）
   - 应连集合 = `XIAOZHI_MCP_URLS`（可多行/空格分隔的多个 agent）+ `XIAOZHI_MCP_URL` + 设备绑定；
   - 每 5s 对账“应连集合 vs 实际连接”：新增立刻连、删除的断开、URL 变了重连；
   - 每个接入点独立任务、独立指数退避（2s→30s），一条断不影响其它 agent/设备。
3. **三重在线检测**
   - WS 层 `ping_interval=30 / ping_timeout=30`（半开连接 60s 内必被发现）；
   - `HANDSHAKE_TIMEOUT=25`：连上但 broker 不发 `initialize` → 判 `no_handshake`，不再伪装 connected；
   - 每条 broker 消息都刷新心跳（`_touch_endpoint`），写盘节流 10s，避免把健康长连接误判假死。
4. **一设备一接入点（落库）**：新表 `xiaozhi_mcp_bindings`
   - `device_id → agent_id + 接入点URL(加密) + account/member + enabled + status/last_ok_at/last_check_at/last_error`；
   - 首次启动与每 10 分钟 `bootstrap_from_devices()` 把已有设备自动纳入（一台一条）；
   - 每 60s `sweep()` 把真实连接状态回写每台设备（“自动检查”的落地）。
5. **多设备绝不混淆**（`_identity()`）
   - 身份解析顺序：`meta.deviceId` → 该设备绑定 → `agentId` 唯一归属 → 单一所有者回退 → 否则**拒绝猜**；
   - 账号一律由成员反查（`FamilyMember.account_id`），不跨设备复用全局默认账号；
   - 一个 agent 下挂多台设备且归属不同、又没传 `deviceId` → 明确拒绝并记 warning，**不借别人的数据**；
   - 网关侧 `mcp_meta` 带 `deviceId`，`_handle_message` 再强制打上 `endpointKey`，双保险。
6. **启动预热真正做到“热”**（`_warm_answer_stack`）
   - 除了导入模块，还实跑一次 KB 检索 + 一次 `preanswer` 数据查询；
   - 实测效果：修复前首问 `ms=16251`，修复后第二问起稳定 `ms≈3400`，不再超 broker 超时。

## 三、运维接口

| 方法 | 路径 | 用途 |
|---|---|---|
| GET | `/api/v1/xiaozhi/mcp-status` | 实时状态：每个接入点的 state/心跳/重连次数 + 每台设备的在线状态（不含 token） |
| GET | `/api/v1/admin/xiaozhi/mcp-bindings` | 设备↔接入点绑定清单（管理员） |
| PUT | `/api/v1/admin/xiaozhi/devices/{device_id}/mcp` | 为设备绑定接入点与成员（`endpoint_url` 留空=用全局 env；URL 加密入库） |
| POST | `/api/v1/admin/xiaozhi/mcp-check` | 立即巡检一次并回写设备状态 |

状态字段：`ready`（已握手，正常）/ `connected`（连上未握手）/ `no_handshake` / `idle_timeout` / `stale` / `disconnected` / `stopped`。

## 四、验证清单

```bash
docker ps --format '{{.Names}}|{{.Status}}' | sort
docker logs zhongyi-xiaozhi-mcp --tail 50
docker exec zhongyi-xiaozhi-mcp cat /app/data/xiaozhi_mcp_status.json
docker exec zhongyi-xiaozhi-mcp /app/.venv/bin/python /app/scripts/xiaozhi_mcp_healthcheck.py
curl -s https://tend.ldityun.com/api/v1/xiaozhi/mcp-status
```

通过标准（**2026-12-11 11:47 实测结果**）：

| 项 | 结果 | 证据 |
|---|---|---|
| 容器常驻 | **PASS** | `zhongyi-xiaozhi-mcp \| Up (healthy)` |
| 双接入点同时在线 | **PASS** | `endpoints{2779051:ready, 2813568:ready}`，`healthy_count=2` |
| broker 握手 | **PASS** | `handshake ok key=2779051/2813568 client=xz-mcp-broker` |
| 连接稳定性（2 分钟、6 次采样） | **PASS** | 全 `ready`，`reconnects=0`，`last_method=ping` |
| **backend 重启不影响接入点** | **PASS** | restart 后 `connected_at` 仍为 `03:46:53`（未变）、`reconnects=0` |
| 工具真实可调用 | **PASS** | `tools/call ... ms=3332` → “最近一次有效血压 113/82 mmHg” |
| 首问冷启动 | **PASS（已修）** | 修复前 16.2s / 37.6s；修复后启动阶段完成预热（`kb-v2 pipeline ready dense=True`），热调用 1.8–3.3s |
| 多设备隔离 | **PASS** | 有绑定设备走自己的成员；无绑定 agent 仅在“全系统只有一个所有者”时回退并打日志；多归属时明确拒绝 |
| 健康自愈 | **PASS** | healthcheck 只读状态文件：`ok endpoints=2779051,2813568` |

## 五、回滚

- 容器：`docker compose -f docker-compose.full.yml -f docker-compose.prod.yml rm -sf xiaozhi-mcp`，
  并给 backend 恢复 `XIAOZHI_MCP_IN_BACKEND=1`（或删掉该行），backend 会像以前一样自己连。
- 代码：备份在 `/opt/zhongyi-agentic/backend/_backup_<时间戳>/`，复制回 `backend/app/src/` 后重建 backend。
- 数据：新表 `xiaozhi_mcp_bindings` 只新增不改旧表；不用时删表即可。

## 七、以后怎么加设备 / 加智能体

**A. 控制台新建或切换到另一个智能体**（会出现新的 agentId 与新接入点）：

```powershell
$env:DEPLOY_PASS='...'
$env:XIAOZHI_MCP_EXTRA_URLS='wss://api.xiaozhi.me/mcp/?token=<新的> wss://api.xiaozhi.me/mcp/?token=<原来的>'
python _scratch/set_mcp_urls.py
```

脚本会写 `XIAOZHI_MCP_URLS`（空格分隔，可多个）、重建 MCP 容器、打印状态。
控制台刷新后，每个已签发的接入点都会显示「已连接」。

**B. 给某台设备绑定专属接入点与成员**（管理端）：

```bash
PUT /api/v1/admin/xiaozhi/devices/{device_id}/mcp
{"endpoint_url": "wss://...", "member_id": "8830ddb9-...", "enabled": true}
```

绑定后这台设备的语音问答只会用该接入点、该成员，不会与其它设备混。

## 八、边界（不许写成已验证）

- **真人对着设备说话**这一步仍需人工：本次已做到“连接常驻 + 握手成功 + 工具真实返回数据 +
  多设备隔离 + backend 重启不掉线 + 容器自愈”。
- 一个 agent 下同时挂多台**不同成员**的设备时，官方 broker 的 `tools/call` 是否携带 `deviceId`
  尚未实测。当前策略：缺 `deviceId` 且归属不唯一时**拒绝回答**而不是猜。
  若实测确实不带，需要一台设备一个 agent（各自签发接入点），再用上面的管理接口逐台绑定。

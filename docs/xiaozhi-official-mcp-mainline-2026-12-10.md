# 小智官方 MCP 主线打通（2026-12-10）

## 结论

生产后端已连上**当前智能体**的官方 MCP 接入点：

```
I [xiaozhi-mcp] answer stack warmed
I [xiaozhi-mcp] started
I [xiaozhi-mcp] connected
```

连接稳定（10 分钟内只连 1 次，无反复重连）。

## 一、"没用 / 未连接"的真实原因

控制台显示「接入点状态：未连接」**不是接入点坏了，是没人连它**。

排查过程：

| 步骤 | 发现 |
|---|---|
| 查设备固件 | 只有 `mcp_server.cc`（把工具暴露给云端），**没有 MCP client** |
| 查后端 | `service/xiaozhi_mcp.py` 已实现反向 MCP server（42KB，完整） |
| 查生产环境变量 | `XIAOZHI_MCP_URL` **有配**，但指向旧 agent |
| 对比 token | 生产 `agentId=2779051`（2026-12-04 签发）<br>用户新给的 `agentId=2813568`（2026-12-10 08:56 签发） |

**根因：用户在控制台新建了智能体（2813568），但生产后端还连着昨天那个（2779051）。**
旧接入点已被替换/失效，所以新控制台页面显示"未连接"，而实际上后端正在另一个 agent 上连接着。

## 二、协议真相：这是「反向 MCP」

探测发现接入点**不是标准的「我是 client 去调云端工具」**，而是反过来：

```
我们建立 WS 连接
  ↓
服务端(xz-mcp-broker, v0.0.1) 先发 initialize        ← 它是 MCP client
  ↓
我们回 initialize result                             ← 我们是 MCP server
  ↓
服务端发 notifications/initialized
  ↓
服务端发 tools/list → 我们回工具清单（kangyang_qa）
  ↓
服务端发 tools/call  → 我们回康养回答
```

`initialize.params.clientInfo.name = "xz-mcp-broker"` 是最直接的证据。

**含义**：这条通道是让**小智官方的 AI 智能体**能调用我们后端的能力
（健康数据/记录/提醒/舌象/报告/症状），不是设备拿来发起对话的。
设备说「小安」→ 官方 MCP 智能体处理 → 需要个人数据时反向调 `kangyang_qa`。

## 三、验证记录

用独立脚本模拟 MCP server 连接（真实 token）：

```
CONNECTED
<<< {"id":0,"jsonrpc":"2.0","method":"initialize","params":{...,"clientInfo":{"name":"xz-mcp-broker","version":"0.0.1"}}}
>>> initialize result
<<< {"jsonrpc":"2.0","method":"notifications/initialized"}
<<< {"id":1,"jsonrpc":"2.0","method":"tools/list","params":{}}
>>> tools/list (kangyang_qa)
(idle — negotiation done)
```

协议完全匹配 `xiaozhi_mcp.py` 的实现。

## 四、修复动作

改动**只涉及一处配置**，代码无需改：

| 项 | 值 |
|---|---|
| 文件 | `/opt/zhongyi-agentic/backend/.env` 第 35 行 |
| 旧 | `XIAOZHI_MCP_URL=...agentId:2779051...` |
| 新 | `XIAOZHI_MCP_URL=...agentId:2813568...` |

操作：
1. 备份 `.env` → `.env.bak_20261210_091233`
2. sftp 读改写，只替换 `XIAOZHI_MCP_URL` / `XIAOZHI_MCP_ENABLED` 两行
3. 新建 `/opt/zhongyi-agentic/docker-compose.mcp.yml` 固化该变量，
   避免下次 `--force-recreate` 时丢失
4. `docker compose -f full -f prod -f mcp up -d --force-recreate backend`
5. 验证：容器内 env 已是 2813568，日志 `connected`

## 五、MCP 暴露的工具

```json
{
  "name": "kangyang_qa",
  "description": "灵动康养问答。所有涉及用户个人数据、健康、康养、血压、睡眠、
                  心率、血氧、用药、饮食记录、舌象、体检报告、症状问题，
                  以及已设置的提醒/闹钟，都必须先调用本工具..."
  "inputSchema": {
    "properties": {"question": {"type": "string", "description": "用户原话"}}
  }
}
```

对应 env：`XIAOZHI_MCP_ACCOUNT_ID` / `XIAOZHI_MCP_MEMBER_ID` / `XIAOZHI_MCP_MEMBER_NAME`
（当前 = 黄磊 `8830ddb9-...`）。

## 六、token 有效期

```
iat: 2026-12-10 08:56:15
exp: 2027-12-10 14:56:15
```

**一年有效期**。到期前需在控制台重新生成并更新 `.env`。
若中途重建智能体/重新生成接入点，同样要更新。

## 七、后续注意

- 该 token 属于凭证，**不得写入文档或仓库**（本文只记录 agentId 与结构）。
- 生产连接是单条 WS；若本地调试脚本也连同一接入点，**会顶掉生产连接**，
  调试完要重启 backend 恢复。
- 验证工具调用是否真正发生：`docker logs zhongyi-backend --since 30m | grep tools/call`
  （日志会打 `[xiaozhi-mcp] tools/call q=... ms=...`）。

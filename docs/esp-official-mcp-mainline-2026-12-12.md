# 小智官方 MCP 主线回归（2026-12-12）

> 用户反馈：“目前不是小智MCP回复，是QWEN或者TTS，ESP设备，必须主线优先使用小智MCP，这条准则永不放弃。”
> 同时要求核实“改过电量和信号优化，改动哪里导致之前 OK 的语音对话出问题了”。

## 1. 结论

两条独立的改动叠加，造成了这次“语音不是小智 MCP 回复”：

| # | 文件 | 改动 | 后果 |
|---|------|------|------|
| 1 | `main/ota.cc` `Ota::GetCheckVersionUrl()` | 把 OTA 默认地址强制改写成 `https://tend.ldityun.com/api/v1/xiaozhi/ota/`，并把 NVS 里 `api.tenclass.net` 一律迁走 | 设备**从不连官方** `api.tenclass.net`，官方智能体（2813568）永远收不到一次 `tools/call`，语音全部由我方网关的 Qwen / 腾讯 TTS 回答 |
| 2 | `main/application.cc` `Application::Start()` | `mqtt` 命名空间里 endpoint 不是自有域名就 `EraseAll()` | 官方 OTA 下发的 broker 配置被删掉，官方 MQTT 链路被彻底掐断 |
| 3 | `main/boards/metalio-claw-4/metalio-claw-4.cc` `IdleCheckCallback()` | 空闲 60s 后 `codec->EnableInput(false)` 关麦克风，日志写 `mic=off wakeword=kept(1)` | WakeNet 收不到 PCM 就等于空转，开机一分钟后设备**再也听不到「小安」**，官方 MCP 对话完全进不去 |

第 3 条是“之前 OK 的语音对话”失效的直接原因：唤醒这一关过不去，后面所有链路都无从谈起。

## 2. 修复

### 2.1 OTA 恢复官方主线优先

`main/ota.cc`：

- 默认 `https://api.tenclass.net/xiaozhi/ota/`；
- NVS 里若残留 `tend.ldityun.com`，自动迁回官方；
- `Application::CheckNewVersion()` 里“官方失败 → 显式降级到自有网关”的分支保留（日志 `switch to gateway`），
  这是**降级**，不是默认路径；
- 保留 NVS 里上次成功的 websocket 配置兜底（后端重启期间不至于整机不可用）。

`main/application.cc`：

- 删除“非自有域名即 `EraseAll`”的 mqtt 判定，改成只打印 endpoint；
- 官方 broker 配置全程保留。

### 2.2 空闲省电收敛为“零语音风险”

`main/boards/metalio-claw-4/metalio-claw-4.cc`：

- 麦克风与 WakeNet **全程常开**（AGENTS.md「唤醒必须常驻」硬规则）；
- 空闲只做一件事：背光降到 30%（720×720 面板最大耗电项）；
- 语音开始 `SetPowerSaveMode(false)` → `ResumeFromIdlePowerSave()` → `Backlight::RestoreBrightness()`；
- 日志改为 `idle power save on: backlight=30% mic=kept wakeword=kept(1)`。

### 2.3 保留的电量 / 信号优化（未回退）

| 项 | 值 | 位置 |
|----|----|------|
| 背光默认亮度 | 55%（空闲 30%） | `DSH_BACKLIGHT_DEFAULT_PERCENT` |
| WiFi 开机 modem sleep | `WIFI_PS_MIN_MODEM`，通话中自动 `WIFI_PS_NONE` | `DSH_WIFI_MODEM_SLEEP` + `WifiBoard::EnableWifiPowerSaveAtBoot()` |
| WiFi 发射功率 | 76 = 19dBm（原厂 48 = 12dBm） | `BOARD_WIFI_MAX_TX_POWER` |

> 说明：`CONFIG_PM_ENABLE`（CPU 动态降频）仍然关闭——本机内部 DRAM 已满，
> 开启会因 `Total discarded 3998 bytes` 链接失败，与本次回归无关。

## 3. 真机验证（COM4，MAC `80:f1:b2:d2:ec:a7`）

修复前（旧固件）：

```
W (...) METALIO_CLAW_4: idle power save on: mic=off wakeword=kept(1) (idle 60s)
# 之后设备不再响应「小安」
```

修复后（本次固件）：

```
I (7192) WifiStation: Got IP: 192.168.100.196
I (7236) Application: DNS ready after 0ms, continue OTA
I (8083) Application: mqtt endpoint from NVS: api.tenclass.net (official mainline kept)
I (8084) MQTT: Connecting to endpoint api.tenclass.net
I (8680) MQTT: Connected to endpoint
I (61977) METALIO_CLAW_4: idle power save on: backlight=30% mic=kept wakeword=kept(1) (idle 60s)
```

官方 OTA 实测（同日，用设备真实 MAC/UUID）：

```json
{"mqtt":{"endpoint":"api.tenclass.net", ...},
 "websocket":{"url":"wss://api.tenclass.net/xiaozhi/v1/","token":"…"}}
```

无 activation code，说明设备已在官方注册。

我方 MCP 常驻容器：

```
$ docker exec zhongyi-xiaozhi-mcp /app/.venv/bin/python /app/scripts/xiaozhi_mcp_healthcheck.py
ok endpoints=2779051,2813568 manager_heartbeat=4s
```

容器内直调 `_answer`（模拟 broker `tools/call`，meta 带 `deviceId=80:f1:b2:d2:ec:a7`、`agentId=2813568`）：

```
identity: ('7d6a50f8-…', '8830ddb9-…', '黄磊')
Q: 我的血压是多少 -> 今天（暂无，取最近记录）最近一次血压 103/72 mmHg（12-11 11:06）
Q: 我的睡眠怎么样 -> … 睡眠 7小时30分钟，其中 深睡 1小时35分钟 …
```

## 4. 验收口径（下一步）

设备已连上官方 MQTT，但要证明“回复来自小智官方 MCP”，必须由**真人对着设备说一句**：

```powershell
# 一边对设备说「小安，我的血压是多少」，一边看 MCP 容器日志
docker logs -f zhongyi-xiaozhi-mcp | findstr /i "tools/call preanswer kangyang"
```

预期：出现 `tools/call` 与该次问答的 `preanswer`/`_answer` 日志；设备回复音色为小智官方音色
（不是我方腾讯 TTS 音色），且不出现 `idle power save on: mic=off`。

## 5. 相关文件

- 固件：`_scratch/MetalioClaw4/main/ota.cc`、`main/application.cc`、
  `main/boards/metalio-claw-4/metalio-claw-4.cc`、`main/boards/metalio-claw-4/config.h`
- 备份参照：`_scratch/MetalioClaw4_full_53d1c11`（12-09 全量源码快照，无省电改动）
- MCP 服务：`zhongyi-agentic/backend/app/src/service/xiaozhi_mcp.py`
- 登记册：`docs/ISSUE_REGISTER.json` → `ESP-019`

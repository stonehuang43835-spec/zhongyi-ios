# 实时语音接入管理端：Qwen-Audio-Live 校正（2026-12-07）

## 1. 问题

管理端「模型配置中心 → 实时语音」显示 `API易 · qwen3.5-omni-flash-realtime`，与用户实际提供的
`Qwen-Audio-3.1-Live`（阿里云百炼）不一致；用户明确指出该行本应是**备选**，主用应是 3.1-live。

## 2. 根因

- 模型配置中心是 2026-12-01 建的**静态目录**：`capability_config.py` 里 `voice_realtime` 写死
  `providers=[API易]`、`model.env=L3_MODEL`、默认 `qwen3.5-omni-flash-realtime`。
- 2026-12-03 接 Qwen-Audio-Live 时只改了 `qwen_realtime.py` / `voice_controller.py`，**没有回改目录**；
  且 `L3_MODEL` 全仓库无读取方，页面显示的是目录默认值，不是运行时真实模型。
- 真实链路一直是：接入点 URL `?model=qwen-audio-3.1-live`，`session.model=qwen-audio-4.0-realtime-preview`
  （3.1-live 不支持 duplex，见 `docs/qwen-audio-live-pilot.md`）。所以"之前调试成功"的参数没有丢，
  只是管理端没有体现。
- Qwen 失败时的真实兜底是腾讯 ASR→LLM→TTS 级联（`qwen_configured()` / `realtime_failed`），
  API易那项此前**连运行时入口都没有**，只在页面「测试连接」时连过一次 WSS。

## 3. 改动

| 文件 | 改动 |
|---|---|
| `backend/app/src/service/capability_config.py` | 新增 `aliyun` 服务商（`QWEN_API_KEY`/`QWEN_WORKSPACE_ID`，Key 镜像 `DASHSCOPE_API_KEY`）；`voice_realtime` 主服务商改为阿里云、备选 API易；主模型 env 改 `QWEN_LIVE_ENDPOINT_MODEL`（默认 `qwen-audio-3.1-live`）；`extra_env` 固定会话模型 `qwen-audio-4.0-realtime-preview`；新增真实 Qwen Live 握手测试（`_test_qwen_live`）；`status_env_any` 支持 QWEN/DASHSCOPE 任一 Key；阿里云模型下拉内置 3 个 |
| `backend/app/src/service/qwen_realtime.py` | URL 接入点模型改读 `QWEN_LIVE_ENDPOINT_MODEL`（默认 3.1-live），`session.model` 仍读 `QWEN_LIVE_MODEL`；日志区分 endpoint/session |
| `backend/app/src/controller/voice_controller.py` | `/voice/qwen` 同上；日志打印接入点与会话模型 |

`/voice/companion/stream`（手机/ESP 实时语音）与 `/voice/qwen` 共用同一套环境变量，因此两端同时生效。

## 4. 行为

- 管理端「实时语音（Qwen-Audio-Live）」：主服务商阿里云百炼，主模型 `qwen-audio-3.1-live`，Key 掩码；
  「重新抓取」返回内置 3 个模型；「测试连接」发真实 `session.update` 等 `session.updated`；
  「整体健康检查」对实时语音执行同一握手，不再测 API易占位模型。
- 保存后立即注入 `QWEN_API_KEY` / `QWEN_WORKSPACE_ID` / `QWEN_LIVE_ENDPOINT_MODEL`（以及会话模型默认值），
  重启由 `load_into_env()` 恢复。
- API易仍列在服务商里，作为备选入口；运行时兜底仍是腾讯级联（未新增 API易实时兜底）。

## 5. 验证

离线（不连库/不连网）：`python _scratch/test_realtime_admin_wiring.py` → 24 项 PASS，覆盖目录顺序、
环境注入、env 兜底展示、`status_for`、QWEN/DASHSCOPE 任一 Key、aliyun/apiyi 派发、握手 URL/session/鉴权头。

生产（2026-12-07 11:42 部署完成，backend 重建，worker/beat 未动）：

| 验收项 | 结果 |
|---|---|
| 清单接口 | `voice_realtime` = 阿里云百炼（Qwen-Audio-Live）· `qwen-audio-3.1-live`，source=env |
| 单项测试 | 200，3.0s，「会话握手成功（接入点 qwen-audio-3.1-live / 会话模型 qwen-audio-4.0-realtime-preview）」 |
| 模型抓取 | 200，内置 3 个（3.1-live / 4.0-realtime-preview / 3.1-realtime-flash） |
| 整体健康检查 | **8 / 8 通过**，实时语音为真实 Qwen Live 握手（不再是 API易占位） |
| 稳定性 | 每一步后 `membership/plans` 均 200；部署后约 2 分钟启动期短暂 502 后恢复 |
| 页面 | `/admin/capabilities` 显示「实时语音（Qwen-Audio-Live）」「阿里云百炼 · qwen-audio-3.1-live」；控制台 0 错误 |
| 截图 | `_scratch/admin_capabilities_20261207_fixed.png`、`_scratch/admin_capabilities_20261207_realtime.png` |

复验脚本：`_scratch/realtime_admin_verify.py`、`_scratch/admin_realtime_ui_check_20261207.js`。

**未覆盖**：真人对着手机/ESP 设备说一句话的端到端验收（需要设备与麦克风），本次只验证到后端握手与真实上游会话建立。

## 6. 回滚

- 代码回滚：`/opt/zhongyi-agentic/backend/_backup_<时间戳>/` 里的三个文件复制回 `backend/app/src` 后重建 backend；
- 配置回滚：管理端删除实时语音凭证（DELETE），重启后回到 `.env`；`.env` 的 `QWEN_LIVE_ENDPOINT_MODEL`
  不设时默认仍是 `qwen-audio-3.1-live`，与修复前一致。

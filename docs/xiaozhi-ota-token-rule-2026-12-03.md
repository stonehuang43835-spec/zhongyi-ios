# 小智设备鉴权规则：只认 OTA 下发的一机一 token

> 生效：2026-12-03；生产后端已部署。适用于 Metalio Claw4 及所有 xiaozhi 协议设备。

## 适用范围（重要）

- **只有 Metalio / xiaozhi 设备**在 `/api/v1/xiaozhi/v1/` 使用 OTA 下发的设备 token。
- **Android / HarmonyOS / iOS / Web 手机端不走这个 token**：继续使用登录 JWT，语音仍走
  `/api/v1/voice/qwen`（Qwen）或 `/api/v1/voice/companion`（腾讯 ASR/TTS + LLM）。
- 本次规则**不修改** `VOICE_TTS_PROVIDER`、Qwen key、腾讯云凭证或手机端语音链路。

## 规则

1. **设备身份 token 只来自 OTA**  
   `POST /api/v1/xiaozhi/ota/` 返回：
   ```json
   "websocket": {
     "url": "wss://tend.ldityun.com/api/v1/xiaozhi/v1/",
     "token": "<该设备独立 token>"
   }
   ```
   设备用这个 token 连 `/api/v1/xiaozhi/v1/?token=...`。
2. **一机一 token**  
   `ensure_device(device_id)` 首次写入 `secrets.token_urlsafe(24)`，之后同一 MAC 复用同一 token；
   `reset_device_token(device_id)` 可轮换。
3. **生产禁止全局 token 兜底**  
   `XIAOZHI_DEVICE_TOKEN` / `lingdong-device-dev` 仅在
   `XIAOZHI_ALLOW_GLOBAL_TOKEN=1` 的联调环境允许；生产默认拒绝。
4. **不把 token 当语音大模型 key**  
   该 token 只用于设备网关鉴权，不代表 OpenAI/DashScope/Qwen 等 LLM 凭证；
   LLM 凭证仍走服务端环境变量/模型配置中心，不下发给设备。

## 实测（2026-12-03）

- 用 OTA 返回的 token 连接网关：
  ```
  ACCEPT {"type":"hello","transport":"websocket","session_id":"80:f1:b2:d2:ec:a7-..."}
  ```
- 用全局旧 token `lingdong-device-dev` 连接：
  ```
  REJECT InvalidStatus: server rejected WebSocket connection: HTTP 403
  ```

## 代码位置

- `zhongyi-agentic/backend/app/src/controller/xiaozhi_controller.py`
  - OTA 响应 `websocket.token`
  - `_resolve_device`：只查 `XiaozhiDevice.token`；全局 token 需显式开关
- `zhongyi-agentic/backend/app/src/service/xiaozhi_gateway.py`
  - `ensure_device` / `auth_device` / `reset_device_token`
- 管理端设备列表/重置 token：`/api/v1/admin/xiaozhi/*`

## 回滚

- 代码回滚：`_scratch/deploy_backend_fix.py` 的备份目录；
- 联调临时放开全局 token：
  ```
  XIAOZHI_ALLOW_GLOBAL_TOKEN=1
  ```
  仅限测试环境，生产不得开启。

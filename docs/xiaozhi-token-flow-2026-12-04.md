# 小智设备 token 链路（2026-12-04 复核）

## 结论

Metalio 的设备 token **不是从固件里破解或原厂预置的**，而是我方 OTA 接口按 MAC 下发的一机一 token：

```
设备启动
  → POST /api/v1/xiaozhi/ota/   {"mac_address": "80:f1:b2:d2:ec:a7"}
  → xiaozhi_gateway.ensure_device(mac)
      首次：XiaozhiDevice(token=secrets.token_urlsafe(24))
      再次：按 mac 查回同一行，复用 token，只刷新 last_seen
  → OTA 响应 websocket.url / websocket.token
  → 固件 ota.cc 把 websocket 对象写入 NVS("websocket")
  → websocket_protocol.cc 读 NVS token 连 /api/v1/xiaozhi/v1/?token=...
```

后端鉴权 `_resolve_device(token)` 按 token 查设备；生产默认只认 OTA 下发的一机一 token，
`XIAOZHI_ALLOW_GLOBAL_TOKEN` 默认关闭。重置 token 走 `POST /api/v1/xiaozhi/admin/devices/{id}/reset-token`，
设备下次 OTA 生效。

## 代码位置

| 位置 | 作用 |
|---|---|
| `backend/app/src/controller/xiaozhi_controller.py` `ota()` | 接收 MAC，调用 `ensure_device`，返回 `websocket.{url,token}` + `server_time` |
| `backend/app/src/service/xiaozhi_gateway.py` `ensure_device()` | 首建/复用 `XiaozhiDevice.token` |
| `backend/app/src/controller/xiaozhi_controller.py` `_resolve_device()` | WS 按 token 查设备；全局 token 仅显式开关 |
| `_scratch/MetalioClaw4/main/ota.cc` | 解析 `websocket` 对象，写入 NVS 命名空间 `websocket` |
| `_scratch/MetalioClaw4/main/protocols/websocket_protocol.cc` | `Settings("websocket").GetString("token")`，连接时带 token |

## 生产实测（2026-12-04）

1. OTA 调用（MAC `80:f1:b2:d2:ec:a7`）返回：
   - `websocket.url = wss://tend.ldityun.com/api/v1/xiaozhi/v1/`
   - `websocket.token = I9Vb8UZn…dDcM`
2. 读设备 NVS（0x3C000，840K）解析：
   - `websocket:url = wss://tend.ldityun.com/api/v1/xiaozhi/v1/`
   - `websocket:token = I9Vb8UZn…dDcM`（与 OTA 完全一致）
   - `wifi:ota_url = https://tend.ldityun.com/api/v1/xiaozhi/ota/`
3. 设备用该 token 重连，后端日志：
   - `WebSocket /api/v1/xiaozhi/v1/ [accepted]`
   - `[xiaozhi] session device=80:f1:b2:d2:ec:a7 member=2f0698bd… family=我的家庭 mode=family`
   - `[xiaozhi] hello device=80:f1:b2:d2:ec:a7 version=1 transport=websocket`
   - `GET /api/v1/xiaozhi/device-binding?...&token=I9Vb8UZn…dDcM` → 200。

4. 可复现脚本：`_scratch/verify_xiaozhi_token.py`
   - 拉 OTA token → 读 NVS token → 比较；
   - 输出 `PASS: 设备令牌来自 OTA 下发，并由固件写入 NVS websocket/token`。

## 注意

- 文档不记录完整 token；需要核对时跑脚本或看 OTA 响应。
- 设备换 MAC/清 NVS 后 OTA 会复用同 MAC 的 token（除非 admin reset）；不要手工改 NVS token。
- 之前讨论的“原厂 test-token”是出厂测试值，已被本链路覆盖，不参与问答鉴权。

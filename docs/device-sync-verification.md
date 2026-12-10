# 设备接入端到端验收（模拟手机/手环，无 APP）

- 适用项目：`D:\DSH\zhongyi`（「灵动康养云」多智能体中医问诊系统）
- 脚本：`scripts\device-sync-verify.ps1`（Windows PowerShell 5.1，ASCII 源码/输出，原始字节 UTF-8 解码）
- 报告：`docs\device-sync-report.md`（详细）与 `docs\device-sync-report.txt`（ASCII 摘要，每次运行覆盖）
- 定位：验证「手机/手环 → 后端自动读取健康数据」全链路：配对发 token → 设备上报（幂等）→ 查询/汇总/日序列 → 第三方导出导入 → 目标/事件联动 → 撤销后 401。**不包含 APP 开发**，上报协议即未来 APP 可直接复用的 HTTP 契约。

> 一句话：`powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\device-sync-verify.ps1`；全过 exit 0，失败 exit 1，设备后端未部署时目标部分 SKIP。

---

## 1. 前置条件

- 7 个容器 healthy（`docker ps`），后端 `http://localhost:7640/health` 正常；
- 演示账号 `records_demo@example.com / Demo123456`（默认成员王小明，含体检/目标等档案数据）；
- 设备后端已部署（`/api/v1/devices` 出现在 OpenAPI）；未部署时脚本自动 SKIP 设备项；
- Apple Health 导入夹具：`zhongyi-agentic/backend/tests/fixtures/devices/apple_health_sample.xml`（存在才测试导入）。

脚本默认先等 backend 容器 uptime ≥ 90s（`-SkipWaitStable` 可跳过），避免并行开发重启导致的瞬时失败。

## 2. 模拟上报协议（未来 APP 对接）

### 2.1 配对流程

```
POST /api/v1/devices            (JWT, 登录态)
  body: {"member_id":"<成员id>","name":"Simulated Mi Band","platform":"xiaomi","device_model":"Mi Band 9"}
  resp: Data.pairing_code（6 位，10 分钟有效）+ Data.device_id

POST /api/v1/devices/pair       (无需登录，凭配对码)
  body: {"pairing_code":"982118"}
  resp: Data.device_id + Data.ingest_token（明文仅返回一次，服务端只存 sha256）
```

### 2.2 设备上报（手环/APP 直连）

```
POST /api/v1/devices/ingest
  Header: X-Device-Token: <ingest_token>
  body: {
    "metrics": [
      {"type":"heart_rate","value":72,"unit":"bpm","start_at":"2026-11-20T03:12:00"},
      {"type":"steps","value":8000,"unit":"steps","start_at":"2026-11-20T00:00:00","end_at":"2026-11-20T20:00:00"},
      {"type":"sleep","value":7.2,"unit":"h","start_at":"2026-11-19T23:00:00","end_at":"2026-11-20T06:30:00"},
      {"type":"blood_pressure","systolic":135,"diastolic":85,"unit":"mmHg","start_at":"2026-11-20T03:27:00"},
      {"type":"spo2","value":98,"unit":"%","start_at":"2026-11-20T02:42:00"}
    ]
  }
  resp: Data = {total, inserted, skipped, duplicates, invalid, status(ok/partial), errors[], log_id, last_sync_at}
```

- **血压**必须给 `systolic`/`diastolic`（否则该条 invalid，`status=partial`）；
- 时间字段建议用 **UTC ISO8601**（后端容器时钟为 UTC；查询窗口按服务端 now 计算）；
- 登录态也可用 `POST /api/v1/devices/{id}/sync`（同 body）做手动同步；
- 云端推送可用 `POST /api/v1/devices/{id}/webhook`（`X-Device-Token` + `X-Signature: sha256=HMAC`）。

### 2.3 本次模拟的 5 类 12 条指标

| 类型 | 条数 | 示例 |
|---|---|---|
| 心率 heart_rate | 3 | 72/75/70 bpm |
| 步数 steps | 3 天 | 8000/6500/7200 步 |
| 睡眠 sleep | 2 晚 | 7.2h / 6.5h（含起止时间） |
| 血压 blood_pressure | 2 | 135/85、128/82 mmHg |
| 血氧 spo2 | 2 | 98% / 97% |

## 3. 脚本断言（14 项）

| # | 断言 | 通过条件 |
|---|---|---|
| 1 | demo 登录 + 默认成员 | 200 + member_id |
| 2 | 设备 API 可用性 | OpenAPI 含 `/api/v1/devices`（否则后续 SKIP） |
| 3 | 创建设备（xiaomi） | 200 + 6 位 pairing_code |
| 4 | pair 换 ingest_token | 200 + device_id + token（仅一次） |
| 5 | 首次上报 12 条 | HTTP 200 且 `inserted=12` |
| 6 | 重复同一批（幂等） | `inserted=0` 且 `skipped>0` |
| 7 | GET devices 列表 | 200 且列表包含新设备 |
| 8 | GET device logs | 200 且 sync log ≥1 |
| 9 | GET wearables/metrics（heart_rate） | 200 且 ≥3 条 |
| 10 | GET wearables/summary | 200 且摘要含心率/步数/睡眠/血压 |
| 11 | GET wearables/daily（steps） | 200 且 points ≥1 |
| 12 | Apple Health XML 导入 | `parsed>0`（夹具存在 + import API 可用；否则 SKIP） |
| 13 | 联动 | 出现 `device_metric_import` 时间线事件 **或** 血压/体重目标 `current_value` 变化 |
| 14 | 撤销后上报 | PATCH status=revoked 后 ingest 返回 **401** |

- 每次运行都会**新建一台设备**（dedupe_key 含 device_id），因此首轮上报应 inserted=12；重复批次才被去重；
- 导入步骤会另外创建一台 `platform=apple_health` 的设备（import 端点按设备平台选择适配器），再用 JSON `{content, filename, platform}` 提交 XML 内容；
- 目标联动通过 `GET /records/members/{id}/goals` 对比 ingest 前的血压目标 current_value，或时间线 `event_type=device_metric_import`。

## 4. 与 smoke / ci 的关系

- `scripts\smoke-test.ps1`：新增第 25 项 **wearables summary**（demo token → `GET /members/{id}/wearables/summary?days=7`）；接口未部署（404/405）时 INFO 跳过，仍保持原有 24 项全过。
- `scripts\ci.ps1`：step6 关键接口探针新增 `wearables`（未部署 INFO skip），其余探针不变；`ci.ps1 -NoBuild` 用于提交前快速回归。
- 本脚本用于交付/深挖验收：比 smoke 更完整地验证「配对→上报→幂等→查询→导入→联动→撤销」业务闭环。

## 5. 失败排查

| 现象 | 原因 | 处理 |
|---|---|---|
| 第 2 项 SKIP | 设备后端未部署（OpenAPI 无 `/api/v1/devices`） | 等 task-40/41 部署后重跑 |
| 首次上报 `inserted<12` / `status=partial` | 指标字段不合法（如血压缺 systolic/diastolic）或单位/时间不合法；看 `errors[]` | 按错误明细修正 payload（本脚本已完成 UTC + 血压字段适配） |
| 重复批次 `inserted>0` | dedupe_key 不稳定（如 start_at 每次变化） | 用固定时间或同一批数据重试 |
| metrics 查询返回 0/少量 | 查询窗口默认最近 30 天且以服务端 now 为准；时区不一致会漏数据 | 统一用 UTC 时间上报 |
| Apple 导入 500/400 | 设备 platform 与文件格式不匹配、夹具缺失、适配器解析异常 | import 端点按**设备 platform**选适配器；Apple Health 需 `platform=apple_health` + XML 内容 |
| 联动 FAIL | 目标无血压/体重项，或目标联动只在 import/webhook 路径生效 | 先跑一次 `goals/rebuild`；确认时间线出现 `device_metric_import` |
| 撤销后仍 200 | 撤销未生效（PATCH status 被忽略） | `GET /devices` 确认 status=revoked；必要时 DELETE |
| 全 SKIP 但脚本 PASS | 设备后端未部署（SKIP 允许） | 部署后重跑，目标转为真实断言 |

## 6. 安全与限制

- ingest token 只存储 sha256、明文仅一次返回；撤销后立即 401；
- 设备归属成员做权限校验（越权 403）；webhook 需 HMAC 签名；
- 本脚本只创建/撤销「模拟设备」并写入模拟指标，不修改其它业务数据；导入夹具为小样本；
- 未覆盖：手机 APP、云端 OAuth 拉取（Fitbit/Garmin 等，见 `docs/device-adapters.md` 占位说明）、生产级限流/审计。

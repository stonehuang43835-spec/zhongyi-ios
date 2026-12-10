# 设备接入（手机 / 手环健康数据自动读取）

> 深挖 ⑤：手机 APP / 手环把健康数据自动上报到后端（不含 APP 开发）。
> 后端实现：`zhongyi-agentic/backend/app/src/service/device_service.py`、
> `.../controller/device_controller.py`；测试：`backend/tests/test_devices.py`（59 条）。

- [1. 能力与模型](#1-能力与模型)
- [2. 配对与 token 流程](#2-配对与-token-流程)
- [3. 上报协议](#3-上报协议)
- [4. 指标白名单与归一化](#4-指标白名单与归一化)
- [5. 去重与同步日志](#5-去重与同步日志)
- [6. API 清单](#6-api-清单)
- [7. 查询与汇总](#7-查询与汇总)
- [8. 安全设计](#8-安全设计)
- [9. 适配器扩展点（task-41）](#9-适配器扩展点task-41)
- [10. 数据保留与运维](#10-数据保留与运维)
- [11. 实测](#11-实测)

---

## 1. 能力与模型

| 能力 | 说明 |
|---|---|
| 设备绑定 | 登录用户在某个家庭成员下创建设备 → 6 位配对码（10 分钟有效） |
| 配对换票 | APP 用配对码换 **ingest token**（明文仅一次，服务端存 sha256）+ webhook 签名密钥 |
| 自动上报 | APP/手环带 `X-Device-Token` 批量上报，幂等（同一条数据重复上报不会重复入库） |
| 查询 | 按成员/指标类型/时间窗查询原始指标 |
| 汇总 | 最近 N 天各类型最新值、均值、累计步数、睡眠均值、最新血压 |
| 日序列 | 按天聚合（步数/能量/距离 sum，其余 mean），给趋势图用 |
| 同步日志 | 每次上报一条 `device_sync_logs`（total/inserted/skipped/status/message） |
| 适配器扩展 | `import`（文件导入）与 `webhook`（第三方推送）可插拔，见文档第 9 节 |

模型（`app/src/model/records_models.py`，启动自动建表；**勿改字段名**）：

```text
member_devices     id/member_id/name/platform/device_model/external_id/
                   pairing_code/pairing_expires_at/ingest_token_hash/
                   status(pending|active|revoked)/last_sync_at/last_metric_at/device_meta
device_sync_logs   id/device_id/member_id/source/data_type/records_total/
                   records_inserted/records_skipped/status(ok|partial|error)/message/payload_hash
wearable_metrics   id/member_id/device_id/metric_type/value/value_text/unit/
                   start_at/end_at/source/dedupe_key(unique)/raw
```

关系：一个 `family_members` 可有多个设备；指标按 `member_id` 归属，`device_id` 记录来源设备；
删除设备时日志清理、指标 `device_id` 置空（保留历史数据）。

---

## 2. 配对与 token 流程

```text
[用户，登录态]                          [APP / 手环，无登录态]
POST /devices {member_id,name,platform}
  → device_id + pairing_code(6位) + expires(10min)
         │
         │  用户把配对码输入 APP / 扫码
         ▼
                              POST /devices/pair {pairing_code, external_id?}
                                → device_id + ingest_token(dev_xxx，仅一次)
                                + webhook_secret(仅一次，webhook 用)
                                → device.status=active
         │
         │  之后每次自动上报：
         ▼
                              POST /devices/ingest
                                Header: X-Device-Token: dev_xxx
                                Body:  {metrics:[...]}
```

- 配对码：6 位纯数字、唯一（仅与"未过期 pending"设备去重）、10 分钟有效；
  重复使用返回 400「配对码已被使用」，过期返回 400「配对码已过期」，不存在返回 404。
- ingest token：`dev_` + `secrets.token_urlsafe(32)`；服务端只存 **sha256**，无法反查。
  泄漏后可 `PATCH /devices/{id} {"status":"revoked"}` 立即失效（撤销后上报 401）。
- 撤销后设备不能"恢复"，需删除后重新配对新设备（避免复用旧 token）。
- webhook_secret 存 `device_meta`（普通设备查询接口不会返回，仅 pair 响应一次）。

---

## 3. 上报协议

```http
POST /api/v1/devices/ingest
X-Device-Token: dev_xxx
Content-Type: application/json

{
  "source": "app",
  "data_type": "apple_health",          // 可选，原始格式标识（写日志用）
  "metrics": [
    {"type": "heart_rate", "value": 72, "unit": "bpm", "start_at": "2026-11-20T08:00:00Z"},
    {"type": "steps", "value": 8000, "unit": "count", "start_at": "2026-11-20T00:00:00+08:00"},
    {"type": "sleep", "value": 7.5, "unit": "h", "start_at": "2026-11-19T23:00:00Z", "end_at": "2026-11-20T06:30:00Z"},
    {"type": "blood_pressure", "value": "120/80", "start_at": "2026-11-20T08:00:00Z"},
    {"type": "blood_pressure", "systolic": 118, "diastolic": 76, "start_at": "2026-11-20T20:00:00Z"}
  ]
}
```

字段约定：

| 字段 | 必填 | 说明 |
|---|---|---|
| `type` / `metric_type` | ✅ | 白名单（见第 4 节），支持别名 `hr/bp/spo2/...` |
| `value` | value/value_text 二选一 | 数值；血压可传 `"120/80"` |
| `value_text` | 同上 | 定性/文本值（如体温也可 `"36.8"`） |
| `unit` | 否 | 缺省按指标补默认单位 |
| `start_at` | ✅ | ISO8601 / `YYYY-MM-DD HH:MM:SS` / epoch 秒或毫秒；带时区会换算为 UTC |
| `end_at` | 否 | 区间指标（睡眠等）；不能早于 start_at |
| `systolic`/`diastolic` | 血压二选一 | 血压结构化写法 |
| `raw` | 否 | 原始片段（JSON，便于追溯） |

响应（统一信封，`Data` 关键字段）：

```json
{
  "total": 5, "inserted": 4, "skipped": 1, "duplicates": 1, "invalid": 0,
  "status": "ok", "errors": [], "log_id": "…", "last_sync_at": "2026-11-20T08:00:05"
}
```

- `status`：`ok`（全部成功或全重复）/ `partial`（部分非法，仍有插入）/ `error`（全部非法）；
- 单次最多 500 条（`MAX_BATCH_SIZE`），超出 400；空数组 400；非法指标类型/时间 400。
- 登录态也可以 `POST /devices/{id}/sync` 用同样 body 补录（允许 pending 设备，方便调试）；
- 未来 APP SDK 只需实现「配对接口 + 定时批量 ingest」，不需要登录态。

---

## 4. 指标白名单与归一化

| metric_type | 中文 | 默认单位 | 备注 |
|---|---|---|---|
| heart_rate | 心率 | bpm | 别名 hr/pulse |
| steps | 步数 | count | 累计型 |
| sleep | 睡眠 | h | 建议传 end_at（睡眠区间） |
| spo2 | 血氧 | % | 别名 oxygen/o2 |
| blood_pressure | 血压 | mmHg | value="120/80" 或 systolic/diastolic |
| weight | 体重 | kg | |
| temperature | 体温 | °C | |
| stress | 压力 | score | |
| glucose | 血糖 | mmol/L | 别名 bg/blood_glucose |
| active_energy | 活动能量 | kcal | 累计型，别名 calories |
| distance | 距离 | km | 累计型 |

归一化规则：类型别名映射 → 白名单校验 → 时间解析（时区统一转 UTC naive）→ 默认单位补齐 →
血压复合值拆解（value=收缩压，value_text="收缩压/舒张压"）。非法条目不会中断整批，
而是记入 `errors[{index,error}]` 并计入 `invalid`。

---

## 5. 去重与同步日志

- `dedupe_key = sha256(device_id | metric_type | start_at | value | unit)`（64 hex，DB 唯一索引）；
  `value` 用 `%.6f` 归一（去尾 0），血压用 `value_text` 参与指纹；
- 同一设备同类型同时间同值同单位重复上报 → `duplicates+1`、`skipped+1`，不重复入库；
- 批内重复也会被去重；并发插入撞唯一索引时按 duplicates 处理（保存点回滚，不影响整批）；
- 每次上报写一条 `device_sync_logs`：
  `records_total / records_inserted / records_skipped / status / message(错误明细 JSON) / payload_hash(sha256)`
- 设备行更新 `last_sync_at` 与 `last_metric_at`（最近一条指标的业务时间，非上报时间）。

---

## 6. API 清单

统一信封 `{RequestId, Code, Message, HostId, Data, Success}`；错误由全局异常处理器转 4xx/5xx。

| 方法 | 路径 | 鉴权 | 说明 |
|---|---|---|---|
| POST | `/api/v1/devices` | 登录 | 创建设备 → 配对码（`member_id/name/platform/device_model/external_id`） |
| POST | `/api/v1/devices/pair` | 配对码 | 换 `ingest_token` + `webhook_secret`（明文仅一次） |
| POST | `/api/v1/devices/ingest` | `X-Device-Token` | 批量上报（幂等） |
| POST | `/api/v1/devices/{id}/sync` | 登录 | 登录态补录（同 body） |
| GET | `/api/v1/devices?member_id=&status=&limit=` | 登录 | 设备列表（缺省=账号可见全部成员） |
| GET | `/api/v1/devices/{id}/logs?limit=` | 登录 | 同步日志 |
| PATCH | `/api/v1/devices/{id}` | 登录 | `name/status/device_model/external_id/device_meta` |
| DELETE | `/api/v1/devices/{id}` | 登录 | 删除（清日志、解绑指标） |
| GET | `/api/v1/members/{id}/wearables/metrics` | 登录 | 指标查询（`metric_type/from/to/limit/days`） |
| GET | `/api/v1/members/{id}/wearables/summary?days=7` | 登录 | 汇总 |
| GET | `/api/v1/members/{id}/wearables/daily?metric_type=steps&days=14` | 登录 | 日序列 |
| POST | `/api/v1/devices/{id}/import` | 登录 | 文件导入（multipart/JSON，懒加载适配器；未实现返回 501） |
| POST | `/api/v1/devices/{id}/webhook` | Token + 签名 | 第三方推送（懒加载适配器；未实现返回 501） |

权限：全部成员维度接口复用 `records_service.assert_member_access`
（家庭 owner 可读写全家成员；成员绑定账号仅本人；其它账号 403）。
设备 token 接口（pair/ingest/webhook）不校验登录态，只校验 token/配对码/签名。

---

## 7. 查询与汇总

### 7.1 `GET /members/{id}/wearables/metrics`

`metric_type` 缺省返回全部；`from`/`to` 支持 ISO8601/epoch；`days` 在未给 `from` 时按最近 N 天
（默认 30，上限 3650）；`limit` 默认 100（≤500），按 `start_at` 倒序。
返回 `{items:[{metric_type,metric_label,value,value_text,unit,start_at,end_at,source,device_id}], total, from, to}`。

### 7.2 `GET /members/{id}/wearables/summary?days=7`

```json
{
  "member_id": "…", "days": 7, "from": "…", "to": "…",
  "metric_count": 42, "metric_types": ["blood_pressure", "heart_rate", "sleep", "steps"],
  "types": {
    "heart_rate": {"count": 20, "latest": 72, "mean": 74.3, "min": 58, "max": 96, "unit": "bpm", "latest_at": "…"},
    "steps": {"count": 7, "latest": 8000, "total": 52000.0, "mean_daily": 7428.57, "unit": "count"}
  },
  "steps_total": 52000.0, "steps_daily_avg": 7428.57, "observed_days": 7,
  "sleep_avg_hours": 7.1,
  "blood_pressure_latest": {"value": 118, "value_text": "118/76", "unit": "mmHg", "at": "…"}
}
```

累计型（steps/active_energy/distance）给 `total`+`mean_daily`+`observed_days`（日均按"有数据的天数"算，避免 90 天窗口里只有 1 天数据被稀释），其余给 `mean/min/max`。

### 7.3 `GET /members/{id}/wearables/daily?metric_type=steps&days=14`

按天聚合：累计型 sum、其余 mean；返回 `{series:[{date,value,count}], total, unit, ...}`。

---

## 8. 安全设计

| 面 | 设计 |
|---|---|
| token 存储 | 只存 sha256；明文仅 pair 响应一次；日志/查询接口永不返回 |
| token 作用域 | 仅能写所属设备的数据，且写入成员由 device 绑定关系决定（客户端不能指定 member_id） |
| 撤销 | `PATCH status=revoked` 后 ingest 立即 401；撤销不可逆（防旧 token 复活） |
| 配对码 | 6 位数字、10 分钟、单次使用、仅 pending 可用；错误/过期语义区分 404/400 |
| 权限 | 成员维度查询/管理复用 records 权限（403）；设备 token 接口天然与账号解耦 |
| 签名 | webhook 需 `X-Signature: sha256=<HMAC-SHA256(webhook_secret, raw_body)>`，常数时间比较 |
| 数据最小化 | 同步日志只存 payload 指纹，不存原始大 payload；`raw` 由客户端可选提供 |
| 建议 | 生产环境建议：ingest 限流（如每设备 60 次/分钟）、token 定期轮换（重新配对）、审计异常地区上传 |

**已知未做（可后续）**：ingest 接口暂未接入限流中间件（`RateLimitMiddleware` 目前只保护
`/chat/generate`，可扩展为路径列表）；设备级速率限制、异常检测（步数突变等）未实现。

---

## 9. 适配器扩展点（task-41）

`import` 与 `webhook` 两个端点在本任务实现（鉴权 / 签名 / 日志 / 配额 / 入库），
**解析逻辑**通过懒加载 `app.src.devices` 适配器包获得：

- 适配器包已存在（task-41 已实现 apple_health / health_connect / huawei_health / xiaomi /
  garmin / fitbit / generic 的平台解析）：文件、JSON、Webhook 原文解析后交给本服务
  `normalize_metric` 归一化 → `dedupe_key` 去重 → 入库 + 同步日志；
- 包不存在或未实现对应函数：返回 `501 Code=NotImplemented`（不影响设备直传 ingest）；
- 适配器抛解析错误（`AdapterError` 继承 `ValueError`）：控制器转成 `400`
  `RecordsValidationError`，不会出现 500。

仓库内契约（`backend/app/src/devices/__init__.py`，已由 task-41 实现）：本控制器按
`parse_import` / `parse_webhook` → `get_adapter(platform).parse_import` 的顺序查找，
按函数签名过滤参数并兼容 async；适配器返回值可以是 `[{type, value, unit, start_at, ...}]`
或 `{"metrics": [...]}`。

```python
async def parse_import(platform, filename, content,
                       content_type, payload, device, **kwargs) -> list[dict]: ...
async def parse_webhook(platform, payload, headers,
                        content, content_type, device, **kwargs) -> list[dict]: ...
# 多平台场景亦可导出 get_adapter(platform) -> 适配器对象（含 parse_import/parse_webhook）
```

新增平台只需在 `app/src/devices/` 内实现适配器并注册（task-41 的 ADAPTERS/detect 机制），
**无需修改本控制器**。

---

## 10. 数据保留与运维

- **一对一/一对多**：指标按成员归属；设备删除后指标保留（device_id 置空），避免历史体检数据丢失；
- **保留策略建议**：原始高频指标（心率）保留 180 天，聚合日序列长期保留；当前未实现定时清理，
  可加定时任务（`worker` 容器已存在）按 `start_at` 分区归档；
- **容量估算**：心率每分钟 1 条 ≈ 1440 条/天/人，建议 APP 侧批量上报（如 15 分钟一批），
  服务端 `MAX_BATCH_SIZE=500`；
- **排查**：`GET /devices/{id}/logs` 看 `status=partial/error` 的 `message`（前 20 条错误明细）；
  `last_sync_at` 长期不更新说明 APP 未上报或 token 失效；
- **重建**：三张表由 `create_db_tables` 自动创建；回滚只需删除设备（不删指标）。

---

## 11. 实测（容器内，2026-11-20）

```text
docker exec -w /app zhongyi-backend /app/.venv/bin/python -m unittest tests.test_devices
→ Ran 59 tests ... OK

# 回归
tests.test_records → 42 OK (skipped=1)
tests.test_smoke   → 6 OK
tests.test_trends  → 38 OK
```

'curl 全链路（demo 账号 `records_demo@example.com / Demo123456` 的成员王小明，2026-11-20 实测）：

```text
1) POST /api/v1/devices → 200
   pairing_code=800713 status=pending expires_in_seconds=600
2) POST /api/v1/devices/pair → 200
   status=active ingest_token=dev_…（仅返回一次，长度 47）webhook_secret=…（长度 43）
3) POST /api/v1/devices/ingest（X-Device-Token，4 条：心率/步数/睡眠/血压）→ 200
   total=4 inserted=4 skipped=0 status=ok
4) 同 body 再上报一次 → 200
   total=4 inserted=0 skipped=4 duplicates=4 status=ok   # 幂等
5) GET /members/{id}/wearables/metrics?metric_type=heart_rate&days=90 → 200，total=2
6) GET /members/{id}/wearables/summary?days=90 → 200
   types=blood_pressure,heart_rate,sleep,steps
   steps_total=41700.0 observed_days=3 steps_daily_avg=13900.0
   sleep_avg_hours=7.17 blood_pressure_latest=120/80
7) GET /members/{id}/wearables/daily?metric_type=steps&days=90 → 200，points=3 total=41700.0
8) GET /devices/{id}/logs → 200，2 条日志（records_total/inserted/status/payload_hash）
9) POST /devices/{id}/import（适配器已实现，JSON metrics）→ 200 parsed=1 inserted=1 status=ok
10) POST /devices/{id}/webhook（正确 HMAC 签名 + 1 条 metrics）→ 200 parsed=1 inserted=1 source=webhook
11) POST /devices/{id}/webhook（错误签名）→ 401「webhook 签名校验失败」
12) PATCH /devices/{id} {status:revoked} 后再 ingest → 401「设备已被撤销」
13) 另一个用户账号访问该成员 /members/{id}/wearables/* → 403
14) 不存在成员 / 非法 UUID / 非法指标类型 → 404 / 400
```

> 若在「适配器包尚未实现」的干净仓库上运行：第 9/10 步返回 `501 Code=NotImplemented`，
> 其余步骤不受影响（`tests/test_devices.py` 对两种环境都做了条件断言）。
'

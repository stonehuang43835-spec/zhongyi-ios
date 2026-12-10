# 设备数据适配器（Apple / Health Connect / 华为 / 小米 / Garmin / Fitbit）

> 对应 task-41：手机/手环健康数据**自动接入后端**的适配器层与业务联动（暂不做 APP）。
> 核心设备管理（配对/token/ingest API）由 task-40 的 `device_service`/`device_controller` 提供；
> 本包只负责**格式解析 + 归一化 + 业务联动 + 对话摘要**。
> 约束：不改 frontend/compose/records 服务语义。

---

## 1. 包结构 `backend/app/src/devices/`

| 文件 | 职责 |
|---|---|
| `normalize.py` | 指标白名单/别名、时间解析（ISO/epoch 秒/毫秒）、单位换算、去重键、`make_metric` |
| `common.py` | 跨平台 JSON 记录嗅探（keyed arrays / `data[]` / `records[]`）、血压拆分 |
| `base.py` | 适配器基类、record → metric 构造、区间时长（睡眠） |
| `apple_health.py` | Apple 健康 `export.xml`（HealthData/Record/HKQuantityTypeIdentifier*） |
| `health_connect.py` | Google Health Connect JSON（`records[]` 或 keyed arrays） |
| `huawei_health.py` / `xiaomi.py` | 华为运动健康 / 小米运动健康 JSON |
| `garmin.py` | Garmin TCX（Trackpoint 心率/距离）与 JSON |
| `fitbit.py` | Fitbit Web API/导出 JSON（activities-steps/heart/sleep/weight/spo2） |
| `generic.py` | 通用 JSON `{metrics:[{type,value,unit,start_at,end_at}]}` |
| `detect.py` | 适配器注册表 + `detect_adapter(platform, filename, content)` 自动识别 |
| `integration.py` | 指标 → 目标更新/事件/可穿戴摘要（chat 注入） |

**对外契约**（`device_controller` 懒加载）：

```python
from app.src.devices import parse_content, parse_export, signature_valid, compute_signature
metrics = parse_content(content, platform="apple_health", filename="export.xml")
# [{metric_type, value, value_text, unit, start_at(datetime), end_at, source, dedupe_key, raw}, ...]
export = parse_export(content)          # {adapter, platform, total, metrics(JSON 友好)}
ok = signature_valid(secret, raw_body, header_signature)   # webhook HMAC
```

---

## 2. 指标白名单与单位

`metric_type` 白名单（与 `WearableMetric` 一致）：
`heart_rate / steps / sleep / spo2 / blood_pressure / weight / temperature / stress / glucose / active_energy / distance / respiratory_rate`。

| 指标 | 规范单位 | 常见输入换算 |
|---|---|---|
| heart_rate | bpm | `count/s`/Hz ×60 |
| steps | 步 | count |
| sleep | min | hour/h ×60；区间起止自动算时长 |
| spo2 | % | 0-1 小数 ×100（Apple `%` 也是小数） |
| blood_pressure | mmHg | 收缩压+舒张压合并为一条，`value_text="132/85"`，`value=收缩压` |
| weight | kg | lb ×0.4536、斤 ×0.5 |
| temperature | °C | °F/degF → (F-32)×5/9 |
| glucose | mmol/L | mg/dL ÷18.0182 |
| active_energy | kcal | cal ×0.001、kJ ÷4.184 |
| distance | m | km ×1000、mi ×1609.344 |
| stress | score | 0-100 |

**时间**：支持 ISO8601（含 `Z`/时区偏移）、`YYYY-MM-DD HH:MM:SS ±0800`、epoch 秒/毫秒；统一转为本地 naive `datetime`。
**去重**：适配器内按 `sha256(source|type|start|value|value_text)` 去重（同一导出重复行只保留一条）；
device_service 入库时会再按 `device_id|type|start_at|value|unit` 生成全局唯一 `dedupe_key`（唯一索引兜底）。

---

## 3. 格式与字段映射（摘要）

| 平台 | 格式 | 关键字段 |
|---|---|---|
| Apple 健康 | XML `export.xml` | `<Record type="HKQuantityTypeIdentifier...">`、`startDate/endDate/value/unit`；睡眠 `HKCategoryValueSleepAnalysisAsleep*` 按起止算分钟；血压 Systolic+Diastolic 同 startDate 合并 |
| Health Connect | JSON | `records[]` 的 `type=Steps/HeartRate/SleepSession/OxygenSaturation/BloodPressure/Weight/...`，或 `{steps:[],heart_rate:[]...}` |
| 华为运动健康 | JSON | `data.heartRate/step/sleep/spo2/weight` 等数组，记录含 `startTime/value` |
| 小米运动健康 | JSON | `data[]` 记录 `type/value/timestamp`；或 keyed arrays |
| Garmin | TCX/JSON | TCX `Trackpoint/Time/HeartRateBpm/Value/DistanceMeters`；JSON keyed arrays |
| Fitbit | JSON | `activities-steps`、`activities-heart.value.restingHeartRate`、`sleep.minutesAsleep`、`weight`、`oxygenSaturation`、`activities-calories/distance` |
| 通用 | JSON | `{"metrics":[{type,value,unit,start_at,end_at,value_text}]}` 或顶层数组 |

**自动识别** `detect_adapter`：`platform` 别名（apple/ios、healthconnect/android、huawei/honor、xiaomi/mi/zepp、garmin、fitbit）优先；
否则按文件名（export.xml/.tcx/fitbit*.json）与内容嗅探（`<HealthData`、`<TrainingCenterDatabase`、`activities-steps`、`records`、`"metrics"`），默认 generic。

---

## 4. 导入与 webhook 协议（由 task-40 controller 提供）

- `POST /api/v1/devices/{id}/import`（登录态）：multipart 文件或 `{content, filename, platform}` → `parse_content` → `device_service.ingest_metrics` → 返回 `parsed/inserted/skipped + adapter + 错误明细`。
- `POST /api/v1/devices/{id}/webhook`：Header `X-Device-Token` + `X-Signature: sha256=<hex>`；
  HMAC 密钥为设备 ingest token（配发时一次性返回，服务端存 hash）；body 为原始导出/JSON。
  签名算法：`sha256 = HMAC_SHA256(secret, raw_body)`；兼容 Stripe 风格 `t=...,v1=...`（`HMAC(secret, "t."+body)`）。
- 未来 APP/SDK：配对后拿 `device_id + ingest_token`，本地读取 HealthKit/Health Connect 后按 `{metrics:[{type,value,unit,start_at}]}` POST `/devices/ingest`（token 认证），无需经过文件适配器；导出文件走 `/import`。

---

## 5. 业务联动（`integration.py`）

- 指标入库后（controller 调用或后台）：
  - 匹配 active 目标：`blood_pressure→bp`、`weight→weight`、`glucose→glucose`、`sleep→sleep`（分钟自动换算小时匹配目标单位）、`steps→exercise`；
    更新 `current_value`，复用 `goal_service.is_goal_achieved` 判定达成（写 `goal_achieved`）；
  - 每个指标类型写 `health_events(event_type="device_metric_import", title="可穿戴数据同步", details={metric_type,value,unit,value_text,start_at,source,device_id})`。
- chat 前（tcm_service `_enrich_persona`）：
  - 近 7 天摘要（平均步数/睡眠小时/平均心率/最近血压/血氧/体重/血糖/日均活动）拼入 `profile_context`；
  - steps 显示 `已加载可穿戴设备数据（N 类指标）`；**无数据不注入**。

示例摘要：

```
【可穿戴设备摘要】近 7 天：平均步数 6,800，睡眠 6.5h，平均心率 69，最近血压 132/85，血氧 97%，体重 68.5kg
（来源：手环/手机自动同步，仅供健康管理参考）
```

---

## 6. 云 API 拉取占位（worker）

`app/src/worker/tasks.py::pull_cloud_device_data`：
- 无 `FITBIT_CLIENT_ID/SECRET`、`GARMIN_CLIENT_ID/SECRET` → `{ok, skipped, reason: no_cloud_credentials}`；
- 有凭据时目前返回 `not_implemented`（OAuth 刷新与 `ingest_metrics` 写入待 APP/云端凭据就绪后实现）。

---

## 7. 测试与实测

```bash
docker cp tests/test_device_adapters.py zhongyi-backend:/app/tests/
docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_device_adapters -v
docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_wearable_integration -v
```

- `test_device_adapters.py` **40 项**：各平台夹具解析（apple/hc/huawei/xiaomi/garmin/fitbit/generic）、时间/单位换算、
  自动识别（platform/filename/content）、重复去重、错误容错、HMAC 签名（含 Stripe 风格）、parse 契约、
  `parse_import`/`parse_webhook` 懒加载入口。
- `test_wearable_integration.py` **13 项**：血压/体重/睡眠目标更新与达成、device_metric_import 事件、
  可穿戴摘要（上下文/步骤/空数据/时间窗）、chat 注入、parse 契约、webhook 签名、worker skip、API 路由。
- 夹具：`backend/tests/fixtures/devices/`（apple XML、health_connect/huawei/xiaomi/generic JSON、garmin TCX、fitbit JSON）。

### records_demo 实测（2026-11-20，与 task-40 device API 联调）

1. `POST /api/v1/devices`（platform=generic）→ pairing_code；`POST /devices/pair` → device_id + ingest_token + webhook_secret（均返回）。
2. `POST /devices/{id}/import`（JSON `{content: generic_sample.json}`）→
   `parsed=5 inserted=5 skipped=0 status=ok`，适配器 `generic`。
3. 目标联动：`血压管理 current_value=132`（夹具 132/85）、`睡眠改善 current_value=6.5`（390min→小时）、
   其余指标写入 `health_events(device_metric_import)`（title=可穿戴数据同步，details 含 metric_type/value/source）。
4. `POST /devices/{id}/webhook`（X-Device-Token + `sha256=` HMAC）→ `inserted=3 status=ok`。
5. `GET /members/{id}/wearables/summary?days=7` 返回 7 类指标汇总（steps/sleep/heart_rate/blood_pressure/spo2/weight/temperature）。
6. chat 前注入生效，steps 出现：
   `…；已加载可穿戴设备数据（7 类指标）`（与档案/画像/目标/趋势 steps 合并）。
7. 实测脚本与结果：`_scratch/t41_e2e.py`、`_scratch/t41_e2e_result.json`。

---

## 8. 限制

- 适配器只做「格式解析/归一化」，配对、token、入库幂等、查询/汇总由 task-40 `device_service` 负责；
- Apple 导出可能为加密 zip/大文件（>100MB），当前仅接受明文 XML 文本；Health Connect 不同版本字段有差异，做常见兼容；
- 睡眠只统计 asleep 记录、按记录区间累计；跨天/多次小睡会合并到日期聚合，不做分期（深睡/浅睡/REM）拆解；
- 血压存为单条 `blood_pressure`（value=收缩压，value_text=收缩压/舒张压），不做趋势双指标拆分；
- 华为/小米/Garmin/Fitbit 导出格式随版本变化，未知字段会被忽略而非报错；
- 云 API 拉取为占位，需 OAuth 凭据与 APP 端授权流程。

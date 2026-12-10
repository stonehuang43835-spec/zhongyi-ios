# 手环每小时自动上报与健康数据积累（2026-11-22）

目标：用户佩戴手环/手表，每小时自动把 **步数、心率、血氧、睡眠、压力、呼吸、运动记录** 同步到本系统，自动进入个人历史数据，并作为 AI 对话的最新上下文。

## 1. 设备接入

1. 用户在 `/records` 添加设备 → 获得 6 位配对码；
2. 手环 App / 网关用配对码调 `POST /api/v1/devices/pair`，拿到一次性 `ingest_token`；
3. 之后每小时带 `X-Device-Token` 调：

```http
POST /api/v1/devices/ingest
X-Device-Token: dev_xxx
Content-Type: application/json
```

```json
{
  "metrics": [
    {"type": "steps",        "value": 350,   "unit": "步",  "start_at": "2026-11-22T09:00:00", "end_at": "2026-11-22T10:00:00"},
    {"type": "heart_rate",   "value": 72,    "unit": "bpm", "start_at": "2026-11-22T09:55:00"},
    {"type": "spo2",         "value": 97,    "unit": "%",   "start_at": "2026-11-22T09:55:00"},
    {"type": "stress",       "value": 38,    "unit": "score", "start_at": "2026-11-22T09:55:00"},
    {"type": "respiratory_rate", "value": 16, "unit": "rpm", "start_at": "2026-11-22T09:55:00"},
    {"type": "sleep",        "value": 420,   "unit": "min", "start_at": "2026-11-22T06:30:00", "end_at": "2026-11-22T13:30:00"}
  ],
  "workouts": [
    {
      "type": "running",
      "title": "晨跑",
      "start_at": "2026-11-22T07:00:00",
      "end_at": "2026-11-22T07:30:00",
      "duration_seconds": 1800,
      "distance_m": 5200,
      "calories": 320,
      "steps": 6000,
      "avg_heart_rate": 145,
      "max_heart_rate": 168,
      "gps_points": [
        {"lat": 39.9001, "lng": 116.4002, "ts": "2026-11-22T07:00:05"},
        {"lat": 39.9008, "lng": 116.4010, "ts": "2026-11-22T07:00:30"}
      ]
    }
  ]
}
```

- 也可用登录态补录：`POST /api/v1/devices/{device_id}/sync`（body 相同）。
- 重复上报按 `dedupe_key` 幂等；单批 metrics ≤500、workouts ≤500。
- **步数/距离/活动能量请传“本小时增量”**，不要传当天累计值；睡眠传分钟数；心率/血氧/压力/呼吸传本小时代表值（均值或最近值）。
- 游泳没有 GPS 时省略 `gps_points`；骑行/跑步/徒步可带轨迹点。

## 2. 自动积累链路

| 数据 | 写入 | 用途 |
|---|---|---|
| 所有指标 | `wearable_metrics` | 汇总/日序列/最新值 |
| 指标 | `health_events`（event_type=`device_metric_import`，按指标类型最近值） | 个人时间线、AI 上下文 |
| 运动 | `wearable_workouts` + `health_events`（event_type=`workout`） | 运动历史、GPS 轨迹、AI 上下文 |
| 历史 | `/api/v1/records/members/{id}/history?types=wearable,workout` | 按年/月/日展示；可穿戴按天汇总（步数/距离/心率/血氧/睡眠/压力/呼吸），运动逐条 |
| AI | `wearable_summary` 注入对话 | 最近 7 天步数、睡眠、心率、血氧、压力、呼吸、运动次数/距离 |

查询 API：
- `GET /api/v1/members/{member_id}/wearables/metrics?metric_type=steps&from=&to=`
- `GET /api/v1/members/{member_id}/wearables/summary?days=7`
- `GET /api/v1/members/{member_id}/wearables/workouts?days=30`
- 历史聚合：`GET /api/v1/records/members/{member_id}/history?year=2026&month=11&day=22&types=wearable,workout`

## 3. 定时策略（设备/网关侧）

- 手环/手机网关：**每小时整点**同步一次；睡眠数据在起床后同步；运动结束后立即同步一次（不必等整点）。
- 弱网：本地缓存最近 24 小时数据，恢复网络后补传；服务端幂等。
- 数据只作日常参考；异常值（如持续低血氧、心率异常）会进入 AI 上下文提示，但不替代医疗诊断。

## 4. 数据安全

- `ingest_token` 只存哈希；撤销设备立即 401；
- 手环上传不包含麦克风/摄像头数据；
- 用户的会员/onboarding 校验与档案权限一致；他人无法读取。

## 5. 实测（2026-11-22）

- 新表 `wearable_workouts` 自动创建；
- 运动记录 + 指标上报后，历史接口返回 `wearable` 日汇总与 `workout` 运动记录；AI 摘要包含“压力/呼吸/运动 N 次”；
- 测试：`backend/tests/test_wearable_workouts.py`（归一化/GPS/去重/历史/AI 摘要）。

# Device / wearable sync verification report

- time: 2026-11-20 11:49:10 +08:00
- account: records_demo@example.com
- member: 2f0698bd-8067-4e31-b041-bab1aec79660
- api: http://localhost:7640
- elapsed: 63s
- overall: **PASS** (14 passed, 0 failed, 0 skipped)

## Assertions

| # | check | status | detail |
|---|---|---|---|
| 1 | demo login + target member | PASS | user_id=3a862501-eff3-4f9f-8f4f-036b8896d115 member_id=2f0698bd-8067-4e31-b041-bab1aec79660 |
| 2 | device API availability | PASS | /api/v1/devices present, adapter import=True |
| 3 | create device (xiaomi) | PASS | HTTP 200 device_id=374affd7-af32-4e51-a137-773cc379012c pairing_code=649799 |
| 4 | pair device (ingest token) | PASS | HTTP 200 device_id=374affd7-af32-4e51-a137-773cc379012c token_len=47 |
| 5 | band upload 12 metrics (inserted=12) | PASS | HTTP 200 total=12 inserted=12 skipped=0 |
| 6 | repeat batch idempotent (inserted=0, skipped>0) | PASS | HTTP 200 inserted=0 skipped=12 |
| 7 | GET devices list | PASS | HTTP 200 devices=11 contains_created=True |
| 8 | GET device sync logs | PASS | HTTP 200 logs=2 |
| 9 | GET wearables metrics | PASS | HTTP 200 heart_rate=11 |
| 10 | GET wearables summary | PASS | HTTP 200 hr=True steps=True sleep=True bp=True |
| 11 | GET wearables daily series | PASS | HTTP 200 points=3 |
| 12 | Apple Health XML import (parsed>0) | PASS | HTTP 200 parsed=8 inserted=8 adapter= |
| 13 | linkage device_metric_import / goal update | PASS | goal=血压管理 current 133.0 -> 132.0 (event=True goal=True) |
| 14 | revoked device ingest -> 401 | PASS | revoke=HTTP 200 ingest_after_revoke=401 |

## Data summaries

- device created: id=374affd7-af32-4e51-a137-773cc379012c pairing_code=649799
- device paired: id=374affd7-af32-4e51-a137-773cc379012c token_len=47
- first ingest: HTTP 200 total=12 inserted=12 skipped=0
- duplicate ingest: HTTP 200 inserted=0 skipped=12
- apple health import: HTTP 200 parsed=8 inserted=8 adapter=
- revoke: HTTP 200; ingest_after_revoke=401

## Raw response highlights

```json
openapi_status=200 device_api=True adapter_import=True
first_ingest: {"RequestId":"f9077ee7-8c9a-47c2-b52a-45cd061bc501","Code":"Success","Message":"上报完成","HostId":"172.19.0.1","Data":{"device_id":"374affd7-af32-4e51-a137-773cc379012c","member_id":"2f0698bd-8067-4e31-b041-bab1aec79660","source":"app","total":12,"inserted":12,"skipped":0,"duplicates":0,"invalid":0,"status":"ok","errors":[],"log_id":"20385cab-1e03-40ed-ab56-8ed8d981b47b","last_sync_at":"2026-11-20T03:49:09"},"Success":true}
```

> NOTE: simulated smart-band upload; no mobile APP / cloud OAuth path is exercised.

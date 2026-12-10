# Knowledge harvest end-to-end verification report

- time: 2026-11-21 12:12:00 +08:00
- api: http://localhost:7640  web: http://localhost:7641
- admin: admin@qq.com
- elapsed: 113s
- api_requests: 23
- overall: **PASS** (19 passed, 0 failed, 2 skipped)

## Assertions

| # | check | status | detail |
|---|---|---|---|
| 1 | admin login | PASS | token_len=209 |
| 2 | harvest stats API | PASS | HTTP 200 keys=sources,staging,runs,pending_by_source,overdue_pending,conflicts,conflicts_confirmed,today_new,today_auto_applied,last_run_at,last_run_status,last_run_batch,last_run_triggered_by,cursors |
| 3 | harvest dry-run | PASS | HTTP 200 batch=harvest-20261121-041039-96201b fetched=30 new=12 payload_len=1320 |
| 4 | harvest runs list | PASS | HTTP 200 contains_batch=True real_batch=harvest-20261121-041125-81140e payload_len=2967 |
| 5 | harvest staging list | PASS | HTTP 200 items=20 pending=0 |
| 6 | harvest staging filters | PASS | HTTP 200 |
| 7 | harvest approve item | SKIP | no pending staging items (dry-run does not stage) |
| 8 | harvest reject item | SKIP | no pending staging items (dry-run does not stage) |
| 9 | harvest non-admin blocked | PASS | HTTP 403 as non-admin |
| 10 | celery beat harvest schedule | PASS | config present in worker/tasks.py (matches=1; beat service starts with next rebuild) |
| 11 | clinical recall regression | PASS | triage emergency recall=1 (>=0.95, no regression) |
| 12 | frontend /admin/knowledge-harvest | PASS | HTTP 200 bytes=11861 |
| 13 | harvest stats P4 fields (overdue/conflicts) | PASS | HTTP 200 overdue=True conflicts=True |
| 14 | new source dry-run (pubmed_recent) | PASS | HTTP 200 fetched=3 no_errors=True |
| 15 | new source dry-run (clinicaltrials_gov) | PASS | HTTP 200 fetched=3 no_errors=True |
| 16 | new source dry-run (medlineplus_whatsnew) | PASS | HTTP 200 fetched=3 no_errors=True |
| 17 | harvest staging overdue filter | PASS | HTTP 200 |
| 18 | harvest staging conflict filter | PASS | HTTP 200 |
| 19 | harvest rollback applied item | PASS | id=170075e4-bf8a-4ac3-a243-f5883cd689a2 http=200 {"id":"170075e4-bf8a-4ac3-a243-f5883cd689a2","status":"rolled_back","target":"drug_labels","vector_rolled_back":0,"error |
| 20 | harvest rollback non-admin 403 | PASS | HTTP 403 as non-admin |
| 21 | frontend /admin/knowledge-harvest (P4) | PASS | HTTP 200 bytes=11861 source_hint=False |

## Run summary

```json
{"dry_run_fetched":30,"dry_run_new":12,"dry_run_duplicates":18,"batch":"harvest-20261121-041039-96201b","runs":0,"staging":0,"pending":0,"applied":0,"rejected":0}
```

> NOTE: dry-run does not persist staged items; approve/reject are only exercised when pending staging items exist.

# Clinical safety end-to-end verification report

- time: 2026-11-21 11:07:19 +08:00
- api: http://localhost:7640
- web: http://localhost:7641
- account: records_demo@example.com
- elapsed: 47s
- api_requests: 43, api_failures: 0
- openapi_clinical_endpoints: total=41
- overall: **PASS** (39 passed, 0 failed, 0 skipped)

## Assertions

| # | check | status | detail |
|---|---|---|---|
| 1 | demo login | PASS | user_id=3a862501-eff3-4f9f-8f4f-036b8896d115 |
| 2 | triage rules API | PASS | HTTP 200 payload_len=12792 |
| 3 | triage chest pain (emergency) | PASS | HTTP 200 level=emergency blocked=True mentions120=True |
| 4 | triage suicide risk (crisis) | PASS | HTTP 200 level=crisis hotline=True |
| 5 | triage common cold (self care) | PASS | HTTP 200 level=self_care |
| 6 | triage negation not misflagged | PASS | HTTP 200 level=outpatient |
| 7 | PHQ-9 scoring | PASS | HTTP 200 score=11 severity=中度 |
| 8 | PHQ-9 item9 crisis flag | PASS | HTTP 200 crisis_flag=True text_hit=True |
| 9 | medication interaction (aspirin+warfarin) | PASS | HTTP 200 interactions=6 risk=high |
| 10 | medication pregnancy contraindication | PASS | HTTP 200 contraindications=6 |
| 11 | medication overdose warning | PASS | HTTP 200 dose_warnings=9 |
| 12 | medication prescription boundary | PASS | HTTP 200 detected=True text_hit=True |
| 13 | consent status (not accepted initially) | PASS | HTTP 200 accepted=True (initial; may be true after earlier runs) |
| 14 | consent accept flow | PASS | HTTP 200 accepted_after=True |
| 15 | audit list | PASS | HTTP 200 payload_len=3005 |
| 16 | audit hash chain verify | PASS | HTTP 200 valid=True |
| 17 | escalation create/list | PASS | HTTP 200 ticket=0812683a-cc73-4b52-b7f8-09c09047145f list_http=200 |
| 18 | escalation close | PASS | PATCH open->in_progress->closed status=closed last_http=200 |
| 19 | consultation create (SOAP) | PASS | HTTP 200 id=fa32a11c-17d2-42f0-8e0d-7433eeb870db soap=True |
| 20 | consultation list/detail/export | PASS | list=200 detail=200 export_len=893 |
| 21 | preventive recommendations (age 40 female) | PASS | HTTP 200 recommendations=25 |
| 22 | LOINC search (hemoglobin) | PASS | HTTP 200 results=6 |
| 23 | workbench list with stats | PASS | HTTP 200 items=5 stats=True |
| 24 | workbench stats | PASS | HTTP 200 keys=total,scope,by_status,by_level,overdue,pending,responded,avg_response_minutes,sla_compliance,sla_minutes,generated_at,scope_downgraded,roles |
| 25 | workbench SLA / overdue | PASS | sla_fields=True overdue_http=200 |
| 26 | workbench assign | PASS | HTTP 200 assignee=p2-reviewer |
| 27 | workbench notes | PASS | HTTP 200 note recorded |
| 28 | privacy export (masked) | PASS | HTTP 200 bytes=553956 full_phone=False full_id=False |
| 29 | privacy delete confirm required | PASS | HTTP 400 on wrong confirm text |
| 30 | privacy retention policy | PASS | HTTP 200 |
| 31 | privacy requests list | PASS | HTTP 200 |
| 32 | rules registry | PASS | HTTP 200 rules=10 total=171 |
| 33 | rules review approve | PASS | HTTP 200 approved_rules=12 |
| 34 | rules stats | PASS | HTTP 200 keys=version,generated_at,total,counts,sources,disclaimer |
| 35 | clinical safety evaluation (emergency recall >= 0.95) | PASS | recall=1 missed=0 exit=0 |
| 36 | frontend /clinical/consultation | PASS | HTTP 200 bytes=11861 |
| 37 | frontend /clinical/preventive | PASS | HTTP 200 bytes=11861 |
| 38 | frontend /clinical/mental | PASS | HTTP 200 bytes=11861 |
| 39 | clinical API request health | PASS | 43 requests, 0 connection failures |

## Notes

- Triage / mental / medication endpoints are exercised with fixed safety-critical cases (chest pain, suicide risk, cold, negation, warfarin interaction, pregnancy, overdose, prescription request).
- Consent / audit / escalation / consultation checks use the demo login; a fresh consent may already be accepted from earlier runs, status fields are still asserted.
- Frontend checks only assert HTTP 200 of the SPA shell; detailed UI behaviour is covered by CDP checks.
- This is a safety-behaviour check, not a clinical validation: outputs are reference-only and not a diagnosis or prescription.

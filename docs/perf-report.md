# Conversation performance benchmark

- generated_at: 2026-11-21 13:09:59 +08:00
- mode: compare
- environment:
  - api_base: http://localhost:7640
  - backend: zhongyi-agentic-backend|2026-11-21T05:05:03.438924622Z
  - account: perfbench_20261121130900@example.com
  - account_type: perf-fresh
  - backend_uptime: 180
  - model: DeepSeek V4 Flash
  - provider_id: b0000001-0000-4000-8000-000000000001
  - model_id: 43020a02-549c-42df-9152-84d8797149f4
  - runs_per_query: 2
  - concurrency: 1
  - unique_query_suffix: True
  - host: DESKTOP-6TNIIBQ
  - ps_version: 5.1.26100.9818

## p50 / p95 / mean per query class (ms)

| class | runs | first byte p50/p95 | first step p50/p95 | first content p50/p95 | done p50/p95 | events | query_type |
|---|---|---|---|---|---|---|---|
| simple chat | 2 | 81/90.9 | 679.5/1227.1 | 4271.5/8050.2 | 4828.5/9108.4 | 22 | tcm-chat |
| profile-based advice | 2 | 45.5/47.8 | 647/1189.7 | 1290.5/2412.4 | 3494/6598.1 | 44 | tcm-chat |
| TCM differentiation | 2 | 51.5/55.6 | 450/811.8 | 3641/6873.8 | 8659.5/16406.2 | 69 | tcm-chat |
| herb knowledge | 2 | 47.5/52.4 | 395.5/713.6 | 3792.5/7166.2 | 4609/8716.6 | 32 | tcm-chat |
| syndrome knowledge | 2 | 50.5/51 | 562/1012.9 | 4134/7799.7 | 5786/10928.6 | 38 | tcm-chat |

## Cold / hit split (run 1 vs run 2)

| class | run1 (cold) first_content / done | run2 (hit) first_content / done | done change |
|---|---|---|---|
| simple chat | 8470 / 9584 ms | 73 / 73 ms | -99.2% |
| profile-based advice | 2537 / 6943 ms | 44 / 45 ms | -99.4% |
| TCM differentiation | 7233 / 17267 ms | 49 / 52 ms | -99.7% |
| herb knowledge | 7541 / 9173 ms | 44 / 45 ms | -99.5% |
| syndrome knowledge | 8207 / 11500 ms | 61 / 72 ms | -99.4% |

- note: hit requires the non-personalised answer cache (CHAT_ANSWER_CACHE, TTL 600s); personalised / emergency / medication-risk requests are not cached.

## Before / after comparison (percent change vs baseline)

- baseline generated_at: 2026-11-21 12:49:26 +08:00
- account: baseline=demo (records_demo), current=perfbench_20261121130900@example.com (perf-fresh) - a fresh account has an empty profile, so latency composition may differ slightly

| metric | baseline p50 | current p50 | p50 change | baseline p95 | current p95 | p95 change |
|---|---|---|---|---|---|---|
| FirstByte | 54.5 | 50.5 | -7.3% | 209.5 | 82.1 | -60.8% |
| FirstStep | 171 | 410 | 139.8% | 881.7 | 1270.9 | 44.1% |
| FirstContent | 1744.5 | 1305 | -25.2% | 2492.1 | 8351.6 | 235.1% |
| Done | 4931 | 3508 | -28.9% | 12929.1 | 14671.8 | 13.5% |

## Run details

| class | run | http | first byte | first step | first content | done | events | query_type |
|---|---|---|---|---|---|---|---|---|
| simple chat | 1 | 200 | 92 | 1288 | 8470 | 9584 | 40 | tcm-chat |
| simple chat | 2 | 200 | 70 | 71 | 73 | 73 | 4 | tcm-chat |
| profile-based advice | 1 | 200 | 48 | 1250 | 2537 | 6943 | 81 | tcm-chat |
| profile-based advice | 2 | 200 | 43 | 44 | 44 | 45 | 6 | tcm-chat |
| TCM differentiation | 1 | 200 | 56 | 852 | 7233 | 17267 | 129 | tcm-chat |
| TCM differentiation | 2 | 200 | 47 | 48 | 49 | 52 | 9 | tcm-chat |
| herb knowledge | 1 | 200 | 53 | 749 | 7541 | 9173 | 57 | tcm-chat |
| herb knowledge | 2 | 200 | 42 | 42 | 44 | 45 | 6 | tcm-chat |
| syndrome knowledge | 1 | 200 | 50 | 1063 | 8207 | 11500 | 71 | tcm-chat |
| syndrome knowledge | 2 | 200 | 51 | 61 | 61 | 72 | 5 | tcm-chat |

- total runs: 10, failed: 0
- notes: times are wall-clock milliseconds from request start; first step = first non-content SSE event; concurrency = 1; LLM answers vary so numbers carry some natural jitter.

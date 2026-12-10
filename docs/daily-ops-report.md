# 日常运营标准验收报告

- 生成时间：2026-11-22 10:30:45
- 验收结论：**PASS**（PASS 28 / FAIL 0）

| 领域 | 检查项 | 结果 | 证据 |
| --- | --- | --- | --- |
| 运营底座 | 容器 zhongyi-frontend | PASS | running/healthy |
| 运营底座 | 容器 zhongyi-backend | PASS | running/healthy |
| 运营底座 | 容器 zhongyi-postgres | PASS | running/healthy |
| 运营底座 | 容器 zhongyi-neo4j | PASS | running/healthy |
| 运营底座 | 容器 zhongyi-qdrant | PASS | running/healthy |
| 运营底座 | 容器 zhongyi-redis | PASS | running/healthy |
| 运营底座 | 容器 zhongyi-worker | PASS | running/healthy |
| 运营底座 | 容器 zhongyi-beat | PASS | running/none |
| 运营底座 | celery beat 每日日程已加载 | PASS | harvest-knowledge-daily,scan-health-alerts-daily |
| 运营底座 | celery worker 在线 | PASS | celery inspect ping |
| 基础 | 管理员登录 | PASS | HTTP 200 |
| 基础 | 患者账号登录 | PASS | HTTP 200 |
| 日常康养 | 舌象数据集统计可用 | PASS | samples=13839 |
| 日常康养 | 语音网关/TTS 可用 | PASS | tts_configured=True |
| 日常康养 | 急症分诊阻断 | PASS | level=emergency |
| 日常康养 | 心理危机识别 | PASS | level=crisis crisis=True |
| 日常康养 | 用药过敏安全拦截 | PASS | risk=high allergy_hits=1 |
| 日常记录 | 家庭/成员档案可读 | PASS | families=4 |
| 日常记录 | 成员健康档案可读 | PASS | HTTP 200 |
| 日常记录 | 健康任务可读 | PASS | count=23 |
| 日常记录 | 健康提醒扫描/列表可用 | PASS | alerts=20 |
| 自动积累 | 知识采集统计可读 | PASS | pending=-1 |
| 自动积累 | 知识采集批次(30天) | PASS | runs=15 |
| 自动积累 | 健康档案24h内有自动积累 | PASS | events_24h=2268 |
| 自动积累 | 对话自动回写档案(7天) | PASS | events=737 |
| 自动预警 | 趋势扫描已产生预警(7天) | PASS | alert_events=195 |
| 自动预警 | 升级工单可追踪 | PASS | open_or_active=1905 |
| 自动预警 | 安全审计24h有记录 | PASS | events_24h=3872 |

## 验收口径
- 日常康养：舌象统计/对话链路/急症与危机分诊/用药安全。
- 日常记录：家庭、成员档案、健康任务、提醒扫描与列表。
- 自动积累：知识采集批次与统计、24h 健康事件、对话自动回写、每日 beat 日程。
- 自动预警：趋势扫描预警事件、升级工单、安全审计。
- 运营底座：8 个容器、celery worker/beat。

## 复现
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\daily-ops-verify.ps1
```
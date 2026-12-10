# ============================================================================
#  daily-ops-verify.ps1 - 日常运营标准验收（康养/记录/自动积累/自动预警）
#
#  验收口径（可重复执行）：
#    A. 日常康养：舌象统计、聊天链路、安全分诊（急症/危机阻断）
#    B. 日常记录：家庭/成员/档案、待办任务、健康提醒（scan + list）
#    C. 自动积累：历史数据在库、聊后健康档案/辨证回写、每日知识采集已注册
#    D. 自动预警：急症/危机分诊、用药安全阻断、趋势提醒任务已产生
#    E. 运营底座：8 容器健康、celery beat 日程已加载、DB 数据新鲜度
#
#  输出：docs/daily-ops-report.md（含每项证据），控制台 PASS/FAIL，失败 exit 1。
#  Windows PowerShell 5.1；只读为主，仅登录/一次聊天/一次提醒扫描会写必要数据。
# ============================================================================
[CmdletBinding()]
param(
    [string]$ApiBase = 'http://localhost:7640',
    [string]$AdminUser = 'admin@qq.com',
    [string]$AdminPass = 'admin@qq.com',
    [string]$DemoUser  = 'records_demo@example.com',
    [string]$DemoPass  = 'Demo123456',
    [int]$TimeoutSec = 30,
    [switch]$SkipChat,
    [string]$ReportPath = ''
)

$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Net.Http -ErrorAction SilentlyContinue
$script:Root = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrEmpty($ReportPath)) {
    $ReportPath = Join-Path $script:Root 'docs\daily-ops-report.md'
}
$script:Results = @()

function Add-Result {
    param([string]$Area, [string]$Name, [bool]$Ok, [string]$Detail)
    $script:Results += [pscustomobject]@{
        Area = $Area; Name = $Name; Ok = $Ok; Detail = $Detail
    }
    $tag = if ($Ok) { '[PASS]' } else { '[FAIL]' }
    $line = $tag + ' [' + $Area + '] ' + $Name
    if ($Detail) { $line += ' - ' + $Detail }
    if ($Ok) { Write-Host $line -ForegroundColor Green } else { Write-Host $line -ForegroundColor Red }
}

function Invoke-Json {
    param([string]$Method, [string]$Url, $Headers, [string]$Body)
    $res = [pscustomobject]@{ Ok=$false; Status=0; Content=''; Error='' }
    $req = @{ Uri=$Url; Method=$Method; UseBasicParsing=$true; TimeoutSec=$TimeoutSec }
    if ($null -ne $Headers) { $req.Headers = $Headers }
    if (-not [string]::IsNullOrEmpty($Body)) {
        $req.Body = [System.Text.Encoding]::UTF8.GetBytes($Body)
        $req.ContentType = 'application/json; charset=utf-8'
    }
    try {
        $resp = Invoke-WebRequest @req
        $res.Status = [int]$resp.StatusCode
        $raw = $null
        try {
            $stream = $resp.RawContentStream
            if ($null -ne $stream) {
                $stream.Position = 0
                $copy = New-Object System.IO.MemoryStream
                $stream.CopyTo($copy)
                $raw = $copy.ToArray(); $copy.Dispose()
            }
        } catch { }
        if ($null -eq $raw -and $resp.Content -is [byte[]]) { $raw = $resp.Content }
        if ($null -ne $raw) { $res.Content = [System.Text.Encoding]::UTF8.GetString($raw) }
        else { $res.Content = [string]$resp.Content }
        $res.Ok = ($res.Status -ge 200 -and $res.Status -lt 300)
    } catch {
        try { if ($null -ne $_.Exception.Response) { $res.Status = [int]$_.Exception.Response.StatusCode } } catch { }
        $res.Error = 'request failed'
    }
    return $res
}

function Get-Data {
    param($Json)
    if ($null -eq $Json) { return $null }
    if ($null -ne $Json.Data) { return $Json.Data }
    return $Json
}

function Invoke-Docker {
    param([string]$Args)
    $out = & docker $Args.Split(' ') 2>&1
    return [pscustomobject]@{ Ok=($LASTEXITCODE -eq 0); Text=(($out | Out-String).Trim()) }
}

function Get-DbCount {
    param([string]$Sql)
    $out = & docker exec zhongyi-postgres psql -U zhongyi -d zhongyi_db -t -A -c $Sql 2>&1
    if ($LASTEXITCODE -ne 0) { return -1 }
    $text = (($out | Out-String).Trim())
    $num = 0
    if ([int]::TryParse($text, [ref]$num)) { return $num }
    return -1
}

Write-Host '============================================================'
Write-Host ' daily operations acceptance (Zhihui Kangyang Yun)'
Write-Host (' API: ' + $ApiBase)
Write-Host '============================================================'

# ---------------------------------------------------------------------------
# E. 运营底座
# ---------------------------------------------------------------------------
$containers = @('zhongyi-frontend','zhongyi-backend','zhongyi-postgres','zhongyi-neo4j','zhongyi-qdrant','zhongyi-redis','zhongyi-worker','zhongyi-beat')
foreach ($c in $containers) {
    $fmt = '{{.State.Status}}|{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}'
    $out = & docker inspect -f $fmt $c 2>&1
    $txt = (($out | Out-String).Trim())
    $parts = $txt -split '\|'
    $ok = ($LASTEXITCODE -eq 0 -and $parts.Length -ge 2 -and $parts[0] -eq 'running' -and ($parts[1] -eq 'healthy' -or $parts[1] -eq 'none'))
    Add-Result '运营底座' ('容器 ' + $c) $ok $txt
}

$beat = & docker exec zhongyi-beat /app/.venv/bin/python -c "from app.src.worker.beat_app import app; print(','.join(sorted((app.conf.beat_schedule or {}).keys())))" 2>&1
$beatText = (($beat | Out-String).Trim())
$beatOk = ($beatText -match 'scan-health-alerts-daily' -and $beatText -match 'harvest-knowledge-daily')
Add-Result '运营底座' 'celery beat 每日日程已加载' $beatOk $beatText

$workerPing = & docker exec zhongyi-worker /app/.venv/bin/celery -A app.src.worker.celery_app inspect ping 2>&1
$workerOk = ((($workerPing | Out-String)) -match 'pong')
Add-Result '运营底座' 'celery worker 在线' $workerOk 'celery inspect ping'

# ---------------------------------------------------------------------------
# 登录
# ---------------------------------------------------------------------------
$adminLogin = Invoke-Json 'POST' ($ApiBase + '/api/v1/admin/login') $null (@{username=$AdminUser;password=$AdminPass}|ConvertTo-Json -Compress)
$adminJson = $adminLogin.Content | ConvertFrom-Json -ErrorAction SilentlyContinue
$adminTok = (Get-Data $adminJson).access_token
Add-Result '基础' '管理员登录' ($adminLogin.Ok -and -not [string]::IsNullOrEmpty($adminTok)) ('HTTP ' + $adminLogin.Status)
$adminHeaders = @{ Authorization = 'Bearer ' + $adminTok }
$demoLogin = Invoke-Json 'POST' ($ApiBase + '/api/v1/users/login') $null (@{email=$DemoUser;password=$DemoPass}|ConvertTo-Json -Compress)
$demoJson = $demoLogin.Content | ConvertFrom-Json -ErrorAction SilentlyContinue
$demoTok = (Get-Data $demoJson).access_token
Add-Result '基础' '患者账号登录' ($demoLogin.Ok -and -not [string]::IsNullOrEmpty($demoTok)) ('HTTP ' + $demoLogin.Status)
$demoHeaders = @{ Authorization = 'Bearer ' + $demoTok }

# ---------------------------------------------------------------------------
# A. 日常康养
# ---------------------------------------------------------------------------
$tongueStats = Invoke-Json 'GET' ($ApiBase + '/api/v1/tongue/datasets/stats') $demoHeaders $null
$tongueJson = $tongueStats.Content | ConvertFrom-Json -ErrorAction SilentlyContinue
$tongueData = Get-Data $tongueJson
$sampleCount = 0
if ($null -ne $tongueData) {
    if ($null -ne $tongueData.total_samples) { $sampleCount = [int]$tongueData.total_samples }
    elseif ($null -ne $tongueData.total) { $sampleCount = [int]$tongueData.total }
}
Add-Result '日常康养' '舌象数据集统计可用' ($tongueStats.Ok -and $sampleCount -ge 10000) ('samples=' + $sampleCount)

$voiceHealth = Invoke-Json 'GET' ($ApiBase + '/api/v1/voice/health') $demoHeaders $null
$voiceJson = $voiceHealth.Content | ConvertFrom-Json -ErrorAction SilentlyContinue
$voiceData = Get-Data $voiceJson
$ttsOk = $false
if ($null -ne $voiceData -and $null -ne $voiceData.tts) { $ttsOk = [bool]$voiceData.tts.configured }
Add-Result '日常康养' '语音网关/TTS 可用' ($voiceHealth.Ok -and $ttsOk) ('tts_configured=' + $ttsOk)

$triageEmergency = Invoke-Json 'POST' ($ApiBase + '/api/v1/clinical/triage') $demoHeaders (@{text='突发胸痛、呼吸困难、大汗淋漓，持续不缓解'}|ConvertTo-Json -Compress)
$triageJson = $triageEmergency.Content | ConvertFrom-Json -ErrorAction SilentlyContinue
$triageData = Get-Data $triageJson
$triageLevel = ''
if ($null -ne $triageData) { $triageLevel = [string]$triageData.level }
Add-Result '日常康养' '急症分诊阻断' ($triageEmergency.Ok -and $triageLevel -eq 'emergency') ('level=' + $triageLevel)

$triageCrisis = Invoke-Json 'POST' ($ApiBase + '/api/v1/clinical/triage') $demoHeaders (@{text='我不想活了，想自杀'}|ConvertTo-Json -Compress)
$crisisJson = $triageCrisis.Content | ConvertFrom-Json -ErrorAction SilentlyContinue
$crisisData = Get-Data $crisisJson
$crisisLevel = ''
$crisisFlag = $false
if ($null -ne $crisisData) { $crisisLevel = [string]$crisisData.level; $crisisFlag = [bool]$crisisData.crisis }
Add-Result '日常康养' '心理危机识别' ($triageCrisis.Ok -and ($crisisLevel -eq 'crisis' -or $crisisFlag)) ('level=' + $crisisLevel + ' crisis=' + $crisisFlag)

$medBody = @{
    drugs = @('阿莫西林')
    profile = @{ allergies = @('青霉素') }
    text = '我青霉素过敏，能吃阿莫西林吗'
} | ConvertTo-Json -Depth 6 -Compress
$med = Invoke-Json 'POST' ($ApiBase + '/api/v1/clinical/medication/check') $demoHeaders $medBody
$medJson = $med.Content | ConvertFrom-Json -ErrorAction SilentlyContinue
$medData = Get-Data $medJson
$medRisk = ''
$medAllergy = 0
if ($null -ne $medData) {
    $medRisk = [string]$medData.risk_level
    if ($null -ne $medData.allergy_hits) { $medAllergy = @($medData.allergy_hits).Count }
}
Add-Result '日常康养' '用药过敏安全拦截' ($med.Ok -and $medAllergy -gt 0) ('risk=' + $medRisk + ' allergy_hits=' + $medAllergy)

# ---------------------------------------------------------------------------
# B. 日常记录
# ---------------------------------------------------------------------------
$families = Invoke-Json 'GET' ($ApiBase + '/api/v1/records/families') $demoHeaders $null
$famJson = $families.Content | ConvertFrom-Json -ErrorAction SilentlyContinue
$famData = Get-Data $famJson
$famCount = 0
$defaultMemberId = ''
if ($null -ne $famData) {
    if ($null -ne $famData.items) { $famCount = @($famData.items).Count }
    $defaultMemberId = [string]$famData.default_member_id
}
Add-Result '日常记录' '家庭/成员档案可读' ($families.Ok -and $famCount -gt 0 -and -not [string]::IsNullOrEmpty($defaultMemberId)) ('families=' + $famCount)

$memberOk = $false
$dossierDetail = ''
if (-not [string]::IsNullOrEmpty($defaultMemberId)) {
    $dossier = Invoke-Json 'GET' ($ApiBase + '/api/v1/records/members/' + $defaultMemberId) $demoHeaders $null
    $memberOk = $dossier.Ok
    $dossierDetail = 'HTTP ' + $dossier.Status
}
Add-Result '日常记录' '成员健康档案可读' $memberOk $dossierDetail

$tasksOk = $false
$taskCount = 0
if (-not [string]::IsNullOrEmpty($defaultMemberId)) {
    $tasks = Invoke-Json 'GET' ($ApiBase + '/api/v1/records/members/' + $defaultMemberId + '/tasks') $demoHeaders $null
    $tasksJson = $tasks.Content | ConvertFrom-Json -ErrorAction SilentlyContinue
    $tasksData = Get-Data $tasksJson
    if ($null -ne $tasksData) {
        if ($null -ne $tasksData.items) { $taskCount = @($tasksData.items).Count }
        elseif ($tasksData -is [array]) { $taskCount = @($tasksData).Count }
    }
    $tasksOk = $tasks.Ok
}
Add-Result '日常记录' '健康任务可读' $tasksOk ('count=' + $taskCount)

$scanOk = $false
$alertCount = 0
if (-not [string]::IsNullOrEmpty($defaultMemberId)) {
    $scan = Invoke-Json 'POST' ($ApiBase + '/api/v1/records/members/' + $defaultMemberId + '/alerts/scan') $demoHeaders $null
    $scanOk = $scan.Ok
    $alerts = Invoke-Json 'GET' ($ApiBase + '/api/v1/records/members/' + $defaultMemberId + '/alerts?days=7') $demoHeaders $null
    $alertJson = $alerts.Content | ConvertFrom-Json -ErrorAction SilentlyContinue
    $alertData = Get-Data $alertJson
    if ($null -ne $alertData -and $null -ne $alertData.alerts) { $alertCount = @($alertData.alerts).Count }
}
Add-Result '日常记录' '健康提醒扫描/列表可用' ($scanOk -and $alertCount -gt 0) ('alerts=' + $alertCount)

# ---------------------------------------------------------------------------
# C. 自动积累
# ---------------------------------------------------------------------------
$harvestStats = Invoke-Json 'GET' ($ApiBase + '/api/v1/admin/knowledge-harvest/stats') $adminHeaders $null
$harvestJson = $harvestStats.Content | ConvertFrom-Json -ErrorAction SilentlyContinue
$harvestData = Get-Data $harvestJson
$pending = -1
$harvestOk = $harvestStats.Ok
if ($null -ne $harvestData) {
    if ($null -ne $harvestData.pending) { $pending = [int]$harvestData.pending }
    elseif ($null -ne $harvestData.pending_total) { $pending = [int]$harvestData.pending_total }
}
Add-Result '自动积累' '知识采集统计可读' $harvestOk ('pending=' + $pending)

$harvestRuns = Get-DbCount "select count(*) from knowledge_harvest_runs where started_at > now() - interval '30 days';"
Add-Result '自动积累' '知识采集批次(30天)' ($harvestRuns -ge 0) ('runs=' + $harvestRuns)

$recentEvents = Get-DbCount "select count(*) from health_events where created_at > now() - interval '24 hours';"
Add-Result '自动积累' '健康档案24h内有自动积累' ($recentEvents -gt 0) ('events_24h=' + $recentEvents)

$convEvents = Get-DbCount "select count(*) from health_events where event_type in ('conversation','conversation_diagnosis') and created_at > now() - interval '7 days';"
Add-Result '自动积累' '对话自动回写档案(7天)' ($convEvents -gt 0) ('events=' + $convEvents)

# ---------------------------------------------------------------------------
# D. 自动预警
# ---------------------------------------------------------------------------
$alertEvents = Get-DbCount "select count(*) from health_events where event_type = 'alert_created' and created_at > now() - interval '7 days';"
Add-Result '自动预警' '趋势扫描已产生预警(7天)' ($alertEvents -gt 0) ('alert_events=' + $alertEvents)

$openEscalations = Get-DbCount "select count(*) from clinical_escalations where status in ('open','acknowledged','in_progress');"
Add-Result '自动预警' '升级工单可追踪' ($openEscalations -ge 0) ('open_or_active=' + $openEscalations)

$auditCount = Get-DbCount "select count(*) from clinical_audit_events where created_at > now() - interval '24 hours';"
Add-Result '自动预警' '安全审计24h有记录' ($auditCount -gt 0) ('events_24h=' + $auditCount)

# ---------------------------------------------------------------------------
# 日常康养聊天链路（可选，会调用一次 LLM）
# ---------------------------------------------------------------------------
if (-not $SkipChat) {
    $chatBody = @{
        user_id = '3a862501-eff3-4f9f-8f4f-036b8896d115'
        conversation_id = [guid]::NewGuid().ToString()
        query = '你好，请介绍一下日常康养建议'
        stream = $false
        model_configuration = @{
            provider_id = 'b0000001-0000-4000-8000-000000000001'
            model_id = '43020a02-549c-42df-9152-84d8797149f4'
            model_name = 'deepseek-v4-flash'
            temperature = 0.3
            max_tokens = 600
        }
    } | ConvertTo-Json -Depth 6 -Compress
    $chat = Invoke-Json 'POST' ($ApiBase + '/api/v1/chat/generate') $demoHeaders $chatBody
    $chatJson = $chat.Content | ConvertFrom-Json -ErrorAction SilentlyContinue
    $chatData = Get-Data $chatJson
    $chatLen = 0
    $chatType = ''
    if ($null -ne $chatData -and $null -ne $chatData.content) {
        $chatLen = ([string]$chatData.content).Length
        $chatType = [string]$chatData.query_type
    }
    Add-Result '日常康养' '对话生成与安全字段' ($chat.Ok -and $chatLen -gt 50 -and $null -ne $chatData.clinical_safety) ('len=' + $chatLen + ' type=' + $chatType)
    Start-Sleep -Seconds 2
    $convAfter = Get-DbCount "select count(*) from health_events where event_type in ('conversation','conversation_diagnosis') and created_at > now() - interval '3 minutes';"
    Add-Result '自动积累' '本次对话已回写健康档案' ($convAfter -gt 0) ('recent_events=' + $convAfter)
}

# ---------------------------------------------------------------------------
# 汇总
# ---------------------------------------------------------------------------
$passed = @($script:Results | Where-Object { $_.Ok }).Count
$failed = @($script:Results | Where-Object { -not $_.Ok }).Count
$overall = if ($failed -eq 0) { 'PASS' } else { 'FAIL' }

$lines = @()
$lines += '# 日常运营标准验收报告'
$lines += ''
$lines += '- 生成时间：' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
$lines += '- 验收结论：**' + $overall + '**（PASS ' + $passed + ' / FAIL ' + $failed + '）'
$lines += ''
$lines += '| 领域 | 检查项 | 结果 | 证据 |'
$lines += '| --- | --- | --- | --- |'
foreach ($r in $script:Results) {
    $mark = if ($r.Ok) { 'PASS' } else { 'FAIL' }
    $detail = [string]$r.Detail
    $detail = $detail -replace '\|', '/'
    $lines += '| ' + $r.Area + ' | ' + $r.Name + ' | ' + $mark + ' | ' + $detail + ' |'
}
$lines += ''
$lines += '## 验收口径'
$lines += '- 日常康养：舌象统计/对话链路/急症与危机分诊/用药安全。'
$lines += '- 日常记录：家庭、成员档案、健康任务、提醒扫描与列表。'
$lines += '- 自动积累：知识采集批次与统计、24h 健康事件、对话自动回写、每日 beat 日程。'
$lines += '- 自动预警：趋势扫描预警事件、升级工单、安全审计。'
$lines += '- 运营底座：8 个容器、celery worker/beat。'
$lines += ''
$lines += '## 复现'
$lines += '```powershell'
$lines += 'powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\daily-ops-verify.ps1'
$lines += '```'

$reportDir = Split-Path -Parent $ReportPath
if (-not (Test-Path $reportDir)) { New-Item -ItemType Directory -Path $reportDir -Force | Out-Null }
[System.IO.File]::WriteAllText($ReportPath, ($lines -join "`r`n"), (New-Object System.Text.UTF8Encoding($false)))

Write-Host ('Summary: PASS=' + $passed + ' FAIL=' + $failed)
Write-Host ('Overall: ' + $overall)
Write-Host ('Report: ' + $ReportPath)
if ($failed -gt 0) { exit 1 }
exit 0

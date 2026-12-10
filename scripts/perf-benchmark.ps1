# ============================================================================
#  perf-benchmark.ps1 - conversation latency benchmark (SSE streaming)
#
#  Measures, for 5 representative query classes (3 runs each, concurrency=1):
#    * first byte (first SSE body byte received)
#    * first step (first non-content event, e.g. the safety-check step)
#    * first content token
#    * done (done event / [DONE])
#    * SSE event count and query_type
#
#  Modes:
#    (none)      measure and write docs\perf-report.md + docs\perf-report.json
#    -Baseline   measure and save docs\perf-baseline.json (pre-optimisation)
#    -Compare    measure, compare p50/p95 against docs\perf-baseline.json and
#                write the before/after report (percent change)
#
#  The benchmark logs in with the demo account, reads the DeepSeek V4 Flash
#  provider/model from /api/v1/providers_with_models, then sends streaming
#  (stream=true) requests. It only reads APIs; it never changes data.
#
#  Windows PowerShell 5.1 / ASCII source. SSE bodies are decoded as UTF-8 from
#  raw bytes. Exit code: 0 when all requests completed, 1 when any failed.
#
#  Usage:
#    powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\perf-benchmark.ps1 -Baseline
#    powershell ... -Compare
#    powershell ... -Runs 1            # quick sanity run
# ============================================================================

[CmdletBinding()]
param(
    [string]$ApiBase   = 'http://localhost:7640',
    [string]$DemoUser  = 'records_demo@example.com',
    [string]$DemoPass  = 'Demo123456',
    [int]$Runs         = 3,
    [int]$TimeoutSec   = 300,
    [int]$StableSeconds = 90,
    [int]$MaxWaitSeconds = 900,
    [switch]$SkipWaitStable,
    [switch]$Baseline,
    [switch]$Compare,
    [switch]$UniqueQuerySuffix,
    [string]$BaselinePath = '',
    [string]$ReportMd     = '',
    [string]$ReportJson   = '',
    [switch]$NoRegister,
    [string]$PerfEmail    = '',
    [string]$PerfPassword = 'Demo123456'
)

$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Net.Http -ErrorAction SilentlyContinue
$script:Root = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrEmpty($BaselinePath)) { $BaselinePath = Join-Path $script:Root 'docs\perf-baseline.json' }
if ([string]::IsNullOrEmpty($ReportMd))     { $ReportMd     = Join-Path $script:Root 'docs\perf-report.md' }
if ([string]::IsNullOrEmpty($ReportJson))   { $ReportJson   = Join-Path $script:Root 'docs\perf-report.json' }
$script:StartTime = Get-Date

# Query classes (UTF-8 base64 to keep this file ASCII)
#   simple   : "hello"
#   profile  : "I have had insomnia recently, what should I do"
#   diagnose : "cold, fatigue, insomnia, high blood pressure - how to differentiate"
#   herb     : "what are the effects of licorice root"
#   syndrome : "what syndrome types does Xiaoke have"
$QUERIES = @(
    [pscustomobject]@{ Key = 'simple';   Label = 'simple chat';          QueryB64 = '5L2g5aW9' },
    [pscustomobject]@{ Key = 'profile';  Label = 'profile-based advice'; QueryB64 = '5oiR5pyA6L+R5aSx55yg5oCO5LmI5Yqe' },
    [pscustomobject]@{ Key = 'diagnose'; Label = 'TCM differentiation';  QueryB64 = '5oCV5Ya35LmP5Yqb5aSx55yg6KGA5Y6L5YGP6auY5oCO5LmI6L6o6K+B' },
    [pscustomobject]@{ Key = 'herb';     Label = 'herb knowledge';       QueryB64 = '55SY6I2J5pyJ5LuA5LmI5Yqf5pWI' },
    [pscustomobject]@{ Key = 'syndrome'; Label = 'syndrome knowledge';   QueryB64 = '5raI5ri05pyJ5ZOq5Lqb6K+B5Z6L' }
)

# ---------------------------------------------------------------------------
# helpers
# ---------------------------------------------------------------------------
function Invoke-HttpProbe {
    param([string]$Method, [string]$Url, $Headers, [string]$Body)
    $result = [pscustomobject]@{ Ok = $false; Status = 0; Content = ''; Error = '' }
    $req = @{ Uri = $Url; Method = $Method; UseBasicParsing = $true; TimeoutSec = $TimeoutSec }
    if ($null -ne $Headers) { $req.Headers = $Headers }
    if (-not [string]::IsNullOrEmpty($Body)) {
        $req.Body        = [System.Text.Encoding]::UTF8.GetBytes($Body)
        $req.ContentType = 'application/json; charset=utf-8'
    }
    try {
        $resp = Invoke-WebRequest @req
        $result.Status = [int]$resp.StatusCode
        $rawBytes = $null
        try {
            $rawStream = $resp.RawContentStream
            if ($null -ne $rawStream) {
                $rawStream.Position = 0
                $copyStream = New-Object System.IO.MemoryStream
                $rawStream.CopyTo($copyStream)
                $rawBytes = $copyStream.ToArray()
                $copyStream.Dispose()
            }
        } catch { }
        if ($null -ne $rawBytes) { $result.Content = [System.Text.Encoding]::UTF8.GetString($rawBytes) }
        else { $result.Content = [string]$resp.Content }
        $result.Ok = ($result.Status -ge 200 -and $result.Status -lt 300)
    } catch {
        try {
            $resp = $_.Exception.Response
            if ($null -ne $resp) { $result.Status = [int]$resp.StatusCode }
        } catch { }
        if ($result.Status -gt 0) { $result.Error = 'HTTP ' + $result.Status }
        else { $result.Error = 'connection failed or timed out' }
    }
    return $result
}

function ConvertFrom-JsonSafe {
    param([string]$Text)
    try { return ($Text | ConvertFrom-Json) } catch { return $null }
}

function Get-ContainerUptimeSeconds {
    $status = docker ps --filter 'name=zhongyi-backend' --format '{{.Status}}' 2>$null
    if ($null -eq $status) { return -1 }
    $text = ($status | Out-String).Trim()
    if ($text -match 'Up (\d+) (second|seconds)') { return [int]$Matches[1] }
    if ($text -match 'Up (\d+) (minute|minutes)') { return ([int]$Matches[1]) * 60 }
    if ($text -match 'Up (\d+) (hour|hours)')    { return ([int]$Matches[1]) * 3600 }
    return -1
}

function Wait-BackendStable {
    if ($null -eq (Get-Command docker -ErrorAction SilentlyContinue)) { return }
    $deadline = (Get-Date).AddSeconds($MaxWaitSeconds)
    while ((Get-Date) -lt $deadline) {
        $state = 'unknown'; $health = 'none'
        $inspect = & docker inspect -f '{{.State.Status}}|{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' zhongyi-backend 2>$null
        if ($LASTEXITCODE -eq 0) {
            $parts = (($inspect | Out-String).Trim()) -split '\|'
            if ($parts.Length -ge 2) { $state = $parts[0].Trim(); $health = $parts[1].Trim() }
        }
        $uptime = Get-ContainerUptimeSeconds
        if ($state -eq 'running' -and $health -eq 'healthy' -and $uptime -ge $StableSeconds) {
            Write-Host ('[INFO] backend stable: state=' + $state + ' uptime=' + $uptime + 's') -ForegroundColor Cyan
            return
        }
        Write-Host ('[INFO] waiting for stable backend (state=' + $state + '/' + $health + ' uptime=' + $uptime + 's)...') -ForegroundColor Cyan
        Start-Sleep -Seconds 10
    }
}

function Get-Percentile {
    param([double[]]$Values, [double]$Pct)
    $arr = @($Values | Sort-Object)
    if ($arr.Count -eq 0) { return 0 }
    if ($arr.Count -eq 1) { return [double]$arr[0] }
    $rank = ($Pct / 100.0) * ($arr.Count - 1)
    $low = [int][Math]::Floor($rank)
    $high = [int][Math]::Ceiling($rank)
    if ($low -eq $high) { return [double]$arr[$low] }
    $frac = $rank - $low
    return [double]$arr[$low] + ($arr[$high] - $arr[$low]) * $frac
}

function Get-Stats {
    param([double[]]$Values)
    $arr = @($Values | Where-Object { $_ -ge 0 })
    if ($arr.Count -eq 0) { return [pscustomobject]@{ P50 = 0; P95 = 0; Mean = 0; N = 0 } }
    $sum = 0.0
    foreach ($v in $arr) { $sum += $v }
    return [pscustomobject]@{
        P50  = [Math]::Round((Get-Percentile -Values $arr -Pct 50), 1)
        P95  = [Math]::Round((Get-Percentile -Values $arr -Pct 95), 1)
        Mean = [Math]::Round($sum / $arr.Count, 1)
        N    = $arr.Count
    }
}

function Measure-SseRequest {
    param([string]$Token, [string]$UserId, [string]$MemberId, [string]$Query, $ModelCfg)
    $result = [pscustomobject]@{
        Ok = $false; Http = 0; Error = '';
        HeadersMs = -1; FirstByteMs = -1; FirstStepMs = -1; FirstContentMs = -1; DoneMs = -1;
        Events = 0; QueryType = '';
    }
    $payload = @{
        user_id             = $UserId
        conversation_id     = [guid]::NewGuid().ToString()
        member_id           = $MemberId
        query               = $Query
        stream              = $true
        enable_thinking     = $false
        model_configuration = $ModelCfg
    } | ConvertTo-Json -Depth 6 -Compress
    $bodyBytes = [System.Text.Encoding]::UTF8.GetBytes($payload)
    $client = New-Object System.Net.Http.HttpClient
    $client.Timeout = [TimeSpan]::FromSeconds($TimeoutSec)
    try {
        $request = New-Object System.Net.Http.HttpRequestMessage -ArgumentList @([System.Net.Http.HttpMethod]::Post, ($ApiBase + '/api/v1/chat/generate'))
        $request.Headers.Authorization = New-Object System.Net.Http.Headers.AuthenticationHeaderValue -ArgumentList @('Bearer', $Token)
        $content = New-Object System.Net.Http.ByteArrayContent -ArgumentList @(,$bodyBytes)
        $content.Headers.ContentType = New-Object System.Net.Http.Headers.MediaTypeHeaderValue -ArgumentList @('application/json')
        $request.Content = $content
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        $response = $client.SendAsync($request, [System.Net.Http.HttpCompletionOption]::ResponseHeadersRead).Result
        $result.Http = [int]$response.StatusCode
        $result.HeadersMs = [int]$sw.ElapsedMilliseconds
        if (-not $response.IsSuccessStatusCode) {
            $result.Error = 'HTTP ' + $result.Http
            return $result
        }
        $stream = $response.Content.ReadAsStreamAsync().Result
        $buffer = New-Object byte[] 8192
        $acc = New-Object System.Collections.Generic.List[byte]
        $textScanned = ''
        $processedLines = 0
        $seenDone = $false
        $firstStep = $false
        $firstContent = $false
        while (-not $seenDone) {
            $read = $stream.Read($buffer, 0, $buffer.Length)
            if ($read -le 0) { break }
            if ($result.FirstByteMs -lt 0) { $result.FirstByteMs = [int]$sw.ElapsedMilliseconds }
            for ($i = 0; $i -lt $read; $i++) { $acc.Add($buffer[$i]) }
            $allText = [System.Text.Encoding]::UTF8.GetString($acc.ToArray())
            $lines = $allText -split "`n"
            $completeCount = $lines.Count - 1
            for ($li = $processedLines; $li -lt $completeCount; $li++) {
                $line = $lines[$li]
                $t = $line.Trim()
                if (-not $t.StartsWith('data:')) { continue }
                $payloadText = $t.Substring(5).Trim()
                if ($payloadText -eq '[DONE]') {
                    if (-not $firstStep) { $result.FirstStepMs = [int]$sw.ElapsedMilliseconds }
                    $seenDone = $true
                    $result.DoneMs = [int]$sw.ElapsedMilliseconds
                    break
                }
                $ev = ConvertFrom-JsonSafe $payloadText
                if ($null -eq $ev) { continue }
                $result.Events = $result.Events + 1
                $etype = ''
                if ($null -ne $ev.type) { $etype = [string]$ev.type }
                if ($etype -eq 'done') {
                    if ($null -ne $ev.query_type) { $result.QueryType = [string]$ev.query_type }
                    $seenDone = $true
                    $result.DoneMs = [int]$sw.ElapsedMilliseconds
                    continue
                }
                if (($etype -eq 'thread_init') -or ($etype -eq 'content')) {
                    if ($etype -eq 'content' -and -not $firstContent) {
                        $firstContent = $true
                        $result.FirstContentMs = [int]$sw.ElapsedMilliseconds
                    }
                    continue
                }
                if (-not $firstStep) {
                    $firstStep = $true
                    $result.FirstStepMs = [int]$sw.ElapsedMilliseconds
                }
            }
            $processedLines = $completeCount
        }
        $sw.Stop()
        if ($result.DoneMs -lt 0) { $result.DoneMs = [int]$sw.ElapsedMilliseconds }
        if ($result.FirstByteMs -lt 0) { $result.FirstByteMs = [int]$sw.ElapsedMilliseconds }
        $result.Ok = ($result.Http -ge 200 -and $result.Http -lt 300)
        if ($result.Ok -and $result.Events -le 3) {
            # A normal chat emits several step/content events; an almost empty
            # stream means the backend failed mid-generation (observed when a
            # deployed build raised and the stream closed after 2-3 events).
            $result.Ok = $false
            $result.Error = 'suspicious empty SSE (events=' + $result.Events + ')'
        }
        # Close the SSE stream promptly.
        $stream.Close()
        return $result
    } catch {
        $result.Error = $_.Exception.Message
        return $result
    } finally {
        $client.Dispose()
    }
}

function Write-PerfReport {
    param($Items, $Overall, $Environment, $Mode, $BaselineData, [string]$MdPath, [string]$JsonPath)
    $md = New-Object System.Collections.Generic.List[string]
    $md.Add('# Conversation performance benchmark')
    $md.Add('')
    $md.Add('- generated_at: ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz'))
    $md.Add('- mode: ' + $Mode)
    $md.Add('- environment:')
    foreach ($k in $Environment.Keys) { $md.Add('  - ' + $k + ': ' + $Environment[$k]) }
    $md.Add('')
    $md.Add('## p50 / p95 / mean per query class (ms)')
    $md.Add('')
    $md.Add('| class | runs | first byte p50/p95 | first step p50/p95 | first content p50/p95 | done p50/p95 | events | query_type |')
    $md.Add('|---|---|---|---|---|---|---|---|')
    $totalRuns = 0; $failedRuns = 0
    foreach ($q in $Items) {
        $row = '| ' + $q.Label + ' | ' + $q.Runs.Count + ' | ' +
            $q.Stats.FirstByte.P50 + '/' + $q.Stats.FirstByte.P95 + ' | ' +
            $q.Stats.FirstStep.P50 + '/' + $q.Stats.FirstStep.P95 + ' | ' +
            $q.Stats.FirstContent.P50 + '/' + $q.Stats.FirstContent.P95 + ' | ' +
            $q.Stats.Done.P50 + '/' + $q.Stats.Done.P95 + ' | ' + $q.Stats.Events + ' | ' + $q.QueryType + ' |'
        $md.Add($row)
        $totalRuns += $q.Runs.Count
        foreach ($r in $q.Runs) { if (-not $r.Ok) { $failedRuns = $failedRuns + 1 } }
    }
    $hasMulti = $false
    foreach ($q in $Items) { if ($q.Runs.Count -ge 2) { $hasMulti = $true } }
    if ($hasMulti) {
        $md.Add('')
        $md.Add('## Cold / hit split (run 1 vs run 2)')
        $md.Add('')
        $md.Add('| class | run1 (cold) first_content / done | run2 (hit) first_content / done | done change |')
        $md.Add('|---|---|---|---|')
        foreach ($q in $Items) {
            if ($q.Runs.Count -lt 2) { continue }
            $r1 = $q.Runs[0]; $r2 = $q.Runs[1]
            $chg = 0.0
            if ($r1.DoneMs -gt 0) { $chg = [Math]::Round(($r2.DoneMs - $r1.DoneMs) / $r1.DoneMs * 100.0, 1) }
            $md.Add('| ' + $q.Label + ' | ' + $r1.FirstContentMs + ' / ' + $r1.DoneMs + ' ms | ' + $r2.FirstContentMs + ' / ' + $r2.DoneMs + ' ms | ' + $chg + '% |')
        }
        $md.Add('')
        $md.Add('- note: hit requires the non-personalised answer cache (CHAT_ANSWER_CACHE, TTL 600s); personalised / emergency / medication-risk requests are not cached.')
    }
    if ($null -ne $BaselineData) {
        $md.Add('')
        $md.Add('## Before / after comparison (percent change vs baseline)')
        $md.Add('')
        $md.Add('- baseline generated_at: ' + $BaselineData.generated_at)
        $md.Add('- account: baseline=demo (records_demo), current=' + $Environment['account'] + ' (' + $Environment['account_type'] + ') - a fresh account has an empty profile, so latency composition may differ slightly')
        $md.Add('')
        $md.Add('| metric | baseline p50 | current p50 | p50 change | baseline p95 | current p95 | p95 change |')
        $md.Add('|---|---|---|---|---|---|---|')
        $baselineKeyMap = @{ FirstByte = 'first_byte'; FirstStep = 'first_step'; FirstContent = 'first_content'; Done = 'done' }
        foreach ($metric in @('FirstByte', 'FirstStep', 'FirstContent', 'Done')) {
            $bKey = $baselineKeyMap[$metric]
            $bq = $BaselineData.overall.$bKey
            $cq = $Overall.$metric
            $p50Change = 0.0; $p95Change = 0.0
            if ($null -ne $bq -and $bq.P50 -gt 0) { $p50Change = [Math]::Round(($cq.P50 - $bq.P50) / $bq.P50 * 100.0, 1) }
            if ($null -ne $bq -and $bq.P95 -gt 0) { $p95Change = [Math]::Round(($cq.P95 - $bq.P95) / $bq.P95 * 100.0, 1) }
            $md.Add('| ' + $metric + ' | ' + $bq.P50 + ' | ' + $cq.P50 + ' | ' + $p50Change + '% | ' + $bq.P95 + ' | ' + $cq.P95 + ' | ' + $p95Change + '% |')
        }
    }
    $md.Add('')
    $md.Add('## Run details')
    $md.Add('')
    $md.Add('| class | run | http | first byte | first step | first content | done | events | query_type |')
    $md.Add('|---|---|---|---|---|---|---|---|---|')
    foreach ($q in $Items) {
        $idx = 0
        foreach ($r in $q.Runs) {
            $idx = $idx + 1
            $md.Add('| ' + $q.Label + ' | ' + $idx + ' | ' + $r.Http + ' | ' + $r.FirstByteMs + ' | ' + $r.FirstStepMs + ' | ' + $r.FirstContentMs + ' | ' + $r.DoneMs + ' | ' + $r.Events + ' | ' + $r.QueryType + ' |')
        }
    }
    $md.Add('')
    $md.Add('- total runs: ' + $totalRuns + ', failed: ' + $failedRuns)
    $md.Add('- notes: times are wall-clock milliseconds from request start; first step = first non-content SSE event; concurrency = 1; LLM answers vary so numbers carry some natural jitter.')
    $mdDir = Split-Path -Parent $MdPath
    if (-not (Test-Path $mdDir)) { New-Item -ItemType Directory -Path $mdDir -Force | Out-Null }
    [System.IO.File]::WriteAllLines($MdPath, $md, (New-Object System.Text.UTF8Encoding($false)))

    $json = [ordered]@{
        generated_at = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz')
        mode         = $Mode
        environment  = $Environment
        queries      = @()
        overall      = [ordered]@{}
        baseline     = $BaselineData
    }
    foreach ($q in $Items) {
        $json.queries += [ordered]@{
            key        = $q.Key
            label      = $q.Label
            query_type = $q.QueryType
            runs       = @($q.Runs | ForEach-Object {
                [ordered]@{
                    ok = $_.Ok; http = $_.Http; error = $_.Error
                    first_byte_ms = $_.FirstByteMs; first_step_ms = $_.FirstStepMs
                    first_content_ms = $_.FirstContentMs; done_ms = $_.DoneMs
                    events = $_.Events; query_type = $_.QueryType
                }
            })
            stats = [ordered]@{
                first_byte    = $q.Stats.FirstByte
                first_step    = $q.Stats.FirstStep
                first_content = $q.Stats.FirstContent
                done          = $q.Stats.Done
                events        = $q.Stats.Events
            }
        }
    }
    $coldHit = @()
    foreach ($q in $Items) {
        if ($q.Runs.Count -lt 2) { continue }
        $r1 = $q.Runs[0]; $r2 = $q.Runs[1]
        $coldHit += [ordered]@{
            class = $q.Key; label = $q.Label
            cold = [ordered]@{ first_content_ms = $r1.FirstContentMs; done_ms = $r1.DoneMs; events = $r1.Events }
            hit = [ordered]@{ first_content_ms = $r2.FirstContentMs; done_ms = $r2.DoneMs; events = $r2.Events }
        }
    }
    $json['cold_hit'] = $coldHit
    foreach ($metric in @('FirstByte', 'FirstStep', 'FirstContent', 'Done')) {
        $json.overall[$metric] = $Overall.$metric
    }
    $jsonText = $json | ConvertTo-Json -Depth 8
    [System.IO.File]::WriteAllText($JsonPath, $jsonText, (New-Object System.Text.UTF8Encoding($false)))
}

# ---------------------------------------------------------------------------
# main
# ---------------------------------------------------------------------------
Write-Host '============================================================'
Write-Host ' conversation performance benchmark (SSE, PS5.1)'
Write-Host (' api : ' + $ApiBase)
Write-Host (' mode: ' + $(if ($Baseline) { 'baseline' } elseif ($Compare) { 'compare' } else { 'measure' }))
Write-Host '============================================================'

if (-not $SkipWaitStable) { Wait-BackendStable }

if ($Compare -and -not (Test-Path $BaselinePath)) {
    Write-Host ('[FAIL] baseline file not found: ' + $BaselinePath) -ForegroundColor Red
    exit 1
}
$baselineData = $null
if ($Compare) {
    $baselineData = ConvertFrom-JsonSafe ([System.IO.File]::ReadAllText($BaselinePath, [System.Text.Encoding]::UTF8))
    if ($null -eq $baselineData) {
        Write-Host '[FAIL] baseline file is not valid JSON' -ForegroundColor Red
        exit 1
    }
}

# login
# A fresh perf account avoids the demo account's 30-requests/5min rate limit.
$loginEmail = $DemoUser
$loginPass = $DemoPass
$accountType = 'demo'
if (-not $NoRegister) {
    $ts = Get-Date -Format 'yyyyMMddHHmmss'
    $perfUser = ''
    if ([string]::IsNullOrEmpty($PerfEmail)) {
        $PerfEmail = 'perfbench_' + $ts + '@example.com'
        $perfUser = 'perfbench_' + $ts
    } else {
        $perfUser = ($PerfEmail -split '@')[0]
    }
    $registerBody = (@{ username = $perfUser; email = $PerfEmail; password = $PerfPassword; role = 'patient' } | ConvertTo-Json -Compress)
    $registerProbe = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + '/api/v1/users/register') -Body $registerBody
    if ($registerProbe.Ok) {
        $loginEmail = $PerfEmail
        $loginPass = $PerfPassword
        $accountType = 'perf-fresh'
        Write-Host ('[INFO] registered fresh perf account: ' + $PerfEmail) -ForegroundColor Cyan
    } else {
        Write-Host ('[WARN] perf account registration failed (HTTP ' + $registerProbe.Status + '); falling back to demo account') -ForegroundColor Yellow
    }
}
$loginBody = (@{ email = $loginEmail; password = $loginPass } | ConvertTo-Json -Compress)
$loginProbe = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + '/api/v1/users/login') -Body $loginBody
$token = ''; $userId = ''
if ($loginProbe.Ok) {
    $loginJson = ConvertFrom-JsonSafe $loginProbe.Content
    if ($null -ne $loginJson.Data) {
        if ($null -ne $loginJson.Data.access_token) { $token = [string]$loginJson.Data.access_token }
        if ($null -ne $loginJson.Data.user_id) { $userId = [string]$loginJson.Data.user_id }
    }
}
if ([string]::IsNullOrEmpty($token)) {
    Write-Host ('[FAIL] demo login failed: HTTP ' + $loginProbe.Status + ' ' + $loginProbe.Error) -ForegroundColor Red
    exit 1
}
$authHeaders = @{ Authorization = ('Bearer ' + $token) }

# member
$familiesProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/records/families') -Headers $authHeaders
$memberId = ''
$familiesJson = ConvertFrom-JsonSafe $familiesProbe.Content
if ($null -ne $familiesJson.Data -and $null -ne $familiesJson.Data.default_member_id) { $memberId = [string]$familiesJson.Data.default_member_id }
if ([string]::IsNullOrEmpty($memberId)) {
    Write-Host '[FAIL] no default member for demo account' -ForegroundColor Red
    exit 1
}

# model configuration: pick DeepSeek V4 Flash from providers_with_models
$modelCfg = $null
$modelLabel = ''
$providersProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/providers_with_models') -Headers $authHeaders
$providersJson = ConvertFrom-JsonSafe $providersProbe.Content
if ($null -ne $providersJson -and $null -ne $providersJson.Data) {
    foreach ($p in @($providersJson.Data)) {
        $models = @()
        if ($null -ne $p.models) { $models = @($p.models) }
        foreach ($m in $models) {
            $label = [string]$m.label
            $name = [string]$m.model_name
            if ($label -match 'DeepSeek V4 Flash' -or $name -eq 'deepseek-v4-flash') {
                $modelCfg = @{
                    provider_id = [string]$p.id
                    model_id    = [string]$m.id
                    model_name  = $name
                    temperature = 0.7
                    top_p       = 1.0
                    max_tokens  = 1200
                }
                $modelLabel = $label
                break
            }
        }
        if ($null -ne $modelCfg) { break }
    }
}
if ($null -eq $modelCfg) {
    $modelCfg = @{
        provider_id = 'b0000001-0000-4000-8000-000000000001'
        model_id    = '43020a02-549c-42df-9152-84d8797149f4'
        model_name  = 'deepseek-v4-flash'
        temperature = 0.7
        top_p       = 1.0
        max_tokens  = 1200
    }
    $modelLabel = 'DeepSeek V4 Flash (fallback)'
}

# environment info
$version = 'unknown'
try {
    $v = & docker inspect -f '{{.Config.Image}}|{{.State.StartedAt}}' zhongyi-backend 2>$null
    if ($LASTEXITCODE -eq 0) { $version = (($v | Out-String).Trim()) }
} catch { }
$environment = [ordered]@{
    api_base       = $ApiBase
    backend        = $version
    account        = $loginEmail
    account_type   = $accountType
    backend_uptime = (Get-ContainerUptimeSeconds)
    model          = $modelLabel
    provider_id    = $modelCfg.provider_id
    model_id       = $modelCfg.model_id
    runs_per_query = $Runs
    concurrency    = 1
    unique_query_suffix = [bool]$UniqueQuerySuffix
    host           = $env:COMPUTERNAME
    ps_version     = $PSVersionTable.PSVersion.ToString()
}

# run all queries
$queryResults = @()
$suffixToken = ''
if ($UniqueQuerySuffix) { $suffixToken = ' [probe-' + ([guid]::NewGuid().ToString('N').Substring(0, 8)) + ']' }
foreach ($q in $QUERIES) {
    $queryText = [System.Text.Encoding]::UTF8.GetString([System.Convert]::FromBase64String($q.QueryB64))
    if ($UniqueQuerySuffix) { $queryText = $queryText + $suffixToken }
    Write-Host ('[RUN] ' + $q.Key + ' - ' + $q.Label) -ForegroundColor Cyan
    $queryRuns = @()
    for ($i = 1; $i -le $Runs; $i++) {
        $r = $null
        for ($try = 1; $try -le 3; $try++) {
            $r = Measure-SseRequest -Token $token -UserId $userId -MemberId $memberId -Query $queryText -ModelCfg $modelCfg
            if ($r.Ok) { break }
            Start-Sleep -Seconds 5
        }
        $queryRuns += $r
        Write-Host ('  run ' + $i + ': ok=' + $r.Ok + ' http=' + $r.Http + ' first_byte=' + $r.FirstByteMs + 'ms first_content=' + $r.FirstContentMs + 'ms done=' + $r.DoneMs + 'ms events=' + $r.Events) -ForegroundColor $(if ($r.Ok) { 'Gray' } else { 'Red' })
        Start-Sleep -Milliseconds 300
    }
    $firstByteStats    = Get-Stats -Values @($queryRuns | ForEach-Object { [double]$_.FirstByteMs })
    $firstStepStats    = Get-Stats -Values @($queryRuns | ForEach-Object { [double]$_.FirstStepMs })
    $firstContentStats = Get-Stats -Values @($queryRuns | ForEach-Object { [double]$_.FirstContentMs })
    $doneStats         = Get-Stats -Values @($queryRuns | ForEach-Object { [double]$_.DoneMs })
    $eventsAvg = 0
    $okRuns = @($queryRuns | Where-Object { $_.Ok })
    if ($okRuns.Count -gt 0) {
        $sum = 0; foreach ($x in $okRuns) { $sum += [int]$x.Events }
        $eventsAvg = [int][Math]::Round($sum / $okRuns.Count)
    }
    $queryType = ''
    foreach ($x in $queryRuns) { if (-not [string]::IsNullOrEmpty($x.QueryType)) { $queryType = $x.QueryType } }
    $queryResults += [pscustomobject]@{
        Key = $q.Key; Label = $q.Label; QueryType = $queryType; Runs = $queryRuns
        Stats = [pscustomobject]@{
            FirstByte    = $firstByteStats
            FirstStep    = $firstStepStats
            FirstContent = $firstContentStats
            Done         = $doneStats
            Events       = $eventsAvg
        }
    }
}

# overall stats across all runs of all classes
$allFirstByte = @(); $allFirstStep = @(); $allFirstContent = @(); $allDone = @()
foreach ($q in $queryResults) {
    foreach ($r in $q.Runs) {
        if (-not $r.Ok) { continue }
        if ($r.FirstByteMs -ge 0)    { $allFirstByte += [double]$r.FirstByteMs }
        if ($r.FirstStepMs -ge 0)    { $allFirstStep += [double]$r.FirstStepMs }
        if ($r.FirstContentMs -ge 0) { $allFirstContent += [double]$r.FirstContentMs }
        if ($r.DoneMs -ge 0)         { $allDone += [double]$r.DoneMs }
    }
}
$overall = [pscustomobject]@{
    FirstByte    = Get-Stats -Values $allFirstByte
    FirstStep    = Get-Stats -Values $allFirstStep
    FirstContent = Get-Stats -Values $allFirstContent
    Done         = Get-Stats -Values $allDone
}

$mode = 'measure'
if ($Baseline) { $mode = 'baseline' } elseif ($Compare) { $mode = 'compare' }
Write-PerfReport -Items $queryResults -Overall $overall -Environment $environment -Mode $mode -BaselineData $baselineData -MdPath $ReportMd -JsonPath $ReportJson

if ($Baseline) {
    $baselineJson = [ordered]@{
        generated_at = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz')
        mode         = 'baseline'
        environment  = $environment
        queries      = @($queryResults | ForEach-Object {
            $q = $_
            [ordered]@{
                key = $q.Key; label = $q.Label; query_type = $q.QueryType
                runs = @($q.Runs | ForEach-Object {
                    [ordered]@{ ok = $_.Ok; http = $_.Http; first_byte_ms = $_.FirstByteMs; first_step_ms = $_.FirstStepMs; first_content_ms = $_.FirstContentMs; done_ms = $_.DoneMs; events = $_.Events; query_type = $_.QueryType }
                })
                stats = [ordered]@{ first_byte = $q.Stats.FirstByte; first_step = $q.Stats.FirstStep; first_content = $q.Stats.FirstContent; done = $q.Stats.Done; events = $q.Stats.Events }
            }
        })
        overall = [ordered]@{
            first_byte = $overall.FirstByte; first_step = $overall.FirstStep; first_content = $overall.FirstContent; done = $overall.Done
        }
    }
    $baselineText = $baselineJson | ConvertTo-Json -Depth 8
    [System.IO.File]::WriteAllLines($BaselinePath, (@($baselineText)), (New-Object System.Text.UTF8Encoding($false)))
    Write-Host ('[INFO] baseline saved: ' + $BaselinePath) -ForegroundColor Green
}

# summary + report table
Write-Host ''
Write-Host 'Overall (all queries):'
foreach ($metric in @('FirstByte', 'FirstStep', 'FirstContent', 'Done')) {
    $m = $overall.$metric
    Write-Host ('  ' + $metric + ': p50=' + $m.P50 + 'ms p95=' + $m.P95 + 'ms mean=' + $m.Mean + 'ms')
}
$failed = 0
foreach ($q in $queryResults) { foreach ($r in $q.Runs) { if (-not $r.Ok) { $failed = $failed + 1 } } }
Write-Host ('Failed runs: ' + $failed)
Write-Host ('Report: ' + $ReportMd)
Write-Host ('Report: ' + $ReportJson)
if ($Baseline) { Write-Host ('Baseline: ' + $BaselinePath) }

if ($failed -gt 0) {
    Write-Host 'Perf benchmark: FAIL' -ForegroundColor Red
    exit 1
}
Write-Host 'Perf benchmark: PASS' -ForegroundColor Green
exit 0

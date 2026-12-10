# ============================================================================
#  perf-check.ps1 - lightweight performance gate + key enhancement metrics
#
#  Gate (exit 1 on failure):
#    * demo login
#    * one simple streaming query: first content token < MaxFirstTokenMs (10s)
#      and done < MaxDoneMs (60s)
#
#  Key metrics printed (and written to docs\perf-check-last.json):
#    * intent: container-side rule-router hit latency (target < 50ms)
#    * retrieval: same query twice -> first vs second (cache hit) timing
#    * tongue dataset stats: first vs second call (stats cache)
#    * harvest stats: first vs second call (stats cache)
#
#  Optional CI hook (do not modify main ci flow):
#    powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\perf-check.ps1
#
#  Windows PowerShell 5.1 / ASCII source / raw-byte UTF-8 decoding.
# ============================================================================

[CmdletBinding()]
param(
    [string]$ApiBase   = 'http://localhost:7640',
    [string]$DemoUser  = 'records_demo@example.com',
    [string]$DemoPass  = 'Demo123456',
    [string]$AdminUser = 'admin@qq.com',
    [string]$AdminPass = 'admin@qq.com',
    [int]$MaxFirstTokenMs = 10000,
    [int]$MaxDoneMs       = 60000,
    [int]$TimeoutSec = 180,
    [int]$StableSeconds = 90,
    [switch]$SkipWaitStable,
    [string]$ReportJson = ''
)

$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Net.Http -ErrorAction SilentlyContinue
$script:Root = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrEmpty($ReportJson)) { $ReportJson = Join-Path $script:Root 'docs\perf-check-last.json' }
$script:Checks = @()
$script:Metrics = [ordered]@{}

function Add-Check {
    param([string]$Name, [string]$Status, [string]$Detail)
    $script:Checks += [pscustomobject]@{ Name = $Name; Status = $Status; Detail = $Detail }
    if ($Status -eq 'PASS') { Write-Host ('[PASS] ' + $Name + ' - ' + $Detail) -ForegroundColor Green }
    elseif ($Status -eq 'SKIP') { Write-Host ('[SKIP] ' + $Name + ' - ' + $Detail) -ForegroundColor Yellow }
    else { Write-Host ('[FAIL] ' + $Name + ' - ' + $Detail) -ForegroundColor Red }
}

function Invoke-HttpProbe {
    param([string]$Method, [string]$Url, $Headers, [string]$Body)
    $result = [pscustomobject]@{ Ok = $false; Status = 0; Content = ''; Error = ''; HeaderMap = @{} }
    $req = @{ Uri = $Url; Method = $Method; UseBasicParsing = $true; TimeoutSec = $TimeoutSec }
    if ($null -ne $Headers) { $req.Headers = $Headers }
    if (-not [string]::IsNullOrEmpty($Body)) {
        $req.Body = [System.Text.Encoding]::UTF8.GetBytes($Body)
        $req.ContentType = 'application/json; charset=utf-8'
    }
    try {
        $resp = Invoke-WebRequest @req
        $result.Status = [int]$resp.StatusCode
        $hdr = @{}
        try { foreach ($k in $resp.Headers.Keys) { $hdr[[string]$k] = [string]$resp.Headers[$k] } } catch { }
        $result.HeaderMap = $hdr
        $rawBytes = $null
        try {
            $rawStream = $resp.RawContentStream
            if ($null -ne $rawStream) {
                $rawStream.Position = 0
                $ms = New-Object System.IO.MemoryStream
                $rawStream.CopyTo($ms)
                $rawBytes = $ms.ToArray()
                $ms.Dispose()
            }
        } catch { }
        if ($null -ne $rawBytes) { $result.Content = [System.Text.Encoding]::UTF8.GetString($rawBytes) }
        else { $result.Content = [string]$resp.Content }
        $result.Ok = ($result.Status -ge 200 -and $result.Status -lt 300)
    } catch {
        try { if ($_.Exception.Response) { $result.Status = [int]$_.Exception.Response.StatusCode } } catch { }
        if ($result.Status -gt 0) { $result.Error = 'HTTP ' + $result.Status }
        else { $result.Error = 'connection failed or timed out' }
    }
    return $result
}

function ConvertFrom-JsonSafe {
    param([string]$Text)
    try { return ($Text | ConvertFrom-Json) } catch { return $null }
}

function Get-Data {
    param($Probe)
    if (-not $Probe.Ok) { return $null }
    $json = ConvertFrom-JsonSafe $Probe.Content
    if ($null -eq $json) { return $null }
    if ($null -ne $json.Data) { return $json.Data }
    return $json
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
    $deadline = (Get-Date).AddSeconds(900)
    while ((Get-Date) -lt $deadline) {
        $state = 'unknown'; $health = 'none'
        $inspect = & docker inspect -f '{{.State.Status}}|{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' zhongyi-backend 2>$null
        if ($LASTEXITCODE -eq 0) {
            $parts = (($inspect | Out-String).Trim()) -split '\|'
            if ($parts.Length -ge 2) { $state = $parts[0].Trim(); $health = $parts[1].Trim() }
        }
        $uptime = Get-ContainerUptimeSeconds
        if ($state -eq 'running' -and $health -eq 'healthy' -and $uptime -ge $StableSeconds) {
            Write-Host ('[INFO] backend stable: uptime=' + $uptime + 's') -ForegroundColor Cyan
            return
        }
        Start-Sleep -Seconds 10
    }
}

function Measure-SseChat {
    param([string]$Token, [string]$UserId, [string]$MemberId, [string]$Query, $ModelCfg)
    $result = [pscustomobject]@{ Ok = $false; Http = 0; FirstByteMs = -1; FirstContentMs = -1; DoneMs = -1; Events = 0; QueryType = ''; Error = '' }
    $payload = @{
        user_id = $UserId; conversation_id = [guid]::NewGuid().ToString(); member_id = $MemberId
        query = $Query; stream = $true; enable_thinking = $false; model_configuration = $ModelCfg
    } | ConvertTo-Json -Depth 6 -Compress
    $bodyBytes = [System.Text.Encoding]::UTF8.GetBytes($payload)
    $client = New-Object System.Net.Http.HttpClient
    $client.Timeout = [TimeSpan]::FromSeconds($TimeoutSec)
    try {
        $request = New-Object System.Net.Http.HttpRequestMessage -ArgumentList @([System.Net.Http.HttpMethod]::Post, ($ApiBase + '/api/v1/chat/generate'))
        $request.Headers.Authorization = New-Object System.Net.Http.Headers.AuthenticationHeaderValue -ArgumentList @('Bearer', $Token)
        $content = New-Object System.Net.Http.ByteArrayContent -ArgumentList @(, $bodyBytes)
        $content.Headers.ContentType = New-Object System.Net.Http.Headers.MediaTypeHeaderValue -ArgumentList @('application/json')
        $request.Content = $content
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        $response = $client.SendAsync($request, [System.Net.Http.HttpCompletionOption]::ResponseHeadersRead).Result
        $result.Http = [int]$response.StatusCode
        if (-not $response.IsSuccessStatusCode) { $result.Error = 'HTTP ' + $result.Http; return $result }
        $stream = $response.Content.ReadAsStreamAsync().Result
        $buffer = New-Object byte[] 8192
        $acc = New-Object System.Collections.Generic.List[byte]
        $processed = 0
        $seenDone = $false
        $firstContent = $false
        while (-not $seenDone) {
            $read = $stream.Read($buffer, 0, $buffer.Length)
            if ($read -le 0) { break }
            if ($result.FirstByteMs -lt 0) { $result.FirstByteMs = [int]$sw.ElapsedMilliseconds }
            for ($i = 0; $i -lt $read; $i++) { $acc.Add($buffer[$i]) }
            $text = [System.Text.Encoding]::UTF8.GetString($acc.ToArray())
            $lines = $text -split "`n"
            $complete = $lines.Count - 1
            for ($li = $processed; $li -lt $complete; $li++) {
                $line = $lines[$li].Trim()
                if (-not $line.StartsWith('data:')) { continue }
                $pt = $line.Substring(5).Trim()
                if ($pt -eq '[DONE]') { $seenDone = $true; $result.DoneMs = [int]$sw.ElapsedMilliseconds; break }
                $ev = ConvertFrom-JsonSafe $pt
                if ($null -eq $ev) { continue }
                $result.Events = $result.Events + 1
                $etype = ''
                if ($null -ne $ev.type) { $etype = [string]$ev.type }
                if ($etype -eq 'done') { $seenDone = $true; $result.DoneMs = [int]$sw.ElapsedMilliseconds; if ($null -ne $ev.query_type) { $result.QueryType = [string]$ev.query_type }; continue }
                if ($etype -eq 'content' -and -not $firstContent) { $firstContent = $true; $result.FirstContentMs = [int]$sw.ElapsedMilliseconds }
            }
            $processed = $complete
        }
        $sw.Stop()
        if ($result.DoneMs -lt 0) { $result.DoneMs = [int]$sw.ElapsedMilliseconds }
        $result.Ok = ($result.Http -ge 200 -and $result.Http -lt 300)
        $stream.Close()
        return $result
    } catch {
        $result.Error = $_.Exception.Message
        return $result
    } finally {
        $client.Dispose()
    }
}

function Measure-GetTwice {
    param([string]$Url, $Headers)
    $sw1 = [System.Diagnostics.Stopwatch]::StartNew()
    $p1 = Invoke-HttpProbe -Method 'GET' -Url $Url -Headers $Headers
    $sw1.Stop()
    $sw2 = [System.Diagnostics.Stopwatch]::StartNew()
    $p2 = Invoke-HttpProbe -Method 'GET' -Url $Url -Headers $Headers
    $sw2.Stop()
    $cache1 = ''; $cache2 = ''
    foreach ($k in $p1.HeaderMap.Keys) { if ($k -match 'X-Data-Cache') { $cache1 = [string]$p1.HeaderMap[$k] } }
    foreach ($k in $p2.HeaderMap.Keys) { if ($k -match 'X-Data-Cache') { $cache2 = [string]$p2.HeaderMap[$k] } }
    return [pscustomobject]@{ Ok = $p1.Ok -and $p2.Ok; FirstMs = [int]$sw1.ElapsedMilliseconds; SecondMs = [int]$sw2.ElapsedMilliseconds; Cache1 = $cache1; Cache2 = $cache2; Status = $p1.Status }
}

# ---------------------------------------------------------------------------
# main
# ---------------------------------------------------------------------------
Write-Host '============================================================'
Write-Host ' lightweight performance check (PS5.1, ASCII)'
Write-Host (' api: ' + $ApiBase)
Write-Host '============================================================'
if (-not $SkipWaitStable) { Wait-BackendStable }

# login + member
$loginProbe = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + '/api/v1/users/login') -Body ((@{ email = $DemoUser; password = $DemoPass } | ConvertTo-Json -Compress))
$token = ''; $userId = ''
if ($loginProbe.Ok) {
    $lj = ConvertFrom-JsonSafe $loginProbe.Content
    if ($null -ne $lj.Data) { if ($lj.Data.access_token) { $token = [string]$lj.Data.access_token }; if ($lj.Data.user_id) { $userId = [string]$lj.Data.user_id } }
}
if ([string]::IsNullOrEmpty($token)) {
    Add-Check 'perf gate' 'FAIL' ('demo login failed: HTTP ' + $loginProbe.Status)
    Write-Host 'Perf check: FAIL' -ForegroundColor Red
    exit 1
}
$authHeaders = @{ Authorization = ('Bearer ' + $token) }
$families = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/records/families') -Headers $authHeaders
$memberId = ''
$fj = ConvertFrom-JsonSafe $families.Content
if ($null -ne $fj.Data -and $null -ne $fj.Data.default_member_id) { $memberId = [string]$fj.Data.default_member_id }

# model configuration
$modelCfg = $null
$modelLabel = ''
$prov = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/providers_with_models') -Headers $authHeaders
$pj = ConvertFrom-JsonSafe $prov.Content
if ($null -ne $pj.Data) {
    foreach ($p in @($pj.Data)) {
        foreach ($m in @($p.models)) {
            if ([string]$m.model_name -eq 'deepseek-v4-flash' -or [string]$m.label -match 'DeepSeek V4 Flash') {
                $modelCfg = @{ provider_id = [string]$p.id; model_id = [string]$m.id; model_name = [string]$m.model_name; temperature = 0.5; max_tokens = 600 }
                $modelLabel = [string]$m.label
                break
            }
        }
        if ($null -ne $modelCfg) { break }
    }
}
if ($null -eq $modelCfg) {
    $modelCfg = @{ provider_id = 'b0000001-0000-4000-8000-000000000001'; model_id = '43020a02-549c-42df-9152-84d8797149f4'; model_name = 'deepseek-v4-flash'; temperature = 0.5; max_tokens = 600 }
    $modelLabel = 'DeepSeek V4 Flash (fallback)'
}
$script:Metrics['model'] = $modelLabel

# ---- gate: simple streaming query ----
$simple = 'hello'
if ($env:PERFCHECK_QUERY) { $simple = $env:PERFCHECK_QUERY }
$gate = Measure-SseChat -Token $token -UserId $userId -MemberId $memberId -Query $simple -ModelCfg $modelCfg
$gateOk = ($gate.Ok -and $gate.FirstContentMs -ge 0 -and $gate.FirstContentMs -lt $MaxFirstTokenMs -and $gate.DoneMs -ge 0 -and $gate.DoneMs -lt $MaxDoneMs)
if ($gateOk) {
    Add-Check 'perf gate (first token <10s, done <60s)' 'PASS' ('first_content=' + $gate.FirstContentMs + 'ms done=' + $gate.DoneMs + 'ms events=' + $gate.Events)
} else {
    Add-Check 'perf gate (first token <10s, done <60s)' 'FAIL' ('http=' + $gate.Http + ' first_content=' + $gate.FirstContentMs + 'ms done=' + $gate.DoneMs + 'ms ' + $gate.Error)
}
$script:Metrics['gate'] = [ordered]@{ first_content_ms = $gate.FirstContentMs; done_ms = $gate.DoneMs; events = $gate.Events; query_type = $gate.QueryType }

# ---- intent rule latency (container-side) ----
$intentScript = @'
import time, json, base64
from app.src.agent.intent_recognition.router.rule_router import get_rule_router
f = get_rule_router().route
qs = [base64.b64decode(x).decode() for x in ["5oSf5YaS5LqG5oCO5LmI5Yqe", "5aSx55yg5oCO5LmI6LCD55CG", "5LiK54Gr5oCO5LmI5Yqe", "5LmP5Yqb5oCO5LmI6LCD55CG", "5YW755Sf5pyJ5LuA5LmI5bu66K6u"]]
out = []
for q in qs:
    t0 = time.perf_counter()
    f(q)
    out.append(round((time.perf_counter() - t0) * 1000, 2))
print(json.dumps(out))
'@
$intentOut = $intentScript | & docker exec -i zhongyi-backend /app/.venv/bin/python 2>&1
$intentText = ([string]($intentOut | Out-String)).Trim()
$intentMs = -1.0
$vals = @()
$parsedIntent = ConvertFrom-JsonSafe $intentText
if ($null -ne $parsedIntent -and $parsedIntent -is [System.Array]) {
    foreach ($v in $parsedIntent) { $vals += [double]$v }
}
if ($vals.Count -eq 0) {
    foreach ($mm in [regex]::Matches($intentText, '"ms":\s*([0-9.]+)')) { $vals += [double]$mm.Groups[1].Value }
}
if ($vals.Count -gt 0) { $intentMs = [Math]::Round(($vals | Measure-Object -Average).Average, 2) }
if ($intentMs -ge 0) {
    if ($intentMs -lt 50) { Add-Check 'intent rule latency' 'PASS' ('avg=' + $intentMs + 'ms over 5 queries (<50ms)') }
    else { Add-Check 'intent rule latency' 'FAIL' ('avg=' + $intentMs + 'ms (>=50ms)') }
} else {
    Add-Check 'intent rule latency' 'SKIP' ('container rule-router measurement unavailable: ' + $intentText.Substring(0, [Math]::Min(160, $intentText.Length)))
}
$script:Metrics['intent_ms'] = $intentMs

# ---- retrieval second-hit (same query twice) ----
$retrievalQuery = 'wo zui jin shi mian zen me ban'
$r1 = Measure-SseChat -Token $token -UserId $userId -MemberId $memberId -Query $retrievalQuery -ModelCfg $modelCfg
$r2 = Measure-SseChat -Token $token -UserId $userId -MemberId $memberId -Query $retrievalQuery -ModelCfg $modelCfg
if ($r1.Ok -and $r2.Ok) {
    $speed = 0.0
    if ($r1.DoneMs -gt 0) { $speed = [Math]::Round(($r1.DoneMs - $r2.DoneMs) / $r1.DoneMs * 100.0, 1) }
    Add-Check 'retrieval second-hit' 'PASS' ('first_done=' + $r1.DoneMs + 'ms second_done=' + $r2.DoneMs + 'ms change=' + $speed + '%')
    $script:Metrics['retrieval'] = [ordered]@{ first_done_ms = $r1.DoneMs; second_done_ms = $r2.DoneMs; change_pct = $speed }
} else {
    Add-Check 'retrieval second-hit' 'SKIP' 'retrieval timing unavailable (chat request failed)'
    $script:Metrics['retrieval'] = [ordered]@{ first_done_ms = $r1.DoneMs; second_done_ms = $r2.DoneMs }
}

# ---- tongue stats cache ----
$tongue = Measure-GetTwice -Url ($ApiBase + '/api/v1/tongue/datasets/stats') -Headers $null
if ($tongue.Ok) {
    Add-Check 'tongue stats cache' 'PASS' ('first=' + $tongue.FirstMs + 'ms second=' + $tongue.SecondMs + 'ms cache=' + $tongue.Cache1 + '/' + $tongue.Cache2)
    $script:Metrics['tongue_stats'] = [ordered]@{ first_ms = $tongue.FirstMs; second_ms = $tongue.SecondMs; cache = ($tongue.Cache1 + '/' + $tongue.Cache2) }
} else {
    Add-Check 'tongue stats cache' 'SKIP' ('HTTP ' + $tongue.Status + ' (stats endpoint unavailable)')
}

# ---- harvest stats cache ----
$adminLogin = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + '/api/v1/admin/login') -Body ((@{ username = $AdminUser; password = $AdminPass } | ConvertTo-Json -Compress))
$adminToken = ''
if ($adminLogin.Ok) {
    $aj = ConvertFrom-JsonSafe $adminLogin.Content
    if ($null -ne $aj.Data -and $null -ne $aj.Data.access_token) { $adminToken = [string]$aj.Data.access_token }
}
if (-not [string]::IsNullOrEmpty($adminToken)) {
    $harvest = Measure-GetTwice -Url ($ApiBase + '/api/v1/admin/knowledge-harvest/stats') -Headers @{ Authorization = ('Bearer ' + $adminToken) }
    if ($harvest.Ok) {
        Add-Check 'harvest stats cache' 'PASS' ('first=' + $harvest.FirstMs + 'ms second=' + $harvest.SecondMs + 'ms cache=' + $harvest.Cache1 + '/' + $harvest.Cache2)
        $script:Metrics['harvest_stats'] = [ordered]@{ first_ms = $harvest.FirstMs; second_ms = $harvest.SecondMs; cache = ($harvest.Cache1 + '/' + $harvest.Cache2) }
    } else {
        Add-Check 'harvest stats cache' 'SKIP' ('HTTP ' + $harvest.Status)
    }
} else {
    Add-Check 'harvest stats cache' 'SKIP' 'no admin token'
}

# ---- summary ----
$passed = 0; $failed = 0; $skipped = 0
foreach ($c in $script:Checks) { if ($c.Status -eq 'PASS') { $passed++ } elseif ($c.Status -eq 'SKIP') { $skipped++ } else { $failed++ } }
$overall = $(if ($failed -eq 0) { 'PASS' } else { 'FAIL' })

$summary = [ordered]@{
    generated_at = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz')
    api_base = $ApiBase
    model = $modelLabel
    checks = @($script:Checks)
    metrics = $script:Metrics
    passed = $passed; failed = $failed; skipped = $skipped; overall = $overall
}
$jsonDir = Split-Path -Parent $ReportJson
if (-not (Test-Path $jsonDir)) { New-Item -ItemType Directory -Path $jsonDir -Force | Out-Null }
[System.IO.File]::WriteAllText($ReportJson, ($summary | ConvertTo-Json -Depth 8), (New-Object System.Text.UTF8Encoding($false)))

Write-Host ''
Write-Host ('Checks: ' + $passed + ' passed, ' + $failed + ' failed, ' + $skipped + ' skipped')
Write-Host ('Metrics: ' + (($script:Metrics | ConvertTo-Json -Depth 5 -Compress)))
Write-Host ('Report: ' + $ReportJson)
if ($failed -eq 0) {
    Write-Host 'Perf check: PASS' -ForegroundColor Green
    exit 0
} else {
    Write-Host 'Perf check: FAIL' -ForegroundColor Red
    exit 1
}

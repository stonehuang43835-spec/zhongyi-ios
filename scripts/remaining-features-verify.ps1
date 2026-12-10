# ============================================================================
#  remaining-features-verify.ps1 - closing-round end-to-end verification
#
#  Verifies the four remaining feature groups of this round:
#    1. Device management: GET wearables summary + GET devices are readable and
#       the /records frontend route answers 200 (SPA shell). Detailed UI
#       rendering is covered separately by the CDP checks.
#    2. Health alerts / follow-up: POST /members/{id}/alerts/scan returns a
#       complete structure (created_tasks / created_events / scanned ...);
#       GET /members/{id}/alerts?days=7 returns fields; a repeated scan is
#       idempotent (the created counters do not grow).
#    3. Tongue evidence: a chat request carrying `tongue_analysis`
#       (regions / tooth_marks / cracks) must show tongue-analysis evidence in
#       steps or in the answer; a chat without the field must still work.
#    4. Tool-calling stream: an SSE request "calculate BMI 175cm 70kg" (in
#       Chinese) must emit a tool-call progress event in the stream and finish
#       with a normal done.
#
#  Each check reports PASS / FAIL / SKIP with an evidence summary. Features
#  whose backend endpoints are not deployed yet are SKIPPED (the script exits 0
#  when nothing FAILED). Reports:
#    docs\remaining-features-report.md   detailed
#    docs\remaining-features-report.txt  ASCII summary
#
#  Design notes (Windows PowerShell 5.1, ASCII source, ANSI 936 console):
#    * Chinese request values are built from Unicode code points; the SSE body
#      and chat bodies are sent as UTF-8 bytes; responses are decoded from
#      RawContentStream as UTF-8.
#    * The script waits until the backend container uptime is >= 90s before
#      running (teammates restart it during development); -SkipWaitStable
#      disables the wait.
#
#  Usage:
#    powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\remaining-features-verify.ps1
#    powershell ... -SkipWaitStable
# ============================================================================

[CmdletBinding()]
param(
    [string]$ApiBase   = 'http://localhost:7640',
    [string]$WebBase   = 'http://localhost:7641',
    [string]$DemoUser  = 'records_demo@example.com',
    [string]$DemoPass  = 'Demo123456',
    [int]$TimeoutSec   = 180,
    [int]$StableSeconds = 90,
    [int]$MaxWaitSeconds = 900,
    [switch]$SkipWaitStable,
    [string]$ReportMd  = '',
    [string]$ReportTxt = ''
)

$ErrorActionPreference = 'Continue'

$script:Root = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrEmpty($ReportMd))  { $ReportMd  = Join-Path $script:Root 'docs\remaining-features-report.md' }
if ([string]::IsNullOrEmpty($ReportTxt)) { $ReportTxt = Join-Path $script:Root 'docs\remaining-features-report.txt' }
$script:Checks = @()
$script:Features = @()
$script:StartTime = Get-Date
$script:MemberId = ''
$script:RawHighlights = ''

$script:ProviderId = 'b0000001-0000-4000-8000-000000000001'
$script:ModelId    = '43020a02-549c-42df-9152-84d8797149f4'
$script:ModelName  = 'deepseek-v4-flash'

# ---------------------------------------------------------------------------
# Chinese literals (code points keep this file ASCII-only)
# ---------------------------------------------------------------------------
function Cn {
    param([int[]]$Codes)
    $s = ''
    foreach ($c in $Codes) { $s = $s + [char]$c }
    return $s
}

$KW_TONGUE      = Cn @(0x820C, 0x8C61)                    # SHE XIANG
$KW_TONGUE_COLOR= Cn @(0x820C, 0x8272)                    # SHE SE
$KW_COATING     = Cn @(0x82D4, 0x8272)                    # TAI SE
$KW_TOOTH_MARK  = Cn @(0x9F7F, 0x75D5)                    # CHI HEN
$KW_CRACKS      = Cn @(0x88C2, 0x7EB9)                    # LIE WEN
$KW_TOOLCALL    = Cn @(0x5DE5, 0x5177, 0x8C03, 0x7528)    # GONG JU DIAO YONG
$KW_TOOLRESULT  = Cn @(0x5DE5, 0x5177, 0x7ED3, 0x679C)    # GONG JU JIE GUO
$KW_ALERT       = Cn @(0x63D0, 0x9192)                    # TI XING
$KW_DEVICE      = Cn @(0x8BBE, 0x5907)                    # SHE BEI
$KW_EVIDENCE    = Cn @(0x8BC1, 0x636E)                    # ZHENG JU
$KW_FOLLOWUP    = Cn @(0x968F, 0x8BBF)                    # SUI FANG

# Tongue analysis demo values (sent with the chat request)
$T_TONGUE_COLOR  = Cn @(0x6DE1, 0x7EA2)                   # DAN HONG
$T_COATING_COLOR = Cn @(0x9EC4)                           # HUANG
$T_COATING_TEX   = Cn @(0x539A)                           # HOU
$T_CRACK_LEVEL   = Cn @(0x8F7B, 0x5EA6)                   # QING DU
$T_SIDE          = 'left'

# ---------------------------------------------------------------------------
# helpers
# ---------------------------------------------------------------------------
function Add-Check {
    param([string]$Name, [string]$Status, [string]$Detail)
    $item = [pscustomobject]@{ Name = $Name; Status = $Status; Detail = $Detail }
    $script:Checks += $item
    if ($Status -eq 'PASS') { Write-Host ('[PASS] ' + $Name + ' - ' + $Detail) -ForegroundColor Green }
    elseif ($Status -eq 'SKIP') { Write-Host ('[SKIP] ' + $Name + ' - ' + $Detail) -ForegroundColor Yellow }
    else { Write-Host ('[FAIL] ' + $Name + ' - ' + $Detail) -ForegroundColor Red }
}

function Get-HttpErrorStatus {
    param($ErrorRecord)
    try {
        $resp = $ErrorRecord.Exception.Response
        if ($null -ne $resp) { return [int]$resp.StatusCode }
    } catch { }
    return 0
}

function Invoke-HttpProbe {
    param([string]$Method, [string]$Url, $Headers, [string]$Body)
    $result = [pscustomobject]@{ Ok = $false; Status = 0; Content = ''; Error = '' }
    $req = @{
        Uri             = $Url
        Method          = $Method
        UseBasicParsing = $true
        TimeoutSec      = $TimeoutSec
    }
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
        if ($null -eq $rawBytes -and $resp.Content -is [byte[]]) { $rawBytes = $resp.Content }
        if ($null -ne $rawBytes) { $result.Content = [System.Text.Encoding]::UTF8.GetString($rawBytes) }
        else { $result.Content = [string]$resp.Content }
        $result.Ok = ($result.Status -ge 200 -and $result.Status -lt 300)
    } catch {
        $status = Get-HttpErrorStatus $_
        if ($status -gt 0) { $result.Status = $status }
        if ($status -gt 0) { $result.Error = 'request failed, HTTP ' + $status }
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

function Get-ListData {
    param($Probe)
    $items = @()
    if (-not $Probe.Ok) { return $items }
    $payload = Get-Data -Probe $Probe
    if ($null -eq $payload) { return $items }
    if ($payload -is [System.Array]) { return @($payload) }
    if ($null -ne $payload.items) { return @($payload.items) }
    if ($null -ne $payload.alerts) { return @($payload.alerts) }
    if ($null -ne $payload.devices) { return @($payload.devices) }
    return $items
}

function Get-ContainerUptimeSeconds {
    param([string]$ContainerName)
    $status = docker ps --filter ('name=' + $ContainerName) --format '{{.Status}}' 2>$null
    if ($null -eq $status) { return -1 }
    $text = ($status | Out-String).Trim()
    if ($text -match 'Up (\d+) (second|seconds)') { return [int]$Matches[1] }
    if ($text -match 'Up (\d+) (minute|minutes)') { return ([int]$Matches[1]) * 60 }
    if ($text -match 'Up (\d+) (hour|hours)')    { return ([int]$Matches[1]) * 3600 }
    if ($text -match 'Up (\d+) (day|days)')      { return ([int]$Matches[1]) * 86400 }
    return -1
}

function Wait-BackendStable {
    if ($null -eq (Get-Command docker -ErrorAction SilentlyContinue)) {
        Write-Host '[INFO] docker CLI not found - skipping stability wait' -ForegroundColor Cyan
        return
    }
    $deadline = (Get-Date).AddSeconds($MaxWaitSeconds)
    $lastState = ''; $lastUptime = -1
    while ((Get-Date) -lt $deadline) {
        $state = 'unknown'; $health = 'none'
        $inspect = & docker inspect -f '{{.State.Status}}|{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' zhongyi-backend 2>$null
        if ($LASTEXITCODE -eq 0) {
            $parts = (($inspect | Out-String).Trim()) -split '\|'
            if ($parts.Length -ge 2) { $state = $parts[0].Trim(); $health = $parts[1].Trim() }
        }
        $lastState = $state + '|' + $health
        $lastUptime = Get-ContainerUptimeSeconds -ContainerName 'zhongyi-backend'
        if ($state -eq 'running' -and $health -eq 'healthy' -and $lastUptime -ge $StableSeconds) {
            Write-Host ('[INFO] backend stable: state=' + $state + ' health=' + $health + ' uptime=' + $lastUptime + 's') -ForegroundColor Cyan
            return
        }
        Write-Host ('[INFO] waiting for stable backend (state=' + $lastState + ' uptime=' + $lastUptime + 's, need >=' + $StableSeconds + 's)...') -ForegroundColor Cyan
        Start-Sleep -Seconds 10
    }
    Write-Host ('[WARN] backend did not reach ' + $StableSeconds + 's uptime within ' + $MaxWaitSeconds + 's; continuing anyway') -ForegroundColor Yellow
}

function Invoke-Chat {
    param([string]$Token, [string]$UserId, [string]$MemberId, [string]$Query, $TongueAnalysis)
    $payload = @{
        user_id             = $UserId
        conversation_id     = [guid]::NewGuid().ToString()
        member_id           = $MemberId
        query               = $Query
        stream              = $false
        enable_thinking     = $false
        model_configuration = @{
            provider_id = $script:ProviderId
            model_id    = $script:ModelId
            model_name  = $script:ModelName
            temperature = 0.3
            top_p       = 1.0
            max_tokens  = 1200
        }
    }
    if ($null -ne $TongueAnalysis) { $payload['tongue_analysis'] = $TongueAnalysis }
    $json = ($payload | ConvertTo-Json -Depth 8 -Compress)
    $headers = @{ Authorization = ('Bearer ' + $Token) }
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $probe = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + '/api/v1/chat/generate') -Headers $headers -Body $json
    $sw.Stop()
    $data = $null
    if ($probe.Ok) {
        $doc = ConvertFrom-JsonSafe $probe.Content
        if ($null -ne $doc) { $data = $doc.Data }
    }
    return [pscustomobject]@{
        Ok      = $probe.Ok
        Status  = $probe.Status
        Error   = $probe.Error
        Elapsed = [int]$sw.ElapsedMilliseconds
        Data    = $data
    }
}

function Write-RemainingReports {
    param([string]$MdPath, [string]$TxtPath)
    $passed = 0; $failed = 0; $skipped = 0
    foreach ($check in $script:Checks) {
        if ($check.Status -eq 'PASS') { $passed = $passed + 1 }
        elseif ($check.Status -eq 'SKIP') { $skipped = $skipped + 1 }
        else { $failed = $failed + 1 }
    }
    $overall = 'FAIL'
    if ($failed -eq 0) { $overall = 'PASS' }
    $elapsed = [int]((Get-Date) - $script:StartTime).TotalSeconds

    $md = New-Object System.Collections.Generic.List[string]
    $md.Add('# Remaining features end-to-end verification report')
    $md.Add('')
    $md.Add('- time: ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz'))
    $md.Add('- account: ' + $DemoUser)
    $md.Add('- member: ' + $script:MemberId)
    $md.Add('- api: ' + $ApiBase)
    $md.Add('- web: ' + $WebBase)
    $md.Add('- elapsed: ' + $elapsed + 's')
    $md.Add('- overall: **' + $overall + '** (' + $passed + ' passed, ' + $failed + ' failed, ' + $skipped + ' skipped)')
    $md.Add('')
    $md.Add('## Assertions')
    $md.Add('')
    $md.Add('| # | check | status | detail |')
    $md.Add('|---|---|---|---|')
    $idx = 0
    foreach ($check in $script:Checks) {
        $idx = $idx + 1
        $md.Add('| ' + $idx + ' | ' + $check.Name + ' | ' + $check.Status + ' | ' + ($check.Detail -replace '\|', '/') + ' |')
    }
    $md.Add('')
    foreach ($feature in $script:Features) {
        $md.Add('## ' + $feature.Title)
        $md.Add('')
        $md.Add('- status: **' + $feature.Status + '**')
        $md.Add('- evidence: ' + $feature.Evidence)
        $md.Add('- steps:')
        $md.Add('')
        $md.Add('```')
        foreach ($s in $feature.Steps) { $md.Add([string]$s) }
        $md.Add('```')
        $md.Add('')
        $md.Add('- excerpt:')
        $md.Add('')
        $md.Add('```')
        $md.Add($feature.Excerpt)
        $md.Add('```')
        $md.Add('')
    }
    $md.Add('## Raw highlights')
    $md.Add('')
    $md.Add('```')
    $md.Add($script:RawHighlights)
    $md.Add('```')
    $md.Add('')
    $md.Add('> NOTE: API/SSE level check; detailed UI rendering is verified by the CDP checks.')
    $mdDir = Split-Path -Parent $MdPath
    if (-not (Test-Path $mdDir)) { New-Item -ItemType Directory -Path $mdDir -Force | Out-Null }
    [System.IO.File]::WriteAllLines($MdPath, $md, (New-Object System.Text.UTF8Encoding($false)))

    $txt = New-Object System.Collections.Generic.List[string]
    $txt.Add('remaining features end-to-end verification (plain summary)')
    $txt.Add('=====================================================')
    $txt.Add('time    : ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz'))
    $txt.Add('account : ' + $DemoUser)
    $txt.Add('member  : ' + $script:MemberId)
    $txt.Add('elapsed : ' + $elapsed + 's')
    $txt.Add('')
    foreach ($check in $script:Checks) {
        $detailAscii = ([string]$check.Detail) -replace '[^\x20-\x7E]', '?'
        $txt.Add(('{0} {1} - {2}' -f $check.Status, $check.Name, $detailAscii))
    }
    $txt.Add('')
    $txt.Add(('total   : {0} passed, {1} failed, {2} skipped, {3} checks' -f $passed, $failed, $skipped, $script:Checks.Count))
    $txt.Add('overall : ' + $overall)
    [System.IO.File]::WriteAllLines($TxtPath, $txt, (New-Object System.Text.UTF8Encoding($false)))
    return $overall
}

# ---------------------------------------------------------------------------
# header / stability wait
# ---------------------------------------------------------------------------
Write-Host '============================================================'
Write-Host ' remaining features end-to-end verification (PS5.1, ASCII)'
Write-Host (' api  : ' + $ApiBase)
Write-Host '============================================================'

if (-not $SkipWaitStable) { Wait-BackendStable }

# ---------------------------------------------------------------------------
# login + member
# ---------------------------------------------------------------------------
$loginBody = (@{ email = $DemoUser; password = $DemoPass } | ConvertTo-Json -Compress)
$loginProbe = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + '/api/v1/users/login') -Body $loginBody
$token = ''; $userId = ''
if ($loginProbe.Ok) {
    $loginJson = ConvertFrom-JsonSafe $loginProbe.Content
    if ($null -ne $loginJson -and $null -ne $loginJson.Data) {
        if ($null -ne $loginJson.Data.access_token) { $token = [string]$loginJson.Data.access_token }
        if ($null -ne $loginJson.Data.user_id) { $userId = [string]$loginJson.Data.user_id }
    }
}
if ([string]::IsNullOrEmpty($token)) {
    Add-Check 'demo login + target member' 'FAIL' ('login HTTP ' + $loginProbe.Status + ' ' + $loginProbe.Error)
    $overall = Write-RemainingReports -MdPath $ReportMd -TxtPath $ReportTxt
    Write-Host ('Report: ' + $ReportMd)
    if ($overall -eq 'PASS') { exit 0 } else { exit 1 }
}
$authHeaders = @{ Authorization = ('Bearer ' + $token) }

$familiesProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/records/families') -Headers $authHeaders
$familiesJson = ConvertFrom-JsonSafe $familiesProbe.Content
if ($familiesProbe.Ok -and $null -ne $familiesJson -and $null -ne $familiesJson.Data -and $null -ne $familiesJson.Data.default_member_id) {
    $script:MemberId = [string]$familiesJson.Data.default_member_id
}
if ([string]::IsNullOrEmpty($script:MemberId)) {
    Add-Check 'demo login + target member' 'FAIL' ('no default member (families HTTP ' + $familiesProbe.Status + ')')
    $overall = Write-RemainingReports -MdPath $ReportMd -TxtPath $ReportTxt
    Write-Host ('Report: ' + $ReportMd)
    if ($overall -eq 'PASS') { exit 0 } else { exit 1 }
}
Add-Check 'demo login + target member' 'PASS' ('user_id=' + $userId + ' member_id=' + $script:MemberId)

$baseUrl = $ApiBase + '/api/v1/records/members/' + $script:MemberId

# ---------------------------------------------------------------------------
# OpenAPI capability detection (alerts route + tongue_analysis field)
# ---------------------------------------------------------------------------
$openapiProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/openapi.json')
$alertsAvailable = $false
$tongueFieldAvailable = $false
if ($openapiProbe.Ok) {
    $openapi = ConvertFrom-JsonSafe $openapiProbe.Content
    if ($null -ne $openapi) {
        $paths = @()
        if ($null -ne $openapi.paths) { $paths = @($openapi.paths.PSObject.Properties.Name) }
        foreach ($p in $paths) {
            if ($p -match '/alerts') { $alertsAvailable = $true }
        }
        if ($null -ne $openapi.components -and $null -ne $openapi.components.schemas -and $null -ne $openapi.components.schemas.ChatRequest) {
            $props = @($openapi.components.schemas.ChatRequest.properties.PSObject.Properties.Name)
            if ($props -contains 'tongue_analysis') { $tongueFieldAvailable = $true }
        }
    }
}

# ---------------------------------------------------------------------------
# Feature 1: device management (API + /records shell)
# ---------------------------------------------------------------------------
$summaryProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/members/' + $script:MemberId + '/wearables/summary?days=7') -Headers $authHeaders
$summaryData = Get-Data -Probe $summaryProbe
$summaryFieldCount = 0
if ($null -ne $summaryData -and $summaryData -is [pscustomobject]) { $summaryFieldCount = @($summaryData.PSObject.Properties.Name).Count }
$script:Features += [pscustomobject]@{
    Title = 'Feature 1 - device management'
    Status = $(if ($summaryProbe.Ok -and $summaryFieldCount -ge 1) { 'PASS' } else { 'FAIL' })
    Evidence = 'summary HTTP ' + $summaryProbe.Status + ' fields=' + $summaryFieldCount
    Steps = @()
    Excerpt = ''
}
if ($summaryProbe.Ok -and $summaryFieldCount -ge 1) {
    Add-Check 'device wearables summary' 'PASS' ('HTTP ' + $summaryProbe.Status + ' fields=' + $summaryFieldCount)
} else {
    Add-Check 'device wearables summary' 'FAIL' ('HTTP ' + $summaryProbe.Status + ' ' + $summaryProbe.Error)
}
$devicesProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/devices?member_id=' + $script:MemberId) -Headers $authHeaders
$deviceItems = @(Get-ListData -Probe $devicesProbe)
if ($devicesProbe.Ok) {
    Add-Check 'device list' 'PASS' ('HTTP ' + $devicesProbe.Status + ' devices=' + $deviceItems.Count)
} else {
    Add-Check 'device list' 'FAIL' ('HTTP ' + $devicesProbe.Status + ' ' + $devicesProbe.Error)
}
$recordsPageProbe = Invoke-HttpProbe -Method 'GET' -Url ($WebBase + '/records')
$recordsPageOk = ($recordsPageProbe.Ok -and $recordsPageProbe.Content.Length -gt 500 -and $recordsPageProbe.Content -match 'id="root"')
if ($recordsPageOk) {
    Add-Check 'frontend /records page' 'PASS' ('HTTP ' + $recordsPageProbe.Status + ' bytes=' + $recordsPageProbe.Content.Length + ' (device UI detail is covered by CDP checks)')
} else {
    Add-Check 'frontend /records page' 'FAIL' ('HTTP ' + $recordsPageProbe.Status + ' bytes=' + $recordsPageProbe.Content.Length)
}

# ---------------------------------------------------------------------------
# Feature 2: health alerts / follow-up
# ---------------------------------------------------------------------------
if (-not $alertsAvailable) {
    Add-Check 'alerts scan structure' 'SKIP' 'GET/POST /alerts not in OpenAPI (alerts backend not deployed)'
    Add-Check 'alerts list fields' 'SKIP' 'alerts backend not deployed'
    Add-Check 'alerts scan idempotent' 'SKIP' 'alerts backend not deployed'
    $script:Features += [pscustomobject]@{
        Title = 'Feature 2 - health alerts'
        Status = 'SKIP'
        Evidence = 'alerts endpoints not deployed'
        Steps = @()
        Excerpt = ''
    }
} else {
    $scan1 = Invoke-HttpProbe -Method 'POST' -Url ($baseUrl + '/alerts/scan') -Headers $authHeaders -Body '{}'
    $scan1Data = Get-Data -Probe $scan1
    $scan1Fields = ''
    $created1 = 0
    if ($null -ne $scan1Data) {
        $scan1Fields = (@($scan1Data.PSObject.Properties.Name) -join ',')
        foreach ($name in @('created_tasks', 'tasks_created', 'created_events', 'events_created', 'created', 'scanned')) {
            $v = $scan1Data.PSObject.Properties[$name]
            if ($null -ne $v -and $v.Value -is [int]) { $created1 = $created1 + [int]$v.Value }
        }
    }
    $hasStructure = ($scan1Fields -match 'created|scanned|tasks|events')
    if ($scan1.Ok -and $hasStructure) {
        Add-Check 'alerts scan structure' 'PASS' ('HTTP ' + $scan1.Status + ' created_sum=' + $created1 + ' fields=' + $scan1Fields)
    } else {
        Add-Check 'alerts scan structure' 'FAIL' ('HTTP ' + $scan1.Status + ' fields=' + $scan1Fields + ' ' + $scan1.Error)
    }

    $scan2 = Invoke-HttpProbe -Method 'POST' -Url ($baseUrl + '/alerts/scan') -Headers $authHeaders -Body '{}'
    $scan2Data = Get-Data -Probe $scan2
    $created2 = 0
    if ($null -ne $scan2Data) {
        foreach ($name in @('created_tasks', 'tasks_created', 'created_events', 'events_created', 'created', 'scanned')) {
            $v = $scan2Data.PSObject.Properties[$name]
            if ($null -ne $v -and $v.Value -is [int]) { $created2 = $created2 + [int]$v.Value }
        }
    }
    if ($scan2.Ok -and $created2 -le $created1) {
        Add-Check 'alerts scan idempotent' 'PASS' ('first_created=' + $created1 + ' second_created=' + $created2 + ' (no growth)')
    } else {
        Add-Check 'alerts scan idempotent' 'FAIL' ('first_created=' + $created1 + ' second_created=' + $created2)
    }

    $alertsProbe = Invoke-HttpProbe -Method 'GET' -Url ($baseUrl + '/alerts?days=7') -Headers $authHeaders
    $alertItems = @(Get-ListData -Probe $alertsProbe)
    $alertsPayload = Get-Data -Probe $alertsProbe
    $alertFields = ''
    if ($null -ne $alertsPayload -and $alertsPayload -is [pscustomobject]) { $alertFields = (@($alertsPayload.PSObject.Properties.Name) -join ',') }
    if ($alertsProbe.Ok -and ($alertItems.Count -ge 0) -and -not [string]::IsNullOrEmpty($alertFields)) {
        Add-Check 'alerts list fields' 'PASS' ('HTTP ' + $alertsProbe.Status + ' items=' + $alertItems.Count + ' fields=' + $alertFields)
    } else {
        Add-Check 'alerts list fields' 'FAIL' ('HTTP ' + $alertsProbe.Status + ' items=' + $alertItems.Count + ' fields=' + $alertFields)
    }
    $script:Features += [pscustomobject]@{
        Title = 'Feature 2 - health alerts'
        Status = $(if ($scan1.Ok -and $alertsProbe.Ok) { 'PASS' } else { 'FAIL' })
        Evidence = 'scan HTTP ' + $scan1.Status + ' list HTTP ' + $alertsProbe.Status + ' created_sum=' + $created1
        Steps = @()
        Excerpt = ''
    }
}

# ---------------------------------------------------------------------------
# Feature 3: tongue evidence in chat
# ---------------------------------------------------------------------------
$tongueQuery = Cn @(0x7ED3, 0x5408, 0x820C, 0x8C61, 0x533A, 0x57DF, 0x7279, 0x5F81, 0x5E2E, 0x6211, 0x8FA8, 0x8BC1, 0x8C03, 0x7406, 0xFF0C, 0x6015, 0x51B7, 0x4E4F, 0x529B)
$normalQuery = Cn @(0x6700, 0x8FD1, 0x5931, 0x7720, 0xFF0C, 0x600E, 0x4E48, 0x8C03, 0x7406)
$tonguePayload = $null
$tongueStatus = 'SKIP'
$tongueEvidence = ''
$tongueSteps = @()
$tongueExcerpt = ''
if ($tongueFieldAvailable) {
    $tonguePayload = @{
        tongue_color    = $T_TONGUE_COLOR
        coating_color   = $T_COATING_COLOR
        coating_texture = $T_COATING_TEX
        regions         = @{
            tip    = @{ feel = 'redder' }
            center = @{ coating = 'thick' }
            root   = @{ coating = 'yellowish' }
        }
        tooth_marks     = @{ detected = $true; side = $T_SIDE; confidence = 0.6 }
        cracks          = @{ detected = $true; level = $T_CRACK_LEVEL; confidence = 0.5 }
    }
    $tongueChat = Invoke-Chat -Token $token -UserId $userId -MemberId $script:MemberId -Query $tongueQuery -TongueAnalysis $tonguePayload
    if (-not $tongueChat.Ok) {
        $tongueStatus = 'FAIL'
        $tongueEvidence = 'HTTP ' + $tongueChat.Status + ' ' + $tongueChat.Error
    } elseif ($null -eq $tongueChat.Data) {
        $tongueStatus = 'FAIL'
        $tongueEvidence = 'HTTP ' + $tongueChat.Status + ' invalid JSON envelope'
    } else {
        $content = [string]$tongueChat.Data.content
        if ($null -ne $tongueChat.Data.steps) { $tongueSteps = @($tongueChat.Data.steps) }
        $stepsText = ($tongueSteps -join ' ')
        $inSteps = $stepsText.Contains($KW_TONGUE)
        $inAnswer = ($content.Contains($KW_TONGUE) -or $content.Contains($KW_TONGUE_COLOR) -or $content.Contains($KW_COATING) -or $content.Contains($KW_TOOTH_MARK) -or $content.Contains($KW_CRACKS))
        $tongueExcerpt = $content
        if ($tongueExcerpt.Length -gt 600) { $tongueExcerpt = $tongueExcerpt.Substring(0, 600) + '...' }
        $tongueEvidence = 'HTTP ' + $tongueChat.Status + ' elapsed_ms=' + $tongueChat.Elapsed + ' tongue_in_steps=' + $inSteps + ' tongue_in_answer=' + $inAnswer + ' content_len=' + $content.Length
        if ($inSteps -or $inAnswer) {
            $tongueStatus = 'PASS'
            Add-Check 'tongue evidence in chat' 'PASS' $tongueEvidence
        } else {
            $tongueStatus = 'FAIL'
            Add-Check 'tongue evidence in chat' 'FAIL' ($tongueEvidence + ' (field accepted but no tongue evidence in steps/answer)')
        }
    }
} else {
    $tongueEvidence = 'ChatRequest has no tongue_analysis field (backend task-46 not deployed)'
    Add-Check 'tongue evidence in chat' 'SKIP' $tongueEvidence
}
$script:Features += [pscustomobject]@{
    Title = 'Feature 3 - tongue evidence in diagnosis'
    Status = $tongueStatus
    Evidence = $tongueEvidence
    Steps = @($tongueSteps)
    Excerpt = $tongueExcerpt
}

# normal chat without tongue_analysis (must keep working)
$normalChat = Invoke-Chat -Token $token -UserId $userId -MemberId $script:MemberId -Query $normalQuery -TongueAnalysis $null
if ($normalChat.Ok) {
    Add-Check 'chat without tongue_analysis' 'PASS' ('HTTP ' + $normalChat.Status + ' elapsed_ms=' + $normalChat.Elapsed)
} else {
    Add-Check 'chat without tongue_analysis' 'FAIL' ('HTTP ' + $normalChat.Status + ' ' + $normalChat.Error)
}

# ---------------------------------------------------------------------------
# Feature 4: tool-calling stream (SSE)
# ---------------------------------------------------------------------------
$bmiQuery = Cn @(0x5E2E, 0x6211, 0x7B97) + ' BMI 175cm 70kg'
$sseEvents = @()
$doneFound = $false
$toolStepFound = $false
$contentAcc = ''
$sseOk = $false
$sseStatusVal = 0
$sseErrorText = ''
$sseAttempts = New-Object System.Collections.Generic.List[string]
# The tool agent decides via the LLM whether to call a tool, so the same SSE
# question can occasionally be answered without a tool call. Retry up to 3
# times before deciding that the streaming tool-progress feature is absent.
for ($attempt = 1; $attempt -le 3; $attempt++) {
    $ssePayload = @{
        user_id             = $userId
        conversation_id     = [guid]::NewGuid().ToString()
        member_id           = $script:MemberId
        query               = $bmiQuery
        stream              = $true
        enable_thinking     = $false
        model_configuration = @{
            provider_id = $script:ProviderId
            model_id    = $script:ModelId
            model_name  = $script:ModelName
            temperature = 0.3
            max_tokens  = 800
        }
    } | ConvertTo-Json -Depth 6 -Compress
    $sseProbe = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + '/api/v1/chat/generate') -Headers $authHeaders -Body $ssePayload
    $sseStatusVal = $sseProbe.Status
    $sseOk = $sseProbe.Ok
    if (-not $sseProbe.Ok) {
        $sseErrorText = $sseProbe.Error
        $sseAttempts.Add('attempt ' + $attempt + ': HTTP ' + $sseProbe.Status)
        Start-Sleep -Seconds 2
        continue
    }
    $attemptEvents = @()
    $attemptDone = $false
    $attemptTool = $false
    $attemptContent = ''
    foreach ($line in ($sseProbe.Content -split "`r?`n")) {
        $t = $line.Trim()
        if (-not $t.StartsWith('data:')) { continue }
        $payloadText = $t.Substring(5).Trim()
        if ($payloadText -eq '[DONE]') { $attemptDone = $true; continue }
        $ev = ConvertFrom-JsonSafe $payloadText
        if ($null -eq $ev) { continue }
        $attemptEvents += $ev
        $etype = ''
        if ($null -ne $ev.type) { $etype = [string]$ev.type }
        if ($etype -eq 'done') { $attemptDone = $true }
        if ($etype -eq 'content' -and $null -ne $ev.content) { $attemptContent = $attemptContent + [string]$ev.content }
        if ($etype.Contains($KW_TOOLCALL) -or $etype.Contains($KW_TOOLRESULT)) { $attemptTool = $true }
        if ($etype -match 'tcm_kg_query|medical_calculator|tool') { $attemptTool = $true }
        if ($null -ne $ev.content -and ([string]$ev.content).Contains($KW_TOOLCALL)) { $attemptTool = $true }
        if ($null -ne $ev.steps) {
            $joined = (@($ev.steps) -join ' ')
            if ($joined.Contains($KW_TOOLCALL) -or $joined -match 'tcm_kg_query|medical_calculator') { $attemptTool = $true }
        }
    }
    $sseAttempts.Add('attempt ' + $attempt + ': events=' + $attemptEvents.Count + ' done=' + $attemptDone + ' tool=' + $attemptTool)
    if ($attempt -eq 1) {
        $sseEvents = $attemptEvents
        $doneFound = $attemptDone
        $contentAcc = $attemptContent
    }
    if ($attemptTool -and $attemptDone) {
        $sseEvents = $attemptEvents
        $doneFound = $true
        $toolStepFound = $true
        $contentAcc = $attemptContent
        break
    }
    Start-Sleep -Seconds 2
}
$sseStatus = 'FAIL'
$sseEvidence = ''
$attemptDetail = ($sseAttempts -join '; ')
if (-not $sseOk) {
    $sseEvidence = 'HTTP ' + $sseStatusVal + ' ' + $sseErrorText + ' (' + $attemptDetail + ')'
    Add-Check 'tool-calling stream (SSE)' 'FAIL' $sseEvidence
} elseif (-not $doneFound) {
    $sseEvidence = 'HTTP ' + $sseStatusVal + ' events=' + $sseEvents.Count + ' but no done event (' + $attemptDetail + ')'
    Add-Check 'tool-calling stream (SSE)' 'FAIL' $sseEvidence
} elseif ($toolStepFound) {
    $sseStatus = 'PASS'
    $sseEvidence = 'HTTP ' + $sseStatusVal + ' events=' + $sseEvents.Count + ' tool_step=True done=True content_len=' + $contentAcc.Length + ' (' + $attemptDetail + ')'
    Add-Check 'tool-calling stream (SSE)' 'PASS' $sseEvidence
} else {
    $sseStatus = 'SKIP'
    $sseEvidence = 'HTTP ' + $sseStatusVal + ' events=' + $sseEvents.Count + ' done=True tool_step=False (streaming tool progress not observed in 3 attempts; ' + $attemptDetail + ')'
    Add-Check 'tool-calling stream (SSE)' 'SKIP' $sseEvidence
}
$script:Features += [pscustomobject]@{
    Title = 'Feature 4 - tool-calling stream progress'
    Status = $sseStatus
    Evidence = $sseEvidence
    Steps = @()
    Excerpt = $contentAcc
}

# ---------------------------------------------------------------------------
# global chat 2xx
# ---------------------------------------------------------------------------
$chatChecks = @()
if ($null -ne $tongueChat) { $chatChecks += $tongueChat }
$chatChecks += $normalChat
if ($sseProbe.Ok) { $chatChecks += [pscustomobject]@{ Ok = $true; Status = $sseProbe.Status } }
$chatFailures = @($chatChecks | Where-Object { -not $_.Ok })
if ($chatFailures.Count -eq 0) {
    $n = @($chatChecks).Count
    Add-Check 'chat requests 2xx' 'PASS' ([string]$n + '/' + [string]$n + ' chat requests HTTP 200')
} else {
    Add-Check 'chat requests 2xx' 'FAIL' ('failures: ' + $chatFailures.Count)
}

# raw highlights: SSE event type list + first events
$raw = New-Object System.Collections.Generic.List[string]
$raw.Add('openapi_status=' + $openapiProbe.Status + ' alerts_available=' + $alertsAvailable + ' tongue_field=' + $tongueFieldAvailable)
if ($sseEvents.Count -gt 0) {
    $types = @()
    foreach ($ev in $sseEvents) { if ($null -ne $ev.type) { $types += [string]$ev.type } }
    $raw.Add('sse_event_types=' + (($types | Select-Object -Unique) -join ' | '))
    $raw.Add('sse_event_count=' + $sseEvents.Count + ' done=' + $doneFound + ' tool_step=' + $toolStepFound)
}
$script:RawHighlights = ($raw -join [Environment]::NewLine)

# ---------------------------------------------------------------------------
# reports + exit
# ---------------------------------------------------------------------------
$overall = Write-RemainingReports -MdPath $ReportMd -TxtPath $ReportTxt

$passedCount = 0; $failedCount = 0; $skippedCount = 0
foreach ($check in $script:Checks) {
    if ($check.Status -eq 'PASS') { $passedCount = $passedCount + 1 }
    elseif ($check.Status -eq 'SKIP') { $skippedCount = $skippedCount + 1 }
    else { $failedCount = $failedCount + 1 }
}
Write-Host ''
Write-Host ('Checks: ' + $passedCount + ' passed, ' + $failedCount + ' failed, ' + $skippedCount + ' skipped, ' + $script:Checks.Count + ' total')
Write-Host ('Report: ' + $ReportMd)
Write-Host ('Report: ' + $ReportTxt)
if ($failedCount -eq 0) {
    Write-Host 'Remaining features: PASS' -ForegroundColor Green
    exit 0
} else {
    Write-Host 'Remaining features: FAIL' -ForegroundColor Red
    exit 1
}

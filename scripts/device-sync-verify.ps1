# ============================================================================
#  device-sync-verify.ps1 - end-to-end verification for wearable/device sync
#
#  Verifies the device-ingestion pipeline (no mobile APP involved) end to end:
#    1. demo patient login + default family member
#    2. create a xiaomi device -> pairing_code -> pair -> one-time ingest token
#    3. simulate a smart band upload: 12 metrics (heart_rate x3, steps x3,
#       sleep x2, blood_pressure x2, spo2 x2) via POST /api/v1/devices/ingest
#       with the X-Device-Token header -> expect inserted=12
#    4. repeat the exact same batch -> expect inserted=0 and skipped>0 (idempotent)
#    5. GET devices / device logs / wearables metrics / summary / daily ->
#       assert the data is queryable and the summary contains the expected types
#    6. import an Apple Health XML fixture via POST /devices/{id}/import
#       (fixture: backend/tests/fixtures/devices/apple_health_sample.xml)
#       -> expect parsed>0 (SKIPPED when the fixture or import API is absent)
#    7. linkage: a device_metric_import timeline event and/or a blood-pressure /
#       weight goal current_value update must be observable
#    8. revoke the device -> a further ingest with the old token must return 401
#
#  Every step reports PASS / FAIL / SKIP with HTTP status and an evidence
#  summary. When the device core API is not deployed yet, the script SKIPs the
#  device checks and still verifies login/member basics.
#
#  Reports:
#    docs\device-sync-report.md    detailed
#    docs\device-sync-report.txt   ASCII summary
#
#  Exit code: 0 when no check FAILED (SKIPs allowed), 1 otherwise.
#
#  Design notes (Windows PowerShell 5.1, ASCII source, ANSI 936 console):
#    * request bodies are sent as UTF-8 bytes; responses are decoded from
#      RawContentStream as UTF-8 (PS5.1 would otherwise mojibake CJK JSON)
#    * the script waits until the backend container uptime is >= 90s before
#      running (teammates restart it during development); -SkipWaitStable
#      disables the wait
#    * a new device is created on every run; the dedupe key includes the device
#      id, so the first upload of each run is expected to insert all 12 rows
#      while the repeated batch is deduplicated
# ============================================================================

[CmdletBinding()]
param(
    [string]$ApiBase   = 'http://localhost:7640',
    [string]$DemoUser  = 'records_demo@example.com',
    [string]$DemoPass  = 'Demo123456',
    [int]$TimeoutSec   = 120,
    [int]$StableSeconds = 90,
    [int]$MaxWaitSeconds = 900,
    [int]$LinkagePollSeconds = 25,
    [switch]$SkipWaitStable,
    [string]$ReportMd  = '',
    [string]$ReportTxt = ''
)

$ErrorActionPreference = 'Continue'

$script:Root = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrEmpty($ReportMd))  { $ReportMd  = Join-Path $script:Root 'docs\device-sync-report.md' }
if ([string]::IsNullOrEmpty($ReportTxt)) { $ReportTxt = Join-Path $script:Root 'docs\device-sync-report.txt' }
$script:Checks = @()
$script:StartTime = Get-Date
$script:MemberId = ''
$script:DataLines = New-Object System.Collections.Generic.List[string]
$script:RawHighlights = ''

function Cn {
    param([int[]]$Codes)
    $s = ''
    foreach ($c in $Codes) { $s = $s + [char]$c }
    return $s
}

$KW_WEARABLE = Cn @(0x53EF, 0x7A7F, 0x6234)     # KE CHUAN DAI (wearable)
$KW_DEVICE   = Cn @(0x8BBE, 0x5907)             # SHE BEI
$KW_IMPORT   = Cn @(0x5BFC, 0x5165)             # DAO RU (import)
$KW_BP       = Cn @(0x8840, 0x538B)             # XUE YA
$KW_WEIGHT   = Cn @(0x4F53, 0x91CD)             # TI ZHONG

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
    $lastState = ''
    $lastUptime = -1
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
    if ($null -ne $payload.logs) { return @($payload.logs) }
    if ($null -ne $payload.metrics) { return @($payload.metrics) }
    if ($null -ne $payload.devices) { return @($payload.devices) }
    if ($null -ne $payload.points) { return @($payload.points) }
    if ($null -ne $payload.series) { return @($payload.series) }
    return $items
}

function Get-JsonField {
    param($Obj, [string]$Name)
    if ($null -eq $Obj) { return $null }
    $prop = $Obj.PSObject.Properties[$Name]
    if ($null -eq $prop) { return $null }
    return $prop.Value
}

function Write-DeviceReports {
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
    $md.Add('# Device / wearable sync verification report')
    $md.Add('')
    $md.Add('- time: ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz'))
    $md.Add('- account: ' + $DemoUser)
    $md.Add('- member: ' + $script:MemberId)
    $md.Add('- api: ' + $ApiBase)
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
    $md.Add('## Data summaries')
    $md.Add('')
    foreach ($line in $script:DataLines) { $md.Add('- ' + $line) }
    $md.Add('')
    $md.Add('## Raw response highlights')
    $md.Add('')
    $md.Add('```json')
    $md.Add($script:RawHighlights)
    $md.Add('```')
    $md.Add('')
    $md.Add('> NOTE: simulated smart-band upload; no mobile APP / cloud OAuth path is exercised.')
    $mdDir = Split-Path -Parent $MdPath
    if (-not (Test-Path $mdDir)) { New-Item -ItemType Directory -Path $mdDir -Force | Out-Null }
    [System.IO.File]::WriteAllLines($MdPath, $md, (New-Object System.Text.UTF8Encoding($false)))

    $txt = New-Object System.Collections.Generic.List[string]
    $txt.Add('device / wearable sync verification (plain summary)')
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
Write-Host ' device / wearable sync verification (PS5.1, ASCII)'
Write-Host (' api  : ' + $ApiBase)
Write-Host (' demo : ' + $DemoUser)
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
    $overall = Write-DeviceReports -MdPath $ReportMd -TxtPath $ReportTxt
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
    $overall = Write-DeviceReports -MdPath $ReportMd -TxtPath $ReportTxt
    Write-Host ('Report: ' + $ReportMd)
    if ($overall -eq 'PASS') { exit 0 } else { exit 1 }
}
Add-Check 'demo login + target member' 'PASS' ('user_id=' + $userId + ' member_id=' + $script:MemberId)

# ---------------------------------------------------------------------------
# device API availability (via OpenAPI, no auth needed)
# ---------------------------------------------------------------------------
$openapiProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/openapi.json')
$deviceApiAvailable = $false
$adapterImportAvailable = $false
if ($openapiProbe.Ok) {
    $openapi = ConvertFrom-JsonSafe $openapiProbe.Content
    $paths = @()
    if ($null -ne $openapi -and $null -ne $openapi.paths) { $paths = @($openapi.paths.PSObject.Properties.Name) }
    if ($paths -contains '/api/v1/devices') { $deviceApiAvailable = $true }
    if ($paths -contains '/api/v1/devices/{device_id}/import') { $adapterImportAvailable = $true }
}
if ($deviceApiAvailable) {
    Add-Check 'device API availability' 'PASS' ('/api/v1/devices present, adapter import=' + $adapterImportAvailable)
} else {
    Add-Check 'device API availability' 'SKIP' ('/api/v1/devices not found in OpenAPI (device core backend not deployed)')
}

$deviceId = ''
$ingestToken = ''
$metricsBody = ''
$firstIngest = $null
$fixturePath = Join-Path $script:Root 'zhongyi-agentic\backend\tests\fixtures\devices\apple_health_sample.xml'

if (-not $deviceApiAvailable) {
    foreach ($name in @(
        'create device (xiaomi)',
        'pair device (ingest token)',
        'band upload 12 metrics (inserted=12)',
        'repeat batch idempotent (inserted=0, skipped>0)',
        'GET devices list',
        'GET device sync logs',
        'GET wearables metrics',
        'GET wearables summary',
        'GET wearables daily series',
        'Apple Health XML import (parsed>0)',
        'linkage device_metric_import / goal update',
        'revoked device ingest -> 401')) {
        Add-Check $name 'SKIP' 'device core backend not deployed'
    }
} else {
    # ---- create device ----
    $createBody = (@{
        member_id    = $script:MemberId
        name         = 'Simulated Mi Band'
        platform     = 'xiaomi'
        device_model = 'Mi Band 9 (sim)'
    } | ConvertTo-Json -Compress)
    $createProbe = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + '/api/v1/devices') -Headers $authHeaders -Body $createBody
    $createData = Get-Data -Probe $createProbe
    $pairingCode = ''
    if ($null -ne $createData) {
        $pairingCode = [string](Get-JsonField $createData 'pairing_code')
        if ([string]::IsNullOrEmpty($pairingCode) -and $null -ne $createData.device) {
            $pairingCode = [string](Get-JsonField $createData.device 'pairing_code')
        }
        if ($null -ne $createData.device_id) { $deviceId = [string]$createData.device_id }
        elseif ($null -ne $createData.device -and $null -ne $createData.device.id) { $deviceId = [string]$createData.device.id }
        elseif ($null -ne $createData.id) { $deviceId = [string]$createData.id }
    }
    $createDetail = 'HTTP ' + $createProbe.Status + ' device_id=' + $deviceId + ' pairing_code=' + $pairingCode
    if ($createProbe.Ok -and -not [string]::IsNullOrEmpty($pairingCode)) {
        Add-Check 'create device (xiaomi)' 'PASS' $createDetail
        $script:DataLines.Add('device created: id=' + $deviceId + ' pairing_code=' + $pairingCode)
    } else {
        Add-Check 'create device (xiaomi)' 'FAIL' ($createDetail + ' ' + $createProbe.Error)
    }

    # ---- pair device ----
    $pairBody = (@{ pairing_code = $pairingCode } | ConvertTo-Json -Compress)
    $pairProbe = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + '/api/v1/devices/pair') -Body $pairBody
    $pairData = Get-Data -Probe $pairProbe
    if ($null -ne $pairData) {
        $ingestToken = [string](Get-JsonField $pairData 'ingest_token')
        if ([string]::IsNullOrEmpty($ingestToken)) { $ingestToken = [string](Get-JsonField $pairData 'token') }
        if ([string]::IsNullOrEmpty($deviceId)) {
            $deviceId = [string](Get-JsonField $pairData 'device_id')
        }
    }
    $pairDetail = 'HTTP ' + $pairProbe.Status + ' device_id=' + $deviceId + ' token_len=' + $ingestToken.Length
    if ($pairProbe.Ok -and -not [string]::IsNullOrEmpty($ingestToken) -and -not [string]::IsNullOrEmpty($deviceId)) {
        Add-Check 'pair device (ingest token)' 'PASS' $pairDetail
        $script:DataLines.Add('device paired: id=' + $deviceId + ' token_len=' + $ingestToken.Length)
    } else {
        Add-Check 'pair device (ingest token)' 'FAIL' ($pairDetail + ' ' + $pairProbe.Error)
    }

    if (-not [string]::IsNullOrEmpty($ingestToken) -and -not [string]::IsNullOrEmpty($deviceId)) {
        # ---- build 12 simulated metrics ----
        # Timestamps are UTC on purpose: the backend container runs with UTC
        # clocks, and the metrics query window is computed from server-now.
        $now = [DateTime]::UtcNow
        $today = $now.Date
        $iso = 'yyyy-MM-ddTHH:mm:ss'
        $m = @()
        $m += [pscustomobject]@{ type = 'heart_rate'; value = 72; unit = 'bpm'; start_at = $now.AddMinutes(-30).ToString($iso) }
        $m += [pscustomobject]@{ type = 'heart_rate'; value = 75; unit = 'bpm'; start_at = $now.AddMinutes(-20).ToString($iso) }
        $m += [pscustomobject]@{ type = 'heart_rate'; value = 70; unit = 'bpm'; start_at = $now.AddMinutes(-10).ToString($iso) }
        $m += [pscustomobject]@{ type = 'steps'; value = 8000; unit = 'steps'; start_at = $today.ToString($iso); end_at = $today.AddHours(20).ToString($iso) }
        $m += [pscustomobject]@{ type = 'steps'; value = 6500; unit = 'steps'; start_at = $today.AddDays(-1).ToString($iso); end_at = $today.AddDays(-1).AddHours(20).ToString($iso) }
        $m += [pscustomobject]@{ type = 'steps'; value = 7200; unit = 'steps'; start_at = $today.AddDays(-2).ToString($iso); end_at = $today.AddDays(-2).AddHours(20).ToString($iso) }
        $m += [pscustomobject]@{ type = 'sleep'; value = 7.2; unit = 'h'; start_at = $today.AddDays(-1).AddHours(23).ToString($iso); end_at = $today.AddHours(6.5).ToString($iso) }
        $m += [pscustomobject]@{ type = 'sleep'; value = 6.5; unit = 'h'; start_at = $today.AddDays(-2).AddHours(23.5).ToString($iso); end_at = $today.AddDays(-1).AddHours(6).ToString($iso) }
        # blood_pressure requires systolic/diastolic fields (or the Chinese
        # "systolic/diastolic" wording), see the backend validation message.
        $m += [pscustomobject]@{ type = 'blood_pressure'; systolic = 135; diastolic = 85; unit = 'mmHg'; start_at = $now.AddMinutes(-15).ToString($iso) }
        $m += [pscustomobject]@{ type = 'blood_pressure'; systolic = 128; diastolic = 82; unit = 'mmHg'; start_at = $now.AddMinutes(-5).ToString($iso) }
        $m += [pscustomobject]@{ type = 'spo2'; value = 98; unit = '%'; start_at = $now.AddMinutes(-40).ToString($iso) }
        $m += [pscustomobject]@{ type = 'spo2'; value = 97; unit = '%'; start_at = $now.AddMinutes(-25).ToString($iso) }
        $metricsBody = (@{ metrics = $m } | ConvertTo-Json -Depth 6 -Compress)

        $deviceHeaders = @{ 'X-Device-Token' = $ingestToken }

        # ---- baseline for the goal-linkage assertion (before ingest/import) ----
        $bpGoalBefore = @{}
        $goalsProbe0 = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/records/members/' + $script:MemberId + '/goals') -Headers $authHeaders
        foreach ($g in @(Get-ListData -Probe $goalsProbe0)) {
            $gtext = ([string]$g.title) + ' ' + ([string]$g.category)
            if ($gtext.ToLower() -match 'bp|blood_pressure|hypertension' -or $gtext.Contains($KW_BP)) {
                $bpGoalBefore[[string]$g.id] = [string]$g.current_value
            }
        }

        # ---- first ingest ----
        $ingest1 = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + '/api/v1/devices/ingest') -Headers $deviceHeaders -Body $metricsBody
        $d1 = Get-Data -Probe $ingest1
        $total1 = -1; $inserted1 = -1; $skipped1 = -1
        if ($null -ne $d1) {
            if ($null -ne $d1.total) { $total1 = [int]$d1.total }
            if ($null -ne $d1.inserted) { $inserted1 = [int]$d1.inserted }
            if ($null -ne $d1.skipped) { $skipped1 = [int]$d1.skipped }
        }
        $firstIngest = $ingest1
        $detail1 = 'HTTP ' + $ingest1.Status + ' total=' + $total1 + ' inserted=' + $inserted1 + ' skipped=' + $skipped1
        if ($ingest1.Ok -and $inserted1 -eq 12) {
            Add-Check 'band upload 12 metrics (inserted=12)' 'PASS' $detail1
            $script:DataLines.Add('first ingest: ' + $detail1)
        } else {
            Add-Check 'band upload 12 metrics (inserted=12)' 'FAIL' ($detail1 + ' ' + $ingest1.Error)
        }

        # ---- duplicate ingest (idempotent) ----
        $ingest2 = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + '/api/v1/devices/ingest') -Headers $deviceHeaders -Body $metricsBody
        $d2 = Get-Data -Probe $ingest2
        $inserted2 = -1; $skipped2 = -1
        if ($null -ne $d2) {
            if ($null -ne $d2.inserted) { $inserted2 = [int]$d2.inserted }
            if ($null -ne $d2.skipped) { $skipped2 = [int]$d2.skipped }
        }
        $detail2 = 'HTTP ' + $ingest2.Status + ' inserted=' + $inserted2 + ' skipped=' + $skipped2
        if ($ingest2.Ok -and $inserted2 -eq 0 -and $skipped2 -gt 0) {
            Add-Check 'repeat batch idempotent (inserted=0, skipped>0)' 'PASS' $detail2
            $script:DataLines.Add('duplicate ingest: ' + $detail2)
        } else {
            Add-Check 'repeat batch idempotent (inserted=0, skipped>0)' 'FAIL' $detail2
        }

        # ---- GET devices ----
        $devicesProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/devices?member_id=' + $script:MemberId) -Headers $authHeaders
        $deviceList = @(Get-ListData -Probe $devicesProbe)
        $foundDevice = $false
        foreach ($dev in $deviceList) { if ([string]$dev.id -eq $deviceId) { $foundDevice = $true } }
        if ($devicesProbe.Ok -and $foundDevice) {
            Add-Check 'GET devices list' 'PASS' ('HTTP ' + $devicesProbe.Status + ' devices=' + $deviceList.Count + ' contains_created=' + $foundDevice)
        } else {
            Add-Check 'GET devices list' 'FAIL' ('HTTP ' + $devicesProbe.Status + ' devices=' + $deviceList.Count + ' contains_created=' + $foundDevice)
        }

        # ---- GET device logs ----
        $logsProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/devices/' + $deviceId + '/logs') -Headers $authHeaders
        $logList = @(Get-ListData -Probe $logsProbe)
        if ($logsProbe.Ok -and $logList.Count -ge 1) {
            Add-Check 'GET device sync logs' 'PASS' ('HTTP ' + $logsProbe.Status + ' logs=' + $logList.Count)
        } else {
            Add-Check 'GET device sync logs' 'FAIL' ('HTTP ' + $logsProbe.Status + ' logs=' + $logList.Count)
        }

        # ---- GET wearables metrics ----
        $metricsProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/members/' + $script:MemberId + '/wearables/metrics?metric_type=heart_rate&limit=50') -Headers $authHeaders
        $metricList = @(Get-ListData -Probe $metricsProbe)
        if ($metricsProbe.Ok -and $metricList.Count -ge 3) {
            Add-Check 'GET wearables metrics' 'PASS' ('HTTP ' + $metricsProbe.Status + ' heart_rate=' + $metricList.Count)
        } else {
            Add-Check 'GET wearables metrics' 'FAIL' ('HTTP ' + $metricsProbe.Status + ' heart_rate=' + $metricList.Count)
        }

        # ---- GET wearables summary ----
        $summaryProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/members/' + $script:MemberId + '/wearables/summary?days=7') -Headers $authHeaders
        $summaryData = Get-Data -Probe $summaryProbe
        $summaryText = ''
        if ($null -ne $summaryData) {
            try { $summaryText = ($summaryData | ConvertTo-Json -Depth 5 -Compress) } catch { $summaryText = '' }
        }
        $hasHr = $summaryText -match 'heart_rate|heartRate'
        $hasSteps = $summaryText -match 'steps'
        $hasSleep = $summaryText -match 'sleep'
        $hasBp = ($summaryText -match 'blood_pressure|bloodPressure') -or $summaryText.Contains($KW_BP)
        $summaryOk = ($summaryProbe.Ok -and $hasHr -and $hasSteps -and $hasSleep -and $hasBp)
        if ($summaryOk) {
            Add-Check 'GET wearables summary' 'PASS' ('HTTP ' + $summaryProbe.Status + ' hr=' + $hasHr + ' steps=' + $hasSteps + ' sleep=' + $hasSleep + ' bp=' + $hasBp)
        } else {
            Add-Check 'GET wearables summary' 'FAIL' ('HTTP ' + $summaryProbe.Status + ' hr=' + $hasHr + ' steps=' + $hasSteps + ' sleep=' + $hasSleep + ' bp=' + $hasBp)
        }

        # ---- GET wearables daily ----
        $dailyProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/members/' + $script:MemberId + '/wearables/daily?metric_type=steps&days=14') -Headers $authHeaders
        $dailyItems = @(Get-ListData -Probe $dailyProbe)
        if ($dailyProbe.Ok -and $dailyItems.Count -ge 1) {
            Add-Check 'GET wearables daily series' 'PASS' ('HTTP ' + $dailyProbe.Status + ' points=' + $dailyItems.Count)
        } else {
            Add-Check 'GET wearables daily series' 'FAIL' ('HTTP ' + $dailyProbe.Status + ' points=' + $dailyItems.Count)
        }

        # ---- Apple Health XML import ----
        if (-not $adapterImportAvailable) {
            Add-Check 'Apple Health XML import (parsed>0)' 'SKIP' 'adapter import API not deployed (/devices/{id}/import missing)'
        } elseif (-not (Test-Path $fixturePath)) {
            Add-Check 'Apple Health XML import (parsed>0)' 'SKIP' ('fixture not found: ' + $fixturePath)
        } else {
            # Apple Health import must run against a device whose platform is
            # apple_health (the import endpoint resolves the adapter from the
            # device platform), so create + pair a dedicated import device.
            $importDeviceId = $deviceId
            $appleCreateBody = (@{
                member_id    = $script:MemberId
                name         = 'Apple Health Import (sim)'
                platform     = 'apple_health'
                device_model = 'Export XML (sim)'
            } | ConvertTo-Json -Compress)
            $appleCreateProbe = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + '/api/v1/devices') -Headers $authHeaders -Body $appleCreateBody
            $appleCreateData = Get-Data -Probe $appleCreateProbe
            $applePairingCode = ''
            if ($null -ne $appleCreateData) { $applePairingCode = [string](Get-JsonField $appleCreateData 'pairing_code') }
            if (-not [string]::IsNullOrEmpty($applePairingCode)) {
                $applePairProbe = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + '/api/v1/devices/pair') -Body ((@{ pairing_code = $applePairingCode } | ConvertTo-Json -Compress))
                $applePairData = Get-Data -Probe $applePairProbe
                if ($null -ne $applePairData -and $null -ne $applePairData.device_id) {
                    $importDeviceId = [string]$applePairData.device_id
                }
            }
            $xmlText = [System.IO.File]::ReadAllText($fixturePath, [System.Text.Encoding]::UTF8)
            $importBody = (@{ content = $xmlText; filename = 'apple_health_sample.xml'; platform = 'apple_health' } | ConvertTo-Json -Compress)
            $importProbe = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + '/api/v1/devices/' + $importDeviceId + '/import') -Headers $authHeaders -Body $importBody
            $importData = Get-Data -Probe $importProbe
            $parsed = -1; $insertedImport = -1; $adapterName = ''
            if ($null -ne $importData) {
                if ($null -ne $importData.parsed) { $parsed = [int]$importData.parsed }
                if ($null -ne $importData.inserted) { $insertedImport = [int]$importData.inserted }
                if ($null -ne $importData.adapter) { $adapterName = [string]$importData.adapter }
            }
            $importDetail = 'HTTP ' + $importProbe.Status + ' parsed=' + $parsed + ' inserted=' + $insertedImport + ' adapter=' + $adapterName
            if ($importProbe.Ok -and $parsed -gt 0) {
                Add-Check 'Apple Health XML import (parsed>0)' 'PASS' $importDetail
                $script:DataLines.Add('apple health import: ' + $importDetail)
            } else {
                Add-Check 'Apple Health XML import (parsed>0)' 'FAIL' ($importDetail + ' ' + $importProbe.Error)
            }
        }

        # ---- linkage: device_metric_import event / goal update ----
        $eventFound = $false
        $goalChanged = $false
        $linkDetail = ''
        $deadline = (Get-Date).AddSeconds($LinkagePollSeconds)
        while ((Get-Date) -lt $deadline) {
            $timelineProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/records/members/' + $script:MemberId + '/timeline?limit=20') -Headers $authHeaders
            $timelineJson = ConvertFrom-JsonSafe $timelineProbe.Content
            if ($null -ne $timelineJson -and $null -ne $timelineJson.Data -and $null -ne $timelineJson.Data.items) {
                foreach ($ev in @($timelineJson.Data.items)) {
                    $evType = ''
                    if ($null -ne $ev.event_type) { $evType = [string]$ev.event_type }
                    $evTitle = ''
                    if ($null -ne $ev.title) { $evTitle = [string]$ev.title }
                    if ($evType -eq 'device_metric_import' -or $evTitle.Contains($KW_WEARABLE) -or $evTitle.Contains($KW_DEVICE)) {
                        $eventFound = $true
                        $linkDetail = 'timeline event_type=' + $evType + ' title=' + $evTitle
                        break
                    }
                }
            }
            if ($bpGoalBefore.Count -gt 0) {
                $goalsProbe1 = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/records/members/' + $script:MemberId + '/goals') -Headers $authHeaders
                foreach ($g in @(Get-ListData -Probe $goalsProbe1)) {
                    $gid = [string]$g.id
                    if ($bpGoalBefore.ContainsKey($gid)) {
                        if ([string]$g.current_value -ne $bpGoalBefore[$gid]) {
                            $goalChanged = $true
                            $linkDetail = 'goal=' + [string]$g.title + ' current ' + $bpGoalBefore[$gid] + ' -> ' + [string]$g.current_value
                            break
                        }
                    }
                }
            }
            if ($eventFound -or $goalChanged) { break }
            Start-Sleep -Seconds 3
        }
        if ($eventFound -or $goalChanged) {
            Add-Check 'linkage device_metric_import / goal update' 'PASS' ($linkDetail + ' (event=' + $eventFound + ' goal=' + $goalChanged + ')')
        } else {
            Add-Check 'linkage device_metric_import / goal update' 'FAIL' ('no device_metric_import timeline event and no bp/weight goal current_value change within ' + $LinkagePollSeconds + 's')
        }

        # ---- revoke then ingest -> 401 ----
        $revokeProbe = Invoke-HttpProbe -Method 'PATCH' -Url ($ApiBase + '/api/v1/devices/' + $deviceId) -Headers $authHeaders -Body '{"status":"revoked"}'
        if (-not $revokeProbe.Ok) {
            $revokeProbe = Invoke-HttpProbe -Method 'PUT' -Url ($ApiBase + '/api/v1/devices/' + $deviceId) -Headers $authHeaders -Body '{"status":"revoked"}'
        }
        if (-not $revokeProbe.Ok) {
            $revokeProbe = Invoke-HttpProbe -Method 'DELETE' -Url ($ApiBase + '/api/v1/devices/' + $deviceId) -Headers $authHeaders
        }
        $revokeDetail = 'HTTP ' + $revokeProbe.Status
        $ingestAfterRevoke = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + '/api/v1/devices/ingest') -Headers $deviceHeaders -Body $metricsBody
        if ($ingestAfterRevoke.Status -eq 401) {
            Add-Check 'revoked device ingest -> 401' 'PASS' ('revoke=' + $revokeDetail + ' ingest_after_revoke=401')
        } else {
            Add-Check 'revoked device ingest -> 401' 'FAIL' ('revoke=' + $revokeDetail + ' ingest_after_revoke=' + $ingestAfterRevoke.Status)
        }
        $script:DataLines.Add('revoke: ' + $revokeDetail + '; ingest_after_revoke=' + $ingestAfterRevoke.Status)
    } else {
        foreach ($name in @(
            'band upload 12 metrics (inserted=12)',
            'repeat batch idempotent (inserted=0, skipped>0)',
            'GET devices list',
            'GET device sync logs',
            'GET wearables metrics',
            'GET wearables summary',
            'GET wearables daily series',
            'Apple Health XML import (parsed>0)',
            'linkage device_metric_import / goal update',
            'revoked device ingest -> 401')) {
            Add-Check $name 'SKIP' 'device pair/ingest token unavailable'
        }
    }
}

# raw highlights
$raw = New-Object System.Collections.Generic.List[string]
$raw.Add('openapi_status=' + $openapiProbe.Status + ' device_api=' + $deviceApiAvailable + ' adapter_import=' + $adapterImportAvailable)
if ($null -ne $firstIngest) {
    if ($firstIngest.Content.Length -gt 800) { $raw.Add('first_ingest: ' + $firstIngest.Content.Substring(0, 800) + '...') }
    else { $raw.Add('first_ingest: ' + $firstIngest.Content) }
}
$script:RawHighlights = ($raw -join [Environment]::NewLine)

# ---------------------------------------------------------------------------
# reports + exit
# ---------------------------------------------------------------------------
$overall = Write-DeviceReports -MdPath $ReportMd -TxtPath $ReportTxt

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
    Write-Host 'Device sync: PASS' -ForegroundColor Green
    exit 0
} else {
    Write-Host 'Device sync: FAIL' -ForegroundColor Red
    exit 1
}

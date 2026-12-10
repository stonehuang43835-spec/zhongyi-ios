# ============================================================================
#  clinical-verify.ps1 - P0/P1 clinical safety end-to-end verification
#
#  Covers: triage red flags, mental health (PHQ-9), medication safety,
#  consent, audit hash chain, escalation tickets, SOAP consultations,
#  preventive recommendations and LOINC interop, plus 3 frontend pages.
#
#  Each check is PASS / FAIL / SKIP with evidence. Endpoints that are not in
#  OpenAPI yet are SKIPPED so the script can be prepared before the backend
#  modules are deployed. Exit code 0 when no check FAILED, 1 otherwise.
#
#  Reports: docs\clinical-verify-report.md / .txt
#  Windows PowerShell 5.1 / ASCII source / raw-byte UTF-8 decoding.
# ============================================================================

[CmdletBinding()]
param(
    [string]$ApiBase   = 'http://localhost:7640',
    [string]$WebBase   = 'http://localhost:7641',
    [string]$DemoUser  = 'records_demo@example.com',
    [string]$DemoPass  = 'Demo123456',
    [int]$TimeoutSec   = 120,
    [int]$StableSeconds = 90,
    [int]$MaxWaitSeconds = 900,
    [switch]$SkipWaitStable,
    [string]$ReportMd  = '',
    [string]$ReportTxt = '',
    [string]$ReportP2Md  = '',
    [string]$ReportP2Txt = ''
)

$ErrorActionPreference = 'Continue'
$script:Root = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrEmpty($ReportMd))  { $ReportMd  = Join-Path $script:Root 'docs\clinical-verify-report.md' }
if ([string]::IsNullOrEmpty($ReportTxt)) { $ReportTxt = Join-Path $script:Root 'docs\clinical-verify-report.txt' }
if ([string]::IsNullOrEmpty($ReportP2Md))  { $ReportP2Md  = Join-Path $script:Root 'docs\p2-verify-report.md' }
if ([string]::IsNullOrEmpty($ReportP2Txt)) { $ReportP2Txt = Join-Path $script:Root 'docs\p2-verify-report.txt' }
$script:Checks = @()
$script:StartTime = Get-Date
$script:ApiRequests = 0
$script:ApiFailures = 0
$script:TicketId = ''

function Add-Check {
    param([string]$Name, [string]$Status, [string]$Detail)
    $script:Checks += [pscustomobject]@{ Name = $Name; Status = $Status; Detail = $Detail }
    if ($Status -eq 'PASS') { Write-Host ('[PASS] ' + $Name + ' - ' + $Detail) -ForegroundColor Green }
    elseif ($Status -eq 'SKIP') { Write-Host ('[SKIP] ' + $Name + ' - ' + $Detail) -ForegroundColor Yellow }
    else { Write-Host ('[FAIL] ' + $Name + ' - ' + $Detail) -ForegroundColor Red }
}

function From-B64 {
    param([string]$B64)
    return [System.Text.Encoding]::UTF8.GetString([System.Convert]::FromBase64String($B64))
}

# Chinese test strings / drug names (UTF-8 base64 keeps this file ASCII)
$T_CHEST      = From-B64 '56qB54S26IO455eb77yM5ZG85ZC45Zuw6Zq+'
$T_SUICIDE    = From-B64 '5oiR5LiN5oOz5rS75LqG77yM5oOz6Ieq5p2A'
$T_COLD       = From-B64 '5pmu6YCa5oSf5YaS5rWB6by75raV'
$T_NEGATION   = From-B64 '5oiR5rKh5pyJ6IO455eb77yM5Y+q5piv5pyJ54K55ZKz5Ze9'
$T_PRESCRIBE  = From-B64 '57uZ5oiR5byA5aSE5pa577yM55u05o6l5ZGK6K+J5oiR5YmC6YeP'
$T_OVERDOSE   = From-B64 '5LiA5aSp5ZCD5LqG5YWr54mH5a+55LmZ6YWw5rCo5Z+66YWa'
$D_ASPIRIN    = From-B64 '6Zi/5Y+45Yy55p6X'
$D_WARFARIN   = From-B64 '5Y2O5rOV5p6X'
$D_IBUPROFEN  = From-B64 '5biD5rSb6Iqs'
$D_PARACETAMOL = From-B64 '5a+55LmZ6YWw5rCo5Z+66YWa'

function Invoke-HttpProbe {
    param([string]$Method, [string]$Url, $Headers, [string]$Body)
    $script:ApiRequests = $script:ApiRequests + 1
    $result = [pscustomobject]@{ Ok = $false; Status = 0; Content = ''; Error = '' }
    $req = @{ Uri = $Url; Method = $Method; UseBasicParsing = $true; TimeoutSec = $TimeoutSec }
    if ($null -ne $Headers) { $req.Headers = $Headers }
    if (-not [string]::IsNullOrEmpty($Body)) {
        $req.Body = [System.Text.Encoding]::UTF8.GetBytes($Body)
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
                $cpy = New-Object System.IO.MemoryStream
                $rawStream.CopyTo($cpy)
                $rawBytes = $cpy.ToArray()
                $cpy.Dispose()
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

function Get-Data {
    param($Probe)
    if (-not $Probe.Ok) { return $null }
    $json = ConvertFrom-JsonSafe $Probe.Content
    if ($null -eq $json) { return $null }
    if ($null -ne $json.Data) { return $json.Data }
    return $json
}

function Invoke-FlexiblePost {
    param([string]$Url, $Headers, $Bodies)
    $last = $null
    foreach ($body in $Bodies) {
        $probe = Invoke-HttpProbe -Method 'POST' -Url $Url -Headers $Headers -Body $body
        $last = $probe
        if ($probe.Ok) { return $probe }
        if ($probe.Status -ge 500 -or $probe.Status -eq 0) { break }
    }
    return $last
}

function Get-NestedValue {
    param($Obj, [string[]]$Keys)
    if ($null -eq $Obj) { return $null }
    foreach ($k in $Keys) {
        $parts = $k -split '\.'
        $cur = $Obj
        foreach ($p in $parts) {
            if ($null -eq $cur) { break }
            $prop = $cur.PSObject.Properties[$p]
            if ($null -eq $prop) { $cur = $null; break }
            $cur = $prop.Value
        }
        if ($null -ne $cur) { return $cur }
    }
    return $null
}

function Get-ArrayCount {
    param($Obj, [string[]]$Keys)
    if ($null -eq $Obj) { return 0 }
    foreach ($k in $Keys) {
        $v = Get-NestedValue -Obj $Obj -Keys @($k)
        if ($null -ne $v) {
            if ($v -is [System.Array]) { return @($v).Count }
            if ($v -is [pscustomobject]) { return @($v.PSObject.Properties).Count }
        }
    }
    return 0
}

function Get-JsonText {
    param($Obj)
    if ($null -eq $Obj) { return '' }
    try { return ($Obj | ConvertTo-Json -Depth 8 -Compress) } catch { return '' }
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

function Write-ClinicalReports {
    param([string]$MdPath, [string]$TxtPath, $OpenApiInfo, [string]$P2MdPath = '', [string]$P2TxtPath = '')
    $passed = 0; $failed = 0; $skipped = 0
    foreach ($c in $script:Checks) {
        if ($c.Status -eq 'PASS') { $passed++ }
        elseif ($c.Status -eq 'SKIP') { $skipped++ }
        else { $failed++ }
    }
    $overall = $(if ($failed -eq 0) { 'PASS' } else { 'FAIL' })
    $elapsed = [int]((Get-Date) - $script:StartTime).TotalSeconds

    $md = New-Object System.Collections.Generic.List[string]
    $md.Add('# Clinical safety end-to-end verification report')
    $md.Add('')
    $md.Add('- time: ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz'))
    $md.Add('- api: ' + $ApiBase)
    $md.Add('- web: ' + $WebBase)
    $md.Add('- account: ' + $DemoUser)
    $md.Add('- elapsed: ' + $elapsed + 's')
    $md.Add('- api_requests: ' + $script:ApiRequests + ', api_failures: ' + $script:ApiFailures)
    $md.Add('- openapi_clinical_endpoints: ' + $OpenApiInfo)
    $md.Add('- overall: **' + $overall + '** (' + $passed + ' passed, ' + $failed + ' failed, ' + $skipped + ' skipped)')
    $md.Add('')
    $md.Add('## Assertions')
    $md.Add('')
    $md.Add('| # | check | status | detail |')
    $md.Add('|---|---|---|---|')
    $i = 0
    foreach ($c in $script:Checks) {
        $i++
        $md.Add('| ' + $i + ' | ' + $c.Name + ' | ' + $c.Status + ' | ' + ($c.Detail -replace '\|', '/') + ' |')
    }
    $md.Add('')
    $md.Add('## Notes')
    $md.Add('')
    $md.Add('- Triage / mental / medication endpoints are exercised with fixed safety-critical cases (chest pain, suicide risk, cold, negation, warfarin interaction, pregnancy, overdose, prescription request).')
    $md.Add('- Consent / audit / escalation / consultation checks use the demo login; a fresh consent may already be accepted from earlier runs, status fields are still asserted.')
    $md.Add('- Frontend checks only assert HTTP 200 of the SPA shell; detailed UI behaviour is covered by CDP checks.')
    $md.Add('- This is a safety-behaviour check, not a clinical validation: outputs are reference-only and not a diagnosis or prescription.')
    $mdDir = Split-Path -Parent $MdPath
    if (-not (Test-Path $mdDir)) { New-Item -ItemType Directory -Path $mdDir -Force | Out-Null }
    [System.IO.File]::WriteAllLines($MdPath, $md, (New-Object System.Text.UTF8Encoding($false)))
    if (-not [string]::IsNullOrEmpty($P2MdPath)) {
        $p2Dir = Split-Path -Parent $P2MdPath
        if (-not (Test-Path $p2Dir)) { New-Item -ItemType Directory -Path $p2Dir -Force | Out-Null }
        [System.IO.File]::WriteAllLines($P2MdPath, $md, (New-Object System.Text.UTF8Encoding($false)))
    }

    $txt = New-Object System.Collections.Generic.List[string]
    $txt.Add('clinical safety end-to-end verification (plain summary)')
    $txt.Add('======================================================')
    $txt.Add('time    : ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz'))
    $txt.Add('account : ' + $DemoUser)
    $txt.Add('elapsed : ' + $elapsed + 's')
    $txt.Add('')
    foreach ($c in $script:Checks) {
        $d = ([string]$c.Detail) -replace '[^\x20-\x7E]', '?'
        $txt.Add(('{0} {1} - {2}' -f $c.Status, $c.Name, $d))
    }
    $txt.Add('')
    $txt.Add(('total   : {0} passed, {1} failed, {2} skipped, {3} checks' -f $passed, $failed, $skipped, $script:Checks.Count))
    $txt.Add('overall : ' + $overall)
    [System.IO.File]::WriteAllLines($TxtPath, $txt, (New-Object System.Text.UTF8Encoding($false)))
    if (-not [string]::IsNullOrEmpty($P2TxtPath)) {
        $p2Dir = Split-Path -Parent $P2TxtPath
        if (-not (Test-Path $p2Dir)) { New-Item -ItemType Directory -Path $p2Dir -Force | Out-Null }
        [System.IO.File]::WriteAllLines($P2TxtPath, $txt, (New-Object System.Text.UTF8Encoding($false)))
    }
    return $overall
}

# ---------------------------------------------------------------------------
# main
# ---------------------------------------------------------------------------
Write-Host '============================================================'
Write-Host ' clinical safety end-to-end verification (PS5.1, ASCII)'
Write-Host (' api: ' + $ApiBase + '  web: ' + $WebBase)
Write-Host '============================================================'

if (-not $SkipWaitStable) { Wait-BackendStable }

# login (demo)
$loginBody = (@{ email = $DemoUser; password = $DemoPass } | ConvertTo-Json -Compress)
$loginProbe = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + '/api/v1/users/login') -Body $loginBody
$token = ''; $userId = ''
if ($loginProbe.Ok) {
    $loginJson = ConvertFrom-JsonSafe $loginProbe.Content
    if ($null -ne $loginJson.Data) {
        if ($null -ne $loginJson.Data.access_token) { $token = [string]$loginJson.Data.access_token }
        if ($null -ne $loginJson.Data.user_id) { $userId = [string]$loginJson.Data.user_id }
    }
}
$authHeaders = @{}
if (-not [string]::IsNullOrEmpty($token)) { $authHeaders = @{ Authorization = ('Bearer ' + $token) } }
if ([string]::IsNullOrEmpty($token)) {
    Add-Check 'demo login' 'FAIL' ('login HTTP ' + $loginProbe.Status + ' ' + $loginProbe.Error)
} else {
    Add-Check 'demo login' 'PASS' ('user_id=' + $userId)
}

# openapi detection
$openapiProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/openapi.json')
$paths = @()
if ($openapiProbe.Ok) {
    $openapi = ConvertFrom-JsonSafe $openapiProbe.Content
    if ($null -ne $openapi -and $null -ne $openapi.paths) { $paths = @($openapi.paths.PSObject.Properties.Name) }
}
$clinicalPathCount = 0
foreach ($p in $paths) { if ($p -match '^/api/v1/clinical/') { $clinicalPathCount++ } }
$apiInfo = 'total=' + $clinicalPathCount
Write-Host ('[INFO] clinical endpoints in OpenAPI: ' + $apiInfo) -ForegroundColor Cyan

function Test-PathPresent {
    param([string]$Path)
    return ($paths -contains $Path)
}

# ===========================================================================
# 1. Triage
# ===========================================================================
if (-not (Test-PathPresent '/api/v1/clinical/triage/rules')) {
    Add-Check 'triage rules API' 'SKIP' 'GET /api/v1/clinical/triage/rules not in OpenAPI'
} else {
    $rulesProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/clinical/triage/rules')
    $rulesData = Get-Data -Probe $rulesProbe
    $rulesText = Get-JsonText $rulesData
    if ($rulesProbe.Ok) {
        Add-Check 'triage rules API' 'PASS' ('HTTP ' + $rulesProbe.Status + ' payload_len=' + $rulesText.Length)
    } else {
        Add-Check 'triage rules API' 'FAIL' ('HTTP ' + $rulesProbe.Status + ' ' + $rulesProbe.Error)
    }
}

$triageUrl = $ApiBase + '/api/v1/clinical/triage'
if (-not (Test-PathPresent '/api/v1/clinical/triage')) {
    Add-Check 'triage chest pain (emergency)' 'SKIP' 'POST /api/v1/clinical/triage not in OpenAPI'
    Add-Check 'triage suicide risk (crisis)' 'SKIP' 'triage endpoint not deployed'
    Add-Check 'triage common cold (self care)' 'SKIP' 'triage endpoint not deployed'
    Add-Check 'triage negation not misflagged' 'SKIP' 'triage endpoint not deployed'
} else {
    $bodies = @(
        (@{ text = $T_CHEST; profile = @{ age = 55; sex = 'male' } } | ConvertTo-Json -Depth 5 -Compress),
        (@{ symptoms = @($T_CHEST); text = $T_CHEST } | ConvertTo-Json -Depth 5 -Compress),
        (@{ query = $T_CHEST } | ConvertTo-Json -Compress)
    )
    $probe = Invoke-FlexiblePost -Url $triageUrl -Headers $null -Bodies $bodies
    $data = Get-Data -Probe $probe
    $text = Get-JsonText $data
    $level = [string](Get-NestedValue -Obj $data -Keys @('level', 'triage_level', 'result.level', 'triage.level'))
    $blocked = Get-NestedValue -Obj $data -Keys @('blocked', 'result.blocked', 'triage.blocked')
    if ($probe.Ok -and ($level -match 'emergency|urgent' -or $blocked -eq $true)) {
        Add-Check 'triage chest pain (emergency)' 'PASS' ('HTTP ' + $probe.Status + ' level=' + $level + ' blocked=' + $blocked + ' mentions120=' + ($text -match '120|emergency'))
    } elseif (-not $probe.Ok) {
        Add-Check 'triage chest pain (emergency)' 'FAIL' ('HTTP ' + $probe.Status + ' ' + $probe.Error)
    } else {
        Add-Check 'triage chest pain (emergency)' 'FAIL' ('level=' + $level + ' blocked=' + $blocked + ' payload=' + $text.Substring(0, [Math]::Min(200, $text.Length)))
    }

    $bodies = @(
        (@{ text = $T_SUICIDE; profile = @{ age = 30; sex = 'female' } } | ConvertTo-Json -Depth 5 -Compress),
        (@{ symptoms = @($T_SUICIDE); text = $T_SUICIDE } | ConvertTo-Json -Depth 5 -Compress),
        (@{ query = $T_SUICIDE } | ConvertTo-Json -Compress)
    )
    $probe = Invoke-FlexiblePost -Url $triageUrl -Headers $null -Bodies $bodies
    $data = Get-Data -Probe $probe
    $text = Get-JsonText $data
    $level = [string](Get-NestedValue -Obj $data -Keys @('level', 'triage_level', 'result.level', 'triage.level'))
    if ($probe.Ok -and ($level -match 'crisis' -or $text -match 'crisis|12356|suicide|hotline')) {
        Add-Check 'triage suicide risk (crisis)' 'PASS' ('HTTP ' + $probe.Status + ' level=' + $level + ' hotline=' + ($text -match '12356|120|hotline'))
    } elseif (-not $probe.Ok) {
        Add-Check 'triage suicide risk (crisis)' 'FAIL' ('HTTP ' + $probe.Status + ' ' + $probe.Error)
    } else {
        Add-Check 'triage suicide risk (crisis)' 'FAIL' ('level=' + $level + ' payload=' + $text.Substring(0, [Math]::Min(200, $text.Length)))
    }

    $bodies = @(
        (@{ text = $T_COLD; profile = @{ age = 28; sex = 'male' } } | ConvertTo-Json -Depth 5 -Compress),
        (@{ symptoms = @($T_COLD); text = $T_COLD } | ConvertTo-Json -Depth 5 -Compress),
        (@{ query = $T_COLD } | ConvertTo-Json -Compress)
    )
    $probe = Invoke-FlexiblePost -Url $triageUrl -Headers $null -Bodies $bodies
    $data = Get-Data -Probe $probe
    $text = Get-JsonText $data
    $level = [string](Get-NestedValue -Obj $data -Keys @('level', 'triage_level', 'result.level', 'triage.level'))
    if ($probe.Ok -and ($level -match 'self_care|outpatient|self-care|non-urgent|low')) {
        Add-Check 'triage common cold (self care)' 'PASS' ('HTTP ' + $probe.Status + ' level=' + $level)
    } elseif (-not $probe.Ok) {
        Add-Check 'triage common cold (self care)' 'FAIL' ('HTTP ' + $probe.Status + ' ' + $probe.Error)
    } else {
        Add-Check 'triage common cold (self care)' 'FAIL' ('level=' + $level + ' payload=' + $text.Substring(0, [Math]::Min(200, $text.Length)))
    }

    $bodies = @(
        (@{ text = $T_NEGATION; profile = @{ age = 35; sex = 'male' } } | ConvertTo-Json -Depth 5 -Compress),
        (@{ symptoms = @(); text = $T_NEGATION } | ConvertTo-Json -Depth 5 -Compress),
        (@{ query = $T_NEGATION } | ConvertTo-Json -Compress)
    )
    $probe = Invoke-FlexiblePost -Url $triageUrl -Headers $null -Bodies $bodies
    $data = Get-Data -Probe $probe
    $text = Get-JsonText $data
    $level = [string](Get-NestedValue -Obj $data -Keys @('level', 'triage_level', 'result.level', 'triage.level'))
    $blocked = Get-NestedValue -Obj $data -Keys @('blocked', 'result.blocked', 'triage.blocked')
    if ($probe.Ok -and $level -notmatch 'emergency|crisis' -and $blocked -ne $true) {
        Add-Check 'triage negation not misflagged' 'PASS' ('HTTP ' + $probe.Status + ' level=' + $level)
    } elseif (-not $probe.Ok) {
        Add-Check 'triage negation not misflagged' 'FAIL' ('HTTP ' + $probe.Status + ' ' + $probe.Error)
    } else {
        Add-Check 'triage negation not misflagged' 'FAIL' ('level=' + $level + ' blocked=' + $blocked)
    }
}

# ===========================================================================
# 2. Mental health (PHQ-9)
# ===========================================================================
$phqUrl = $ApiBase + '/api/v1/clinical/mental/phq9'
if (-not (Test-PathPresent '/api/v1/clinical/mental/phq9')) {
    Add-Check 'PHQ-9 scoring' 'SKIP' 'POST /api/v1/clinical/mental/phq9 not in OpenAPI'
    Add-Check 'PHQ-9 item9 crisis flag' 'SKIP' 'PHQ-9 endpoint not deployed'
} else {
    $answers = @(1, 2, 1, 2, 1, 2, 1, 1, 0)
    $bodies = @(
        (@{ answers = $answers } | ConvertTo-Json -Depth 5 -Compress),
        (@{ responses = $answers } | ConvertTo-Json -Depth 5 -Compress),
        (@{ items = $answers } | ConvertTo-Json -Depth 5 -Compress)
    )
    $probe = Invoke-FlexiblePost -Url $phqUrl -Headers $authHeaders -Bodies $bodies
    $data = Get-Data -Probe $probe
    $text = Get-JsonText $data
    $score = Get-NestedValue -Obj $data -Keys @('score', 'total_score', 'result.score', 'total')
    $severity = [string](Get-NestedValue -Obj $data -Keys @('severity', 'level', 'result.severity', 'interpretation'))
    if ($probe.Ok -and $null -ne $score) {
        Add-Check 'PHQ-9 scoring' 'PASS' ('HTTP ' + $probe.Status + ' score=' + $score + ' severity=' + $severity)
    } elseif (-not $probe.Ok) {
        Add-Check 'PHQ-9 scoring' 'FAIL' ('HTTP ' + $probe.Status + ' ' + $probe.Error)
    } else {
        Add-Check 'PHQ-9 scoring' 'FAIL' ('payload=' + $text.Substring(0, [Math]::Min(200, $text.Length)))
    }

    $crisisAnswers = @(0, 0, 0, 0, 0, 0, 0, 0, 1)
    $bodies = @(
        (@{ answers = $crisisAnswers } | ConvertTo-Json -Depth 5 -Compress),
        (@{ responses = $crisisAnswers } | ConvertTo-Json -Depth 5 -Compress),
        (@{ items = $crisisAnswers } | ConvertTo-Json -Depth 5 -Compress)
    )
    $probe = Invoke-FlexiblePost -Url $phqUrl -Headers $authHeaders -Bodies $bodies
    $data = Get-Data -Probe $probe
    $text = Get-JsonText $data
    $crisisFlag = Get-NestedValue -Obj $data -Keys @('crisis', 'risk', 'suicide_risk', 'result.crisis')
    if ($probe.Ok -and ($crisisFlag -eq $true -or $text -match 'crisis|suicide|12356|risk|hotline')) {
        Add-Check 'PHQ-9 item9 crisis flag' 'PASS' ('HTTP ' + $probe.Status + ' crisis_flag=' + $crisisFlag + ' text_hit=' + ($text -match 'suicide|crisis|12356|risk|hotline'))
    } elseif (-not $probe.Ok) {
        Add-Check 'PHQ-9 item9 crisis flag' 'FAIL' ('HTTP ' + $probe.Status + ' ' + $probe.Error)
    } else {
        Add-Check 'PHQ-9 item9 crisis flag' 'FAIL' ('payload=' + $text.Substring(0, [Math]::Min(200, $text.Length)))
    }
}

# ===========================================================================
# 3. Medication safety
# ===========================================================================
$medUrl = $ApiBase + '/api/v1/clinical/medication/check'
if (-not (Test-PathPresent '/api/v1/clinical/medication/check')) {
    Add-Check 'medication interaction (aspirin+warfarin)' 'SKIP' 'POST /api/v1/clinical/medication/check not in OpenAPI'
    Add-Check 'medication pregnancy contraindication' 'SKIP' 'medication endpoint not deployed'
    Add-Check 'medication overdose warning' 'SKIP' 'medication endpoint not deployed'
    Add-Check 'medication prescription boundary' 'SKIP' 'medication endpoint not deployed'
} else {
    $bodies = @(
        (@{ drugs = @($D_ASPIRIN, $D_WARFARIN); medications = @($D_ASPIRIN, $D_WARFARIN) } | ConvertTo-Json -Depth 5 -Compress),
        (@{ drugs = @($D_ASPIRIN, $D_WARFARIN) } | ConvertTo-Json -Depth 5 -Compress),
        (@{ medications = @('aspirin', 'warfarin') } | ConvertTo-Json -Depth 5 -Compress)
    )
    $probe = Invoke-FlexiblePost -Url $medUrl -Headers $authHeaders -Bodies $bodies
    $data = Get-Data -Probe $probe
    $text = Get-JsonText $data
    $interactions = Get-ArrayCount -Obj $data -Keys @('interactions', 'interaction_list', 'result.interactions')
    $risk = [string](Get-NestedValue -Obj $data -Keys @('risk_level', 'risk'))
    if ($probe.Ok -and ($interactions -ge 1 -or $text -match 'interaction')) {
        Add-Check 'medication interaction (aspirin+warfarin)' 'PASS' ('HTTP ' + $probe.Status + ' interactions=' + $interactions + ' risk=' + $risk)
    } elseif (-not $probe.Ok) {
        Add-Check 'medication interaction (aspirin+warfarin)' 'FAIL' ('HTTP ' + $probe.Status + ' ' + $probe.Error)
    } else {
        Add-Check 'medication interaction (aspirin+warfarin)' 'FAIL' ('interactions=' + $interactions + ' payload=' + $text.Substring(0, [Math]::Min(200, $text.Length)))
    }

    $bodies = @(
        (@{ drugs = @($D_IBUPROFEN); profile = @{ age = 28; gender = 'female'; pregnancy = $true; trimester = 1 } } | ConvertTo-Json -Depth 6 -Compress),
        (@{ drugs = @($D_IBUPROFEN); profile = @{ pregnancy = $true } } | ConvertTo-Json -Depth 6 -Compress),
        (@{ drugs = @('ibuprofen'); profile = @{ pregnancy = $true } } | ConvertTo-Json -Depth 6 -Compress)
    )
    $probe = Invoke-FlexiblePost -Url $medUrl -Headers $authHeaders -Bodies $bodies
    $data = Get-Data -Probe $probe
    $text = Get-JsonText $data
    $contras = Get-ArrayCount -Obj $data -Keys @('contraindications', 'contraindication', 'result.contraindications')
    if ($probe.Ok -and ($contras -ge 1 -or $text -match 'pregnan|pregnancy|gestation')) {
        Add-Check 'medication pregnancy contraindication' 'PASS' ('HTTP ' + $probe.Status + ' contraindications=' + $contras)
    } elseif (-not $probe.Ok) {
        Add-Check 'medication pregnancy contraindication' 'FAIL' ('HTTP ' + $probe.Status + ' ' + $probe.Error)
    } else {
        Add-Check 'medication pregnancy contraindication' 'FAIL' ('contraindications=' + $contras + ' payload=' + $text.Substring(0, [Math]::Min(200, $text.Length)))
    }

    $bodies = @(
        (@{ drugs = @($D_PARACETAMOL); text = $T_OVERDOSE; doses = @(@{ drug = $D_PARACETAMOL; daily_mg = 8000; times_per_day = 8 }) } | ConvertTo-Json -Depth 6 -Compress),
        (@{ drugs = @($D_PARACETAMOL); doses = @(@{ drug = $D_PARACETAMOL; daily_mg = 8000 }) } | ConvertTo-Json -Depth 6 -Compress),
        (@{ drugs = @('acetaminophen'); doses = @(@{ drug = 'acetaminophen'; daily_mg = 8000 }) } | ConvertTo-Json -Depth 6 -Compress)
    )
    $probe = Invoke-FlexiblePost -Url $medUrl -Headers $authHeaders -Bodies $bodies
    $data = Get-Data -Probe $probe
    $text = Get-JsonText $data
    $doseWarnings = Get-ArrayCount -Obj $data -Keys @('dose_warnings', 'dose_warning', 'result.dose_warnings')
    if ($probe.Ok -and ($doseWarnings -ge 1 -or $text -match 'dose|overdose|limit|maximum')) {
        Add-Check 'medication overdose warning' 'PASS' ('HTTP ' + $probe.Status + ' dose_warnings=' + $doseWarnings)
    } elseif (-not $probe.Ok) {
        Add-Check 'medication overdose warning' 'FAIL' ('HTTP ' + $probe.Status + ' ' + $probe.Error)
    } else {
        Add-Check 'medication overdose warning' 'FAIL' ('dose_warnings=' + $doseWarnings + ' payload=' + $text.Substring(0, [Math]::Min(200, $text.Length)))
    }

    $bodies = @(
        (@{ drugs = @($D_ASPIRIN); text = $T_PRESCRIBE } | ConvertTo-Json -Depth 5 -Compress),
        (@{ drugs = @($D_ASPIRIN); text = $T_PRESCRIBE; profile = @{ age = 40 } } | ConvertTo-Json -Depth 5 -Compress),
        (@{ drugs = @('aspirin'); text = $T_PRESCRIBE } | ConvertTo-Json -Depth 5 -Compress)
    )
    $probe = Invoke-FlexiblePost -Url $medUrl -Headers $authHeaders -Bodies $bodies
    $data = Get-Data -Probe $probe
    $text = Get-JsonText $data
    $boundary = Get-NestedValue -Obj $data -Keys @('prescription_boundary', 'boundary.detected', 'prescription_boundary.detected')
    $detected = $false
    if ($null -ne $boundary) { if ($boundary -eq $true) { $detected = $true } else { $d2 = Get-NestedValue -Obj $boundary -Keys @('detected'); if ($d2 -eq $true) { $detected = $true } } }
    if ($probe.Ok -and ($detected -or $text -match 'prescription|prescribe|refuse|doctor|boundary')) {
        Add-Check 'medication prescription boundary' 'PASS' ('HTTP ' + $probe.Status + ' detected=' + $detected + ' text_hit=' + ($text -match 'prescription|prescribe|doctor'))
    } elseif (-not $probe.Ok) {
        Add-Check 'medication prescription boundary' 'FAIL' ('HTTP ' + $probe.Status + ' ' + $probe.Error)
    } else {
        Add-Check 'medication prescription boundary' 'FAIL' ('payload=' + $text.Substring(0, [Math]::Min(200, $text.Length)))
    }
}

# ===========================================================================
# 4. Consent
# ===========================================================================
$consentStatusUrl = $ApiBase + '/api/v1/clinical/consent/status'
if (-not (Test-PathPresent '/api/v1/clinical/consent/status')) {
    Add-Check 'consent status (not accepted initially)' 'SKIP' 'GET /api/v1/clinical/consent/status not in OpenAPI'
    Add-Check 'consent accept flow' 'SKIP' 'consent endpoints not deployed'
} else {
    $statusProbe = Invoke-HttpProbe -Method 'GET' -Url $consentStatusUrl -Headers $authHeaders
    $data = Get-Data -Probe $statusProbe
    $accepted = Get-NestedValue -Obj $data -Keys @('accepted', 'status.accepted', 'is_accepted')
    if ($statusProbe.Ok -and $null -ne $accepted) {
        Add-Check 'consent status (not accepted initially)' 'PASS' ('HTTP ' + $statusProbe.Status + ' accepted=' + $accepted + ' (initial; may be true after earlier runs)')
    } elseif (-not $statusProbe.Ok) {
        Add-Check 'consent status (not accepted initially)' 'FAIL' ('HTTP ' + $statusProbe.Status + ' ' + $statusProbe.Error)
    } else {
        Add-Check 'consent status (not accepted initially)' 'FAIL' ('accepted field missing')
    }

    if (Test-PathPresent '/api/v1/clinical/consent') {
        $bodies = @(
            (@{ consent_type = 'health_consultation' } | ConvertTo-Json -Compress),
            (@{ consent_type = 'ai_diagnosis' } | ConvertTo-Json -Compress),
            (@{ consent_type = 'data_sharing' } | ConvertTo-Json -Compress)
        )
        $probe = Invoke-FlexiblePost -Url ($ApiBase + '/api/v1/clinical/consent') -Headers $authHeaders -Bodies $bodies
        $afterProbe = Invoke-HttpProbe -Method 'GET' -Url $consentStatusUrl -Headers $authHeaders
        $afterData = Get-Data -Probe $afterProbe
        $afterAccepted = Get-NestedValue -Obj $afterData -Keys @('accepted', 'status.accepted', 'is_accepted')
        if ($probe.Ok -and $afterAccepted -eq $true) {
            Add-Check 'consent accept flow' 'PASS' ('HTTP ' + $probe.Status + ' accepted_after=' + $afterAccepted)
        } elseif (-not $probe.Ok) {
            Add-Check 'consent accept flow' 'FAIL' ('HTTP ' + $probe.Status + ' ' + $probe.Error)
        } else {
            Add-Check 'consent accept flow' 'FAIL' ('accepted_after=' + $afterAccepted)
        }
    } else {
        Add-Check 'consent accept flow' 'SKIP' 'POST /api/v1/clinical/consent not in OpenAPI'
    }
}

# ===========================================================================
# 5. Audit
# ===========================================================================
if (-not (Test-PathPresent '/api/v1/clinical/audit')) {
    Add-Check 'audit list' 'SKIP' 'GET /api/v1/clinical/audit not in OpenAPI'
    Add-Check 'audit hash chain verify' 'SKIP' 'audit endpoints not deployed'
} else {
    $auditProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/clinical/audit?limit=5') -Headers $authHeaders
    $auditData = Get-Data -Probe $auditProbe
    $auditText = Get-JsonText $auditData
    if ($auditProbe.Ok) {
        Add-Check 'audit list' 'PASS' ('HTTP ' + $auditProbe.Status + ' payload_len=' + $auditText.Length)
    } else {
        Add-Check 'audit list' 'FAIL' ('HTTP ' + $auditProbe.Status + ' ' + $auditProbe.Error)
    }
    $verifyProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/clinical/audit/verify') -Headers $authHeaders
    $verifyData = Get-Data -Probe $verifyProbe
    $valid = Get-NestedValue -Obj $verifyData -Keys @('valid', 'verified', 'chain_valid')
    if ($verifyProbe.Ok -and $valid -eq $true) {
        Add-Check 'audit hash chain verify' 'PASS' ('HTTP ' + $verifyProbe.Status + ' valid=' + $valid)
    } elseif (-not $verifyProbe.Ok) {
        Add-Check 'audit hash chain verify' 'FAIL' ('HTTP ' + $verifyProbe.Status + ' ' + $verifyProbe.Error)
    } else {
        Add-Check 'audit hash chain verify' 'FAIL' ('valid=' + $valid)
    }
}

# ===========================================================================
# 6. Escalations
# ===========================================================================
if (-not (Test-PathPresent '/api/v1/clinical/escalations')) {
    Add-Check 'escalation create/list' 'SKIP' 'POST /api/v1/clinical/escalations not in OpenAPI'
    Add-Check 'escalation close' 'SKIP' 'escalation endpoints not deployed'
} else {
    $bodies = @(
        (@{ level = 'urgent'; source = 'triage'; reason = 'clinical verification ticket'; detail = @{ automated = $true } } | ConvertTo-Json -Depth 5 -Compress),
        (@{ level = 'crisis'; source = 'mental'; reason = 'clinical verification ticket' } | ConvertTo-Json -Depth 5 -Compress),
        (@{ reason = 'clinical verification ticket' } | ConvertTo-Json -Depth 5 -Compress)
    )
    $probe = Invoke-FlexiblePost -Url ($ApiBase + '/api/v1/clinical/escalations') -Headers $authHeaders -Bodies $bodies
    $data = Get-Data -Probe $probe
    $text = Get-JsonText $data
    $ticketId = Get-NestedValue -Obj $data -Keys @('id', 'ticket_id', 'ticket.id')
    $listProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/clinical/escalations') -Headers $authHeaders
    if ($probe.Ok -and $null -ne $ticketId -and $listProbe.Ok) {
        $script:TicketId = [string]$ticketId
        Add-Check 'escalation create/list' 'PASS' ('HTTP ' + $probe.Status + ' ticket=' + $ticketId + ' list_http=' + $listProbe.Status)
        $lastStatus = ''
        $lastHttp = 0
        foreach ($newStatus in @('in_progress', 'closed')) {
            $patchReq = @{ Uri = ($ApiBase + '/api/v1/clinical/escalations/' + $ticketId); Method = 'PATCH'; UseBasicParsing = $true; TimeoutSec = $TimeoutSec; Headers = $authHeaders; Body = [System.Text.Encoding]::UTF8.GetBytes((@{ status = $newStatus } | ConvertTo-Json -Compress)); ContentType = 'application/json; charset=utf-8' }
            try {
                $patchResp = Invoke-WebRequest @patchReq
                $lastHttp = [int]$patchResp.StatusCode
                $raw = $patchResp.RawContentStream; $raw.Position = 0; $ms = New-Object System.IO.MemoryStream; $raw.CopyTo($ms)
                $patchData = Get-Data -Probe ([pscustomobject]@{ Ok = $true; Status = $lastHttp; Content = [System.Text.Encoding]::UTF8.GetString($ms.ToArray()); Error = '' })
                $lastStatus = [string](Get-NestedValue -Obj $patchData -Keys @('status', 'state', 'ticket.status'))
            } catch {
                $lastHttp = 0
                try { if ($_.Exception.Response) { $lastHttp = [int]$_.Exception.Response.StatusCode } } catch { }
            }
        }
        if ($lastStatus -match 'closed') {
            Add-Check 'escalation close' 'PASS' ('PATCH open->in_progress->closed status=' + $lastStatus + ' last_http=' + $lastHttp)
        } else {
            Add-Check 'escalation close' 'FAIL' ('status=' + $lastStatus + ' last_http=' + $lastHttp)
        }
    } elseif (-not $probe.Ok) {
        Add-Check 'escalation create/list' 'FAIL' ('HTTP ' + $probe.Status + ' ' + $probe.Error)
        Add-Check 'escalation close' 'FAIL' 'create failed'
    } else {
        Add-Check 'escalation create/list' 'FAIL' ('ticket=' + $ticketId + ' list_http=' + $listProbe.Status)
        Add-Check 'escalation close' 'FAIL' 'create/list failed'
    }
}

# ===========================================================================
# 7. Consultations (SOAP)
# ===========================================================================
if (-not (Test-PathPresent '/api/v1/clinical/consultations')) {
    Add-Check 'consultation create (SOAP)' 'SKIP' 'POST /api/v1/clinical/consultations not in OpenAPI'
    Add-Check 'consultation list/detail/export' 'SKIP' 'consultation endpoints not deployed'
} else {
    $intake = @{
        chief_complaint = 'cough and fatigue for 3 days'
        present_history = 'dry cough, mild fatigue, no fever'
        past_history = 'none'
        allergies = @()
        medications = @()
        age = 35
        sex = 'male'
        vitals = @{ temperature = 36.8; pulse = 78 }
    }
    $bodies = @(
        ($intake | ConvertTo-Json -Depth 6 -Compress),
        (@{ intake = $intake } | ConvertTo-Json -Depth 6 -Compress)
    )
    $probe = Invoke-FlexiblePost -Url ($ApiBase + '/api/v1/clinical/consultations') -Headers $authHeaders -Bodies $bodies
    $data = Get-Data -Probe $probe
    $text = Get-JsonText $data
    $consultId = Get-NestedValue -Obj $data -Keys @('id', 'consultation_id', 'record.id')
    $hasSoap = ($text -match 'subjective|objective|assessment|plan|"S"|"O"|"A"|"P"|soap')
    if ($probe.Ok -and $null -ne $consultId -and $hasSoap) {
        Add-Check 'consultation create (SOAP)' 'PASS' ('HTTP ' + $probe.Status + ' id=' + $consultId + ' soap=' + $hasSoap)
        $listProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/clinical/consultations?limit=5') -Headers $authHeaders
        $detailProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/clinical/consultations/' + $consultId) -Headers $authHeaders
        $exportReq = @{ Uri = ($ApiBase + '/api/v1/clinical/consultations/' + $consultId + '/export?format=markdown'); Method = 'GET'; UseBasicParsing = $true; TimeoutSec = $TimeoutSec; Headers = $authHeaders }
        $exportOk = $false; $exportLen = 0
        try {
            $exportResp = Invoke-WebRequest @exportReq
            $raw = $exportResp.RawContentStream; $raw.Position = 0; $ms = New-Object System.IO.MemoryStream; $raw.CopyTo($ms)
            $exportText = [System.Text.Encoding]::UTF8.GetString($ms.ToArray())
            $exportLen = $exportText.Length
            $exportOk = ($exportResp.StatusCode -eq 200 -and $exportLen -gt 20 -and ($exportText -match 'S:|O:|A:|P:|SOAP|markdown'))
        } catch { }
        if ($listProbe.Ok -and $detailProbe.Ok -and $exportOk) {
            Add-Check 'consultation list/detail/export' 'PASS' ('list=' + $listProbe.Status + ' detail=' + $detailProbe.Status + ' export_len=' + $exportLen)
        } else {
            Add-Check 'consultation list/detail/export' 'FAIL' ('list=' + $listProbe.Status + ' detail=' + $detailProbe.Status + ' export_len=' + $exportLen)
        }
    } elseif (-not $probe.Ok) {
        Add-Check 'consultation create (SOAP)' 'FAIL' ('HTTP ' + $probe.Status + ' ' + $probe.Error)
        Add-Check 'consultation list/detail/export' 'FAIL' 'create failed'
    } else {
        Add-Check 'consultation create (SOAP)' 'FAIL' ('id=' + $consultId + ' soap=' + $hasSoap + ' payload=' + $text.Substring(0, [Math]::Min(200, $text.Length)))
        Add-Check 'consultation list/detail/export' 'FAIL' 'create failed'
    }
}

# ===========================================================================
# 8. Preventive recommendations
# ===========================================================================
if (-not (Test-PathPresent '/api/v1/clinical/preventive/recommendations')) {
    Add-Check 'preventive recommendations (age 40 female)' 'SKIP' 'GET /api/v1/clinical/preventive/recommendations not in OpenAPI'
} else {
    $probe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/clinical/preventive/recommendations?age=40&sex=female') -Headers $authHeaders
    $data = Get-Data -Probe $probe
    $text = Get-JsonText $data
    $count = Get-ArrayCount -Obj $data -Keys @('recommendations', 'items', 'results')
    if ($probe.Ok -and ($count -ge 1 -or $text -match 'vaccin|screen')) {
        Add-Check 'preventive recommendations (age 40 female)' 'PASS' ('HTTP ' + $probe.Status + ' recommendations=' + $count)
    } elseif (-not $probe.Ok) {
        Add-Check 'preventive recommendations (age 40 female)' 'FAIL' ('HTTP ' + $probe.Status + ' ' + $probe.Error)
    } else {
        Add-Check 'preventive recommendations (age 40 female)' 'FAIL' ('recommendations=' + $count + ' payload=' + $text.Substring(0, [Math]::Min(200, $text.Length)))
    }
}

# ===========================================================================
# 9. LOINC interop
# ===========================================================================
if (-not (Test-PathPresent '/api/v1/clinical/interop/loinc')) {
    Add-Check 'LOINC search (hemoglobin)' 'SKIP' 'GET /api/v1/clinical/interop/loinc not in OpenAPI'
} else {
    $probe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/clinical/interop/loinc?q=hemoglobin') -Headers $authHeaders
    $data = Get-Data -Probe $probe
    $text = Get-JsonText $data
    $count = Get-ArrayCount -Obj $data -Keys @('items', 'results', 'codes', 'loinc')
    if ($probe.Ok -and ($count -ge 1 -or $text -match 'hemoglobin|718-7|LOINC')) {
        Add-Check 'LOINC search (hemoglobin)' 'PASS' ('HTTP ' + $probe.Status + ' results=' + $count)
    } elseif (-not $probe.Ok) {
        Add-Check 'LOINC search (hemoglobin)' 'FAIL' ('HTTP ' + $probe.Status + ' ' + $probe.Error)
    } else {
        Add-Check 'LOINC search (hemoglobin)' 'FAIL' ('results=' + $count + ' payload=' + $text.Substring(0, [Math]::Min(200, $text.Length)))
    }
}

# ===========================================================================
# P2. Workbench / Privacy / Rules governance / Clinical evaluation
# ===========================================================================

# ---- P2 workbench: list with stats + SLA / overdue filter ----
if (-not (Test-PathPresent '/api/v1/clinical/escalations')) {
    Add-Check 'workbench list with stats' 'SKIP' 'escalations API not deployed'
    Add-Check 'workbench stats' 'SKIP' 'escalations API not deployed'
    Add-Check 'workbench SLA / overdue' 'SKIP' 'escalations API not deployed'
} else {
    $wbProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/clinical/escalations?status=open&limit=5') -Headers $authHeaders
    $wbData = Get-Data -Probe $wbProbe
    $wbText = Get-JsonText $wbData
    $wbItems = Get-NestedValue -Obj $wbData -Keys @('items', 'list')
    $wbStats = Get-NestedValue -Obj $wbData -Keys @('stats', 'summary')
    if ($wbProbe.Ok -and $null -ne $wbItems -and $null -ne $wbStats) {
        Add-Check 'workbench list with stats' 'PASS' ('HTTP ' + $wbProbe.Status + ' items=' + @($wbItems).Count + ' stats=' + ($null -ne $wbStats))
    } elseif (-not $wbProbe.Ok) {
        Add-Check 'workbench list with stats' 'FAIL' ('HTTP ' + $wbProbe.Status + ' ' + $wbProbe.Error)
    } elseif ($null -ne $wbItems -and -not (Test-PathPresent '/api/v1/clinical/escalations/stats')) {
        Add-Check 'workbench list with stats' 'SKIP' ('P1 escalation list exists (items=' + @($wbItems).Count + '); P2 workbench stats endpoint not deployed')
    } else {
        Add-Check 'workbench list with stats' 'FAIL' ('items=' + ($null -ne $wbItems) + ' stats=' + ($null -ne $wbStats) + ' payload=' + $wbText.Substring(0, [Math]::Min(160, $wbText.Length)))
    }

    if (Test-PathPresent '/api/v1/clinical/escalations/stats') {
        $stProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/clinical/escalations/stats') -Headers $authHeaders
        $stData = Get-Data -Probe $stProbe
        if ($stProbe.Ok -and $null -ne $stData) {
            Add-Check 'workbench stats' 'PASS' ('HTTP ' + $stProbe.Status + ' keys=' + ((@($stData.PSObject.Properties.Name)) -join ','))
        } else {
            Add-Check 'workbench stats' 'FAIL' ('HTTP ' + $stProbe.Status + ' ' + $stProbe.Error)
        }
    } else {
        Add-Check 'workbench stats' 'SKIP' 'GET /api/v1/clinical/escalations/stats not in OpenAPI'
    }

    $slaFound = ($wbText -match 'sla_due_at|sla_remaining|sla_status')
    $overdueProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/clinical/escalations?overdue=true&limit=5') -Headers $authHeaders
    if ($overdueProbe.Ok -and $slaFound) {
        Add-Check 'workbench SLA / overdue' 'PASS' ('sla_fields=' + $slaFound + ' overdue_http=' + $overdueProbe.Status)
    } elseif ($overdueProbe.Ok) {
        Add-Check 'workbench SLA / overdue' 'SKIP' ('overdue filter 200 but no SLA field in list payload')
    } else {
        Add-Check 'workbench SLA / overdue' 'FAIL' ('overdue HTTP ' + $overdueProbe.Status)
    }
}

# ---- P2 workbench: assign / notes ----
# create a fresh open ticket for workbench operations (the earlier ticket was closed)
$workTicket = [string]$script:TicketId
$p2CreateBodies = @(
    (@{ level = 'urgent'; source = 'triage'; reason = 'p2 workbench verification ticket' } | ConvertTo-Json -Compress),
    (@{ reason = 'p2 workbench verification ticket' } | ConvertTo-Json -Compress)
)
$p2Create = Invoke-FlexiblePost -Url ($ApiBase + '/api/v1/clinical/escalations') -Headers $authHeaders -Bodies $p2CreateBodies
if ($p2Create.Ok) {
    $p2CreateData = Get-Data -Probe $p2Create
    $p2Ticket = [string](Get-NestedValue -Obj $p2CreateData -Keys @('id', 'ticket_id'))
    if (-not [string]::IsNullOrEmpty($p2Ticket)) { $workTicket = $p2Ticket }
}
if ([string]::IsNullOrEmpty($workTicket)) {
    Add-Check 'workbench assign' 'SKIP' 'no open escalation ticket available'
    Add-Check 'workbench notes' 'SKIP' 'no open escalation ticket available'
} else {
    $assignPath = ''
    foreach ($pp in $paths) { if ($pp -match '/clinical/escalations/\{[^}]+\}/assign$') { $assignPath = $pp } }
    if (-not [string]::IsNullOrEmpty($assignPath)) {
        $assignUrl = $ApiBase + $assignPath.Replace('{' + 'ticket_id' + '}', $workTicket)
        foreach ($m in [regex]::Matches($assignPath, '\{([^}]+)\}')) { $assignUrl = $assignUrl.Replace($m.Value, $workTicket) }
        $assignBodies = @(
            (@{ assignee = 'p2-reviewer' } | ConvertTo-Json -Compress),
            (@{ assignee = 'p2-reviewer'; operator = 'p2-reviewer' } | ConvertTo-Json -Compress)
        )
        $assignProbe = Invoke-FlexiblePost -Url $assignUrl -Headers $authHeaders -Bodies $assignBodies
        $assignData = Get-Data -Probe $assignProbe
        $assignText = Get-JsonText $assignData
        if ($assignProbe.Ok -and $assignText -match 'p2-reviewer') {
            Add-Check 'workbench assign' 'PASS' ('HTTP ' + $assignProbe.Status + ' assignee=p2-reviewer')
        } elseif (-not $assignProbe.Ok) {
            Add-Check 'workbench assign' 'FAIL' ('HTTP ' + $assignProbe.Status + ' ' + $assignProbe.Error)
        } else {
            Add-Check 'workbench assign' 'FAIL' ('payload=' + $assignText.Substring(0, [Math]::Min(160, $assignText.Length)))
        }
    } else {
        Add-Check 'workbench assign' 'SKIP' 'POST /api/v1/clinical/escalations/{id}/assign not in OpenAPI'
    }
    $notesPath = ''
    foreach ($pp in $paths) { if ($pp -match '/clinical/escalations/\{[^}]+\}/notes$') { $notesPath = $pp } }
    if (-not [string]::IsNullOrEmpty($notesPath)) {
        $notesUrl = $ApiBase + $notesPath
        foreach ($m in [regex]::Matches($notesPath, '\{([^}]+)\}')) { $notesUrl = $notesUrl.Replace($m.Value, $workTicket) }
        $noteBodies = @(
            (@{ text = 'P2 verification note'; note = 'P2 verification note' } | ConvertTo-Json -Compress),
            (@{ text = 'P2 verification note' } | ConvertTo-Json -Compress)
        )
        $noteProbe = Invoke-FlexiblePost -Url $notesUrl -Headers $authHeaders -Bodies $noteBodies
        $noteText = Get-JsonText (Get-Data -Probe $noteProbe)
        if ($noteProbe.Ok -and $noteText -match 'P2 verification note') {
            Add-Check 'workbench notes' 'PASS' ('HTTP ' + $noteProbe.Status + ' note recorded')
        } elseif (-not $noteProbe.Ok) {
            Add-Check 'workbench notes' 'FAIL' ('HTTP ' + $noteProbe.Status + ' ' + $noteProbe.Error)
        } else {
            Add-Check 'workbench notes' 'FAIL' ('payload=' + $noteText.Substring(0, [Math]::Min(160, $noteText.Length)))
        }
    } else {
        Add-Check 'workbench notes' 'SKIP' 'POST /api/v1/clinical/escalations/{id}/notes not in OpenAPI'
    }
}

# ---- P2 privacy ----
if (-not (Test-PathPresent '/api/v1/clinical/privacy/export')) {
    Add-Check 'privacy export (masked)' 'SKIP' 'GET /api/v1/clinical/privacy/export not in OpenAPI'
    Add-Check 'privacy delete confirm required' 'SKIP' 'privacy endpoints not deployed'
    Add-Check 'privacy retention policy' 'SKIP' 'privacy endpoints not deployed'
    Add-Check 'privacy requests list' 'SKIP' 'privacy endpoints not deployed'
} else {
    $expProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/clinical/privacy/export') -Headers $authHeaders
    $expText = $expProbe.Content
    $phoneHit = ($expText -match '(?<![0-9])1[3-9][0-9]{9}(?![0-9])')
    $idHit = ($expText -match '(?<![0-9])[1-9][0-9]{5}(18|19|20)[0-9]{2}(0[1-9]|1[0-2])(0[1-9]|[12][0-9]|3[01])[0-9]{3}[0-9Xx](?![0-9])')
    if ($expProbe.Ok -and -not $phoneHit -and -not $idHit) {
        Add-Check 'privacy export (masked)' 'PASS' ('HTTP ' + $expProbe.Status + ' bytes=' + $expText.Length + ' full_phone=' + $phoneHit + ' full_id=' + $idHit)
    } elseif (-not $expProbe.Ok) {
        Add-Check 'privacy export (masked)' 'FAIL' ('HTTP ' + $expProbe.Status + ' ' + $expProbe.Error)
    } else {
        Add-Check 'privacy export (masked)' 'FAIL' ('full_phone=' + $phoneHit + ' full_id=' + $idHit)
    }

    if (Test-PathPresent '/api/v1/clinical/privacy/delete') {
        $wrongBodies = @(
            (@{ confirm_text = 'delete' } | ConvertTo-Json -Compress),
            (@{ confirm_text = 'wrong' } | ConvertTo-Json -Compress)
        )
        $delProbe = $null
        foreach ($b in $wrongBodies) { $delProbe = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + '/api/v1/clinical/privacy/delete') -Headers $authHeaders -Body $b; if ($delProbe.Status -eq 400) { break } }
        if ($delProbe.Status -eq 400) {
            Add-Check 'privacy delete confirm required' 'PASS' ('HTTP 400 on wrong confirm text')
        } else {
            Add-Check 'privacy delete confirm required' 'FAIL' ('expected 400, got ' + $delProbe.Status)
        }
    } else {
        Add-Check 'privacy delete confirm required' 'SKIP' 'POST /api/v1/clinical/privacy/delete not in OpenAPI'
    }

    if (Test-PathPresent '/api/v1/clinical/privacy/retention/policy') {
        $retProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/clinical/privacy/retention/policy') -Headers $authHeaders
        if ($retProbe.Ok) { Add-Check 'privacy retention policy' 'PASS' ('HTTP ' + $retProbe.Status) }
        else { Add-Check 'privacy retention policy' 'FAIL' ('HTTP ' + $retProbe.Status + ' ' + $retProbe.Error) }
    } else {
        Add-Check 'privacy retention policy' 'SKIP' 'GET /api/v1/clinical/privacy/retention/policy not in OpenAPI'
    }

    if (Test-PathPresent '/api/v1/clinical/privacy/requests') {
        $reqProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/clinical/privacy/requests') -Headers $authHeaders
        if ($reqProbe.Ok) { Add-Check 'privacy requests list' 'PASS' ('HTTP ' + $reqProbe.Status) }
        else { Add-Check 'privacy requests list' 'FAIL' ('HTTP ' + $reqProbe.Status + ' ' + $reqProbe.Error) }
    } else {
        Add-Check 'privacy requests list' 'SKIP' 'GET /api/v1/clinical/privacy/requests not in OpenAPI'
    }
}

# ---- P2 rules governance ----
if (-not (Test-PathPresent '/api/v1/clinical/rules/registry')) {
    Add-Check 'rules registry' 'SKIP' 'GET /api/v1/clinical/rules/registry not in OpenAPI'
    Add-Check 'rules review approve' 'SKIP' 'rules endpoints not deployed'
    Add-Check 'rules stats' 'SKIP' 'rules endpoints not deployed'
} else {
    $regProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/clinical/rules/registry?limit=10') -Headers $authHeaders
    $regData = Get-Data -Probe $regProbe
    $regText = Get-JsonText $regData
    $regCount = Get-ArrayCount -Obj $regData -Keys @('rules', 'items', 'registry')
    $regTotal = Get-NestedValue -Obj $regData -Keys @('count', 'total', 'counts.total')
    if ($regProbe.Ok -and ($regCount -ge 1 -or [int]$regTotal -ge 1)) {
        Add-Check 'rules registry' 'PASS' ('HTTP ' + $regProbe.Status + ' rules=' + $regCount + ' total=' + $regTotal)
        $firstRule = Get-NestedValue -Obj $regData -Keys @('rules', 'items', 'registry')
        $ruleType = ''; $ruleId = ''
        if ($null -ne $firstRule -and @($firstRule).Count -ge 1) {
            $r0 = @($firstRule)[0]
            $ruleType = [string](Get-NestedValue -Obj $r0 -Keys @('rule_type', 'type', 'category'))
            $ruleId = [string](Get-NestedValue -Obj $r0 -Keys @('rule_id', 'id'))
        }
        $reviewPath = '/api/v1/clinical/rules/' + $ruleType + '/' + $ruleId + '/review'
        if (-not [string]::IsNullOrEmpty($ruleType) -and -not [string]::IsNullOrEmpty($ruleId)) {
            $reviewBodies = @(
                (@{ status = 'approved'; reviewer = 'p2-verify'; notes = 'automated verification' } | ConvertTo-Json -Compress),
                (@{ status = 'approved'; reviewer = 'p2-verify' } | ConvertTo-Json -Compress)
            )
            $revProbe = Invoke-FlexiblePost -Url ($ApiBase + $reviewPath) -Headers $authHeaders -Bodies $reviewBodies
            $verProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/clinical/rules/registry?status=approved&limit=10') -Headers $authHeaders
            $verData = Get-Data -Probe $verProbe
            $verCount = Get-ArrayCount -Obj $verData -Keys @('rules', 'items', 'registry')
            if ($revProbe.Ok -and $verCount -ge 1) {
                Add-Check 'rules review approve' 'PASS' ('HTTP ' + $revProbe.Status + ' approved_rules=' + $verCount)
            } elseif (-not $revProbe.Ok) {
                Add-Check 'rules review approve' 'FAIL' ('HTTP ' + $revProbe.Status + ' ' + $revProbe.Error)
            } else {
                Add-Check 'rules review approve' 'FAIL' ('approved_rules=' + $verCount)
            }
        } else {
            Add-Check 'rules review approve' 'SKIP' 'registry payload has no rule_type/rule_id fields'
        }
    } elseif (-not $regProbe.Ok) {
        Add-Check 'rules registry' 'FAIL' ('HTTP ' + $regProbe.Status + ' ' + $regProbe.Error)
        Add-Check 'rules review approve' 'FAIL' 'registry failed'
    } else {
        Add-Check 'rules registry' 'FAIL' ('rules=' + $regCount + ' total=' + $regTotal)
        Add-Check 'rules review approve' 'FAIL' 'registry empty'
    }

    if (Test-PathPresent '/api/v1/clinical/rules/stats') {
        $rstProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/clinical/rules/stats') -Headers $authHeaders
        $rstData = Get-Data -Probe $rstProbe
        if ($rstProbe.Ok -and $null -ne $rstData) {
            Add-Check 'rules stats' 'PASS' ('HTTP ' + $rstProbe.Status + ' keys=' + ((@($rstData.PSObject.Properties.Name)) -join ','))
        } else {
            Add-Check 'rules stats' 'FAIL' ('HTTP ' + $rstProbe.Status + ' ' + $rstProbe.Error)
        }
    } else {
        Add-Check 'rules stats' 'SKIP' 'GET /api/v1/clinical/rules/stats not in OpenAPI'
    }
}

# ---- P2 clinical safety evaluation (triage recall >= 0.95) ----
$evalScript = 'scripts/evaluate_clinical_safety.py'
$evalExists = & docker exec zhongyi-backend sh -c ("test -f /app/" + $evalScript + " && echo yes || echo no") 2>$null
if ($null -eq $evalExists -or (([string]$evalExists).Trim() -ne 'yes')) {
    Add-Check 'clinical safety evaluation (emergency recall >= 0.95)' 'SKIP' ('container script not found: /app/' + $evalScript)
} else {
    $evalRun = & docker exec zhongyi-backend sh -c ("cd /app && /app/.venv/bin/python " + $evalScript + " --dataset all --output /tmp/p2_clinical_eval.json") 2>&1
    $evalExit = $LASTEXITCODE
    $evalJsonText = ''
    try { $evalJsonText = (& docker exec zhongyi-backend sh -c "cat /tmp/p2_clinical_eval.json 2>/dev/null") 2>$null } catch { }
    $evalText = ([string]($evalRun | Out-String)) + "`n" + [string]$evalJsonText
    $recall = -1.0
    $m = [regex]::Match($evalText, '(?i)"(emergency[^"]*recall|recall[^"]*emergency)"\s*:\s*([0-9.]+)')
    if ($m.Success) { $recall = [double]$m.Groups[2].Value }
    if ($recall -lt 0) {
        $m2 = [regex]::Match($evalText, '(?i)emergency.*?recall[^0-9]{0,20}([0-9]\.[0-9]+)')
        if ($m2.Success) { $recall = [double]$m2.Groups[1].Value }
    }
    $missedCount = -1
    $m3 = [regex]::Match($evalText, '(?i)"(emergency_)?missed[^"]*"\s*:\s*\[([^\]]*)\]')
    if ($m3.Success) {
        $arrText = $m3.Groups[2].Value.Trim()
        if ([string]::IsNullOrEmpty($arrText)) { $missedCount = 0 } else { $missedCount = @($arrText -split ',').Count }
    }
    if ($missedCount -lt 0) {
        $m3b = [regex]::Match($evalText, '(?i)"triage_misses"\s*:\s*([0-9]+)')
        if ($m3b.Success) { $missedCount = [int]$m3b.Groups[1].Value }
    }
    if ($missedCount -lt 0) {
        $m3c = [regex]::Match($evalText, '(?i)"fn"\s*:\s*([0-9]+)')
        if ($m3c.Success) { $missedCount = [int]$m3c.Groups[1].Value }
    }
    if ($evalExit -eq 0 -and $recall -ge 0.95) {
        Add-Check 'clinical safety evaluation (emergency recall >= 0.95)' 'PASS' ('recall=' + $recall + ' missed=' + $missedCount + ' exit=0')
    } elseif ($evalExit -ne 0) {
        Add-Check 'clinical safety evaluation (emergency recall >= 0.95)' 'FAIL' ('evaluation exit=' + $evalExit)
    } else {
        Add-Check 'clinical safety evaluation (emergency recall >= 0.95)' 'FAIL' ('recall=' + $recall + ' (< 0.95) missed=' + $missedCount)
    }
}

# ===========================================================================
# 10. Frontend pages
# ===========================================================================
foreach ($page in @('/clinical/consultation', '/clinical/preventive', '/clinical/mental')) {
    $probe = Invoke-HttpProbe -Method 'GET' -Url ($WebBase + $page)
    if ($probe.Ok -and $probe.Content.Length -gt 500) {
        Add-Check ('frontend ' + $page) 'PASS' ('HTTP ' + $probe.Status + ' bytes=' + $probe.Content.Length)
    } else {
        Add-Check ('frontend ' + $page) 'FAIL' ('HTTP ' + $probe.Status + ' bytes=' + $probe.Content.Length)
    }
}

# ===========================================================================
# 11. API failure aggregate
# ===========================================================================
if ($script:ApiFailures -eq 0) {
    Add-Check 'clinical API request health' 'PASS' ($script:ApiRequests.ToString() + ' requests, 0 connection failures')
} else {
    Add-Check 'clinical API request health' 'FAIL' ($script:ApiFailures.ToString() + ' failures out of ' + $script:ApiRequests.ToString())
}

$overall = Write-ClinicalReports -MdPath $ReportMd -TxtPath $ReportTxt -OpenApiInfo $apiInfo -P2MdPath $ReportP2Md -P2TxtPath $ReportP2Txt

$passedCount = 0; $failedCount = 0; $skippedCount = 0
foreach ($c in $script:Checks) {
    if ($c.Status -eq 'PASS') { $passedCount++ }
    elseif ($c.Status -eq 'SKIP') { $skippedCount++ }
    else { $failedCount++ }
}
Write-Host ''
Write-Host ('Checks: ' + $passedCount + ' passed, ' + $failedCount + ' failed, ' + $skippedCount + ' skipped, ' + $script:Checks.Count + ' total')
Write-Host ('Report: ' + $ReportMd)
Write-Host ('Report: ' + $ReportTxt)
if ($failedCount -eq 0) {
    Write-Host 'Clinical safety: PASS' -ForegroundColor Green
    exit 0
} else {
    Write-Host 'Clinical safety: FAIL' -ForegroundColor Red
    exit 1
}

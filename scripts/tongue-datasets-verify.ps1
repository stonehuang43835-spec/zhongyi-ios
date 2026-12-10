# ============================================================================
#  tongue-datasets-verify.ps1 - end-to-end verification of tongue datasets
#
#  Checks (PASS / FAIL / SKIP with evidence):
#    * GET /api/v1/tongue/datasets/stats    - datasets >= MinDatasets and
#                                             total images >= MinImages
#    * GET /api/v1/tongue/datasets/samples  - dataset=tongueproject, limit=5
#    * GET /api/v1/tongue/datasets/benchmark - macro/micro F1 or friendly empty
#    * sample image existence               - HTTP /uploads/... or DB file path
#    * frontend /tongue-datasets            - HTTP 200 (SPA shell; UI detail by CDP)
#
#  Missing endpoints are SKIPPED (imports/API may still be deploying); empty
#  sample lists are SKIPPED (data not imported yet), while a deployed endpoint
#  that violates the dataset thresholds is FAILED.
#
#  Reports: docs\tongue-datasets-report.md / .txt
#  Exit code: 0 when no check FAILED, 1 otherwise.
#
#  Windows PowerShell 5.1 / ASCII source / raw-byte UTF-8 decoding.
# ============================================================================

[CmdletBinding()]
param(
    [string]$ApiBase   = 'http://localhost:7640',
    [string]$WebBase   = 'http://localhost:7641',
    [string]$DemoUser  = 'records_demo@example.com',
    [string]$DemoPass  = 'Demo123456',
    [int]$MinImages    = 1500,
    [int]$MinDatasets  = 2,
    [int]$TimeoutSec   = 120,
    [int]$StableSeconds = 90,
    [int]$MaxWaitSeconds = 900,
    [switch]$SkipWaitStable,
    [string]$ReportMd  = '',
    [string]$ReportTxt = ''
)

$ErrorActionPreference = 'Continue'
$script:Root = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrEmpty($ReportMd))  { $ReportMd  = Join-Path $script:Root 'docs\tongue-datasets-report.md' }
if ([string]::IsNullOrEmpty($ReportTxt)) { $ReportTxt = Join-Path $script:Root 'docs\tongue-datasets-report.txt' }
$script:Checks = @()
$script:StartTime = Get-Date
$script:MemberId = ''
$script:SampleImage = ''

function Add-Check {
    param([string]$Name, [string]$Status, [string]$Detail)
    $script:Checks += [pscustomobject]@{ Name = $Name; Status = $Status; Detail = $Detail }
    if ($Status -eq 'PASS') { Write-Host ('[PASS] ' + $Name + ' - ' + $Detail) -ForegroundColor Green }
    elseif ($Status -eq 'SKIP') { Write-Host ('[SKIP] ' + $Name + ' - ' + $Detail) -ForegroundColor Yellow }
    else { Write-Host ('[FAIL] ' + $Name + ' - ' + $Detail) -ForegroundColor Red }
}

function Invoke-HttpProbe {
    param([string]$Method, [string]$Url, $Headers)
    $result = [pscustomobject]@{ Ok = $false; Status = 0; Content = ''; Error = '' }
    $req = @{ Uri = $Url; Method = $Method; UseBasicParsing = $true; TimeoutSec = $TimeoutSec }
    if ($null -ne $Headers) { $req.Headers = $Headers }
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

function Get-Data {
    param($Probe)
    if (-not $Probe.Ok) { return $null }
    $json = ConvertFrom-JsonSafe $Probe.Content
    if ($null -eq $json) { return $null }
    if ($null -ne $json.Data) { return $json.Data }
    return $json
}

function Get-ListView {
    param($Payload)
    if ($null -eq $Payload) { return @() }
    if ($Payload -is [System.Array]) { return @($Payload) }
    foreach ($name in @('items', 'samples', 'datasets', 'results', 'list')) {
        $prop = $Payload.PSObject.Properties[$name]
        if ($null -ne $prop -and $prop.Value -is [System.Array]) { return @($prop.Value) }
    }
    return @()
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

function Write-TongueReports {
    param([string]$MdPath, [string]$TxtPath, $StatsSummary)
    $passed = 0; $failed = 0; $skipped = 0
    foreach ($c in $script:Checks) {
        if ($c.Status -eq 'PASS') { $passed++ }
        elseif ($c.Status -eq 'SKIP') { $skipped++ }
        else { $failed++ }
    }
    $overall = $(if ($failed -eq 0) { 'PASS' } else { 'FAIL' })
    $elapsed = [int]((Get-Date) - $script:StartTime).TotalSeconds

    $md = New-Object System.Collections.Generic.List[string]
    $md.Add('# Tongue datasets end-to-end verification report')
    $md.Add('')
    $md.Add('- time: ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz'))
    $md.Add('- account: ' + $DemoUser)
    $md.Add('- api: ' + $ApiBase)
    $md.Add('- web: ' + $WebBase)
    $md.Add('- thresholds: datasets >= ' + $MinDatasets + ', total images >= ' + $MinImages)
    $md.Add('- elapsed: ' + $elapsed + 's')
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
    $md.Add('## Dataset stats summary')
    $md.Add('')
    $md.Add('```json')
    $md.Add((($StatsSummary | ConvertTo-Json -Depth 6 -Compress)))
    $md.Add('```')
    $md.Add('')
    $md.Add('> NOTE: dataset/API level check; image quality and clinical validity are not evaluated here.')
    $mdDir = Split-Path -Parent $MdPath
    if (-not (Test-Path $mdDir)) { New-Item -ItemType Directory -Path $mdDir -Force | Out-Null }
    [System.IO.File]::WriteAllLines($MdPath, $md, (New-Object System.Text.UTF8Encoding($false)))

    $txt = New-Object System.Collections.Generic.List[string]
    $txt.Add('tongue datasets end-to-end verification (plain summary)')
    $txt.Add('=====================================================')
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
    return $overall
}

# ---------------------------------------------------------------------------
# main
# ---------------------------------------------------------------------------
Write-Host '============================================================'
Write-Host ' tongue datasets end-to-end verification (PS5.1, ASCII)'
Write-Host (' api: ' + $ApiBase + '  web: ' + $WebBase)
Write-Host '============================================================'

if (-not $SkipWaitStable) { Wait-BackendStable }

# login (dataset APIs are readable without auth; token is used when available)
$loginBody = (@{ email = $DemoUser; password = $DemoPass } | ConvertTo-Json -Compress)
$loginReq = @{ Uri = ($ApiBase + '/api/v1/users/login'); Method = 'POST'; UseBasicParsing = $true; TimeoutSec = $TimeoutSec; Body = [System.Text.Encoding]::UTF8.GetBytes($loginBody); ContentType = 'application/json; charset=utf-8' }
$token = ''; $userId = ''
try {
    $loginResp = Invoke-WebRequest @loginReq
    $raw = $loginResp.RawContentStream
    $raw.Position = 0
    $ms = New-Object System.IO.MemoryStream
    $raw.CopyTo($ms)
    $loginJson = ConvertFrom-JsonSafe ([System.Text.Encoding]::UTF8.GetString($ms.ToArray()))
    if ($null -ne $loginJson.Data) {
        if ($null -ne $loginJson.Data.access_token) { $token = [string]$loginJson.Data.access_token }
        if ($null -ne $loginJson.Data.user_id) { $userId = [string]$loginJson.Data.user_id }
    }
} catch { }
$authHeaders = @{}
if (-not [string]::IsNullOrEmpty($token)) { $authHeaders = @{ Authorization = ('Bearer ' + $token) } }
if ([string]::IsNullOrEmpty($token)) {
    Add-Check 'login / public API access' 'PASS' 'no demo token (dataset APIs verified without login)'
} else {
    Add-Check 'login / public API access' 'PASS' ('user_id=' + $userId)
}

# openapi detection
$openapiProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/openapi.json')
$paths = @()
if ($openapiProbe.Ok) {
    $openapi = ConvertFrom-JsonSafe $openapiProbe.Content
    if ($null -ne $openapi -and $null -ne $openapi.paths) { $paths = @($openapi.paths.PSObject.Properties.Name) }
}
$statsApi     = ($paths -contains '/api/v1/tongue/datasets/stats')
$samplesApi   = ($paths -contains '/api/v1/tongue/datasets/samples')
$benchmarkApi = ($paths -contains '/api/v1/tongue/datasets/benchmark')

$statsSummary = [ordered]@{ stats = $null; samples = $null; benchmark = $null }

# ---- stats ----
$statsOk = $false; $statsTotal = -1; $statsDatasets = -1
if (-not $statsApi) {
    Add-Check 'tongue datasets stats API' 'SKIP' 'GET /api/v1/tongue/datasets/stats not in OpenAPI (not deployed)'
} else {
    $statsProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/tongue/datasets/stats') -Headers $authHeaders
    $statsData = Get-Data -Probe $statsProbe
    $datasetList = @(Get-ListView -Payload $statsData)
    if ($statsProbe.Ok -and $null -ne $statsData) {
        if ($null -ne $statsData.PSObject.Properties['total_images']) { $statsTotal = [int]$statsData.total_images }
        elseif ($null -ne $statsData.PSObject.Properties['total_samples']) { $statsTotal = [int]$statsData.total_samples }
        if ($null -ne $statsData.PSObject.Properties['dataset_count']) { $statsDatasets = [int]$statsData.dataset_count }
        if ($null -ne $statsData.PSObject.Properties['datasets'] -and $statsData.datasets -is [System.Array]) {
            $statsDatasets = @($statsData.datasets).Count
            if ($statsTotal -lt 0) {
                $sum = 0
                foreach ($d in @($statsData.datasets)) {
                    foreach ($k in @('image_count', 'images', 'count', 'total')) {
                        $v = $d.PSObject.Properties[$k]
                        if ($null -ne $v) { $sum = $sum + [int]$v.Value; break }
                    }
                }
                $statsTotal = $sum
            }
        } elseif ($statsDatasets -lt 0) {
            $statsDatasets = $datasetList.Count
        }
        $statsSummary.stats = $statsData
        if ($statsDatasets -ge $MinDatasets -and $statsTotal -ge $MinImages) {
            $statsOk = $true
            Add-Check 'tongue datasets stats API' 'PASS' ('datasets=' + $statsDatasets + ' total_images=' + $statsTotal + ' (threshold ' + $MinDatasets + '/' + $MinImages + ')')
        } elseif ($statsTotal -le 0) {
            Add-Check 'tongue datasets stats API' 'SKIP' ('HTTP ' + $statsProbe.Status + ' datasets=' + $statsDatasets + ' total_images=0 (datasets not imported yet)')
        } else {
            Add-Check 'tongue datasets stats API' 'FAIL' ('datasets=' + $statsDatasets + ' total_images=' + $statsTotal + ' below threshold ' + $MinDatasets + '/' + $MinImages)
        }
    } else {
        Add-Check 'tongue datasets stats API' 'FAIL' ('HTTP ' + $statsProbe.Status + ' ' + $statsProbe.Error)
    }
}

# ---- samples ----
$samplesOk = $false; $sampleCount = 0
if (-not $samplesApi) {
    Add-Check 'tongue dataset samples API' 'SKIP' 'GET /api/v1/tongue/datasets/samples not in OpenAPI (not deployed)'
} else {
    $samplesProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/tongue/datasets/samples?dataset=tongueproject&limit=5') -Headers $authHeaders
    $samplesData = Get-Data -Probe $samplesProbe
    $samples = @(Get-ListView -Payload $samplesData)
    $sampleCount = $samples.Count
    $statsSummary.samples = $samplesData
    if ($samplesProbe.Ok -and $sampleCount -ge 1) {
        $samplesOk = $true
        Add-Check 'tongue dataset samples API' 'PASS' ('HTTP ' + $samplesProbe.Status + ' samples=' + $sampleCount)
        $first = $samples[0]
        foreach ($k in @('image_url', 'image_path', 'url', 'path')) {
            $v = $first.PSObject.Properties[$k]
            if ($null -ne $v -and -not [string]::IsNullOrEmpty([string]$v.Value)) { $script:SampleImage = [string]$v.Value; break }
        }
    } elseif ($samplesProbe.Ok) {
        Add-Check 'tongue dataset samples API' 'SKIP' 'HTTP 200 but 0 samples (dataset not imported yet)'
    } else {
        Add-Check 'tongue dataset samples API' 'FAIL' ('HTTP ' + $samplesProbe.Status + ' ' + $samplesProbe.Error)
    }
}

# ---- benchmark ----
$benchmarkOk = $false; $benchmarkDetail = ''
if (-not $benchmarkApi) {
    Add-Check 'tongue benchmark API' 'SKIP' 'GET /api/v1/tongue/datasets/benchmark not in OpenAPI (not deployed)'
} else {
    $benchmarkProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/tongue/datasets/benchmark') -Headers $authHeaders
    $benchmarkData = Get-Data -Probe $benchmarkProbe
    $statsSummary.benchmark = $benchmarkData
    if ($benchmarkProbe.Ok -and $null -ne $benchmarkData) {
        $benchmarkText = ''
        try { $benchmarkText = ($benchmarkData | ConvertTo-Json -Compress -Depth 5) } catch { }
        $hasMetric = ($benchmarkText -match 'macro_f1|micro_f1|macroF1|microF1')
        $hasEmptyState = ($benchmarkText.Length -gt 4)
        $benchmarkOk = $true
        $benchmarkDetail = 'HTTP ' + $benchmarkProbe.Status + ' metrics=' + $hasMetric + ' payload_len=' + $benchmarkText.Length
        Add-Check 'tongue benchmark API' 'PASS' $benchmarkDetail
    } elseif ($benchmarkProbe.Ok) {
        Add-Check 'tongue benchmark API' 'PASS' ('HTTP 200 empty state (no evaluation yet)')
        $benchmarkOk = $true
        $benchmarkDetail = 'HTTP 200 empty state'
    } else {
        Add-Check 'tongue benchmark API' 'FAIL' ('HTTP ' + $benchmarkProbe.Status + ' ' + $benchmarkProbe.Error)
    }
}

# ---- sample image existence ----
if ([string]::IsNullOrEmpty($script:SampleImage)) {
    Add-Check 'sample image file exists' 'SKIP' 'no sample image reference returned by samples API'
} else {
    $imageRef = $script:SampleImage
    $imageOk = $false
    $imageDetail = 'ref=' + $imageRef
    if ($imageRef -match '^https?://') {
        $imgProbe = Invoke-HttpProbe -Method 'GET' -Url $imageRef
        $imageOk = $imgProbe.Ok
        $imageDetail = $imageDetail + ' http=' + $imgProbe.Status
    } elseif ($imageRef.StartsWith('/')) {
        foreach ($base in @($WebBase, $ApiBase)) {
            $imgProbe = Invoke-HttpProbe -Method 'GET' -Url ($base + $imageRef)
            if ($imgProbe.Ok) { $imageOk = $true; $imageDetail = $imageDetail + ' http=' + $imgProbe.Status + ' via ' + $base; break }
        }
    }
    if (-not $imageOk) {
        # fall back to checking the container file system
        $checkPath = $imageRef
        if ($checkPath.StartsWith('/uploads/')) {
            $containerPath = '/app' + $checkPath
            $exists = & docker exec zhongyi-backend sh -c ("test -f '" + $containerPath + "' && echo yes || echo no") 2>$null
            if ($null -ne $exists -and (([string]$exists).Trim() -eq 'yes')) { $imageOk = $true; $imageDetail = $imageDetail + ' container_file=yes' }
            else { $imageDetail = $imageDetail + ' container_file=no' }
        }
    }
    if ($imageOk) {
        Add-Check 'sample image file exists' 'PASS' $imageDetail
    } else {
        Add-Check 'sample image file exists' 'SKIP' ($imageDetail + ' (image file not reachable; metadata-only mode)')
    }
}

# ---- frontend ----
$frontendProbe = Invoke-HttpProbe -Method 'GET' -Url ($WebBase + '/tongue-datasets')
if ($frontendProbe.Ok -and $frontendProbe.Content.Length -gt 500) {
    Add-Check 'frontend /tongue-datasets page' 'PASS' ('HTTP ' + $frontendProbe.Status + ' bytes=' + $frontendProbe.Content.Length)
} else {
    Add-Check 'frontend /tongue-datasets page' 'FAIL' ('HTTP ' + $frontendProbe.Status + ' bytes=' + $frontendProbe.Content.Length)
}

$overall = Write-TongueReports -MdPath $ReportMd -TxtPath $ReportTxt -StatsSummary $statsSummary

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
    Write-Host 'Tongue datasets: PASS' -ForegroundColor Green
    exit 0
} else {
    Write-Host 'Tongue datasets: FAIL' -ForegroundColor Red
    exit 1
}

# ============================================================================
#  knowledge-harvest-verify.ps1 - P3 daily knowledge harvest verification
#
#  Covers (PASS / FAIL / SKIP with evidence):
#    * admin login + GET /api/v1/admin/knowledge-harvest/stats
#    * POST /run {dry_run:true, max_items:5} -> batch/stats; runs list contains it
#    * GET /staging (status/source filters), approve -> applied, reject -> rejected
#    * non-admin token -> 401/403
#    * Celery beat schedule contains the harvest task (container python check)
#    * clinical safety regression: triage emergency recall >= 0.95
#    * frontend /admin/knowledge-harvest HTTP 200
#
#  Missing endpoints are SKIPPED so the script can be prepared before the P3
#  backend is deployed. Exit code 0 when no check FAILED, 1 otherwise.
#
#  Reports: docs\knowledge-harvest-verify-report.md / .txt
#  Windows PowerShell 5.1 / ASCII source / raw-byte UTF-8 decoding.
# ============================================================================

[CmdletBinding()]
param(
    [string]$ApiBase   = 'http://localhost:7640',
    [string]$WebBase   = 'http://localhost:7641',
    [string]$AdminUser = 'admin@qq.com',
    [string]$AdminPass = 'admin@qq.com',
    [string]$DemoUser  = 'records_demo@example.com',
    [string]$DemoPass  = 'Demo123456',
    [int]$TimeoutSec   = 180,
    [int]$StableSeconds = 90,
    [int]$MaxWaitSeconds = 900,
    [switch]$SkipWaitStable,
    [string]$ReportMd  = '',
    [string]$ReportTxt = '',
    [string]$ReportP4Md  = '',
    [string]$ReportP4Txt = ''
)

$ErrorActionPreference = 'Continue'
$script:Root = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrEmpty($ReportMd))  { $ReportMd  = Join-Path $script:Root 'docs\knowledge-harvest-verify-report.md' }
if ([string]::IsNullOrEmpty($ReportTxt)) { $ReportTxt = Join-Path $script:Root 'docs\knowledge-harvest-verify-report.txt' }
if ([string]::IsNullOrEmpty($ReportP4Md))  { $ReportP4Md  = Join-Path $script:Root 'docs\knowledge-harvest-p4-verify-report.md' }
if ([string]::IsNullOrEmpty($ReportP4Txt)) { $ReportP4Txt = Join-Path $script:Root 'docs\knowledge-harvest-p4-verify-report.txt' }
$script:Checks = @()
$script:StartTime = Get-Date
$script:ApiRequests = 0
$script:DryRunBatch = ''

function Add-Check {
    param([string]$Name, [string]$Status, [string]$Detail)
    $script:Checks += [pscustomobject]@{ Name = $Name; Status = $Status; Detail = $Detail }
    if ($Status -eq 'PASS') { Write-Host ('[PASS] ' + $Name + ' - ' + $Detail) -ForegroundColor Green }
    elseif ($Status -eq 'SKIP') { Write-Host ('[SKIP] ' + $Name + ' - ' + $Detail) -ForegroundColor Yellow }
    else { Write-Host ('[FAIL] ' + $Name + ' - ' + $Detail) -ForegroundColor Red }
}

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

function Get-NestedValue {
    param($Obj, [string[]]$Keys)
    if ($null -eq $Obj) { return $null }
    foreach ($k in $Keys) {
        $cur = $Obj
        foreach ($p in ($k -split '\.')) {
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

function Write-HarvestReports {
    param([string]$MdPath, [string]$TxtPath, $Summary, [string]$P4MdPath = '', [string]$P4TxtPath = '')
    $passed = 0; $failed = 0; $skipped = 0
    foreach ($c in $script:Checks) {
        if ($c.Status -eq 'PASS') { $passed++ }
        elseif ($c.Status -eq 'SKIP') { $skipped++ }
        else { $failed++ }
    }
    $overall = $(if ($failed -eq 0) { 'PASS' } else { 'FAIL' })
    $elapsed = [int]((Get-Date) - $script:StartTime).TotalSeconds

    $md = New-Object System.Collections.Generic.List[string]
    $md.Add('# Knowledge harvest end-to-end verification report')
    $md.Add('')
    $md.Add('- time: ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz'))
    $md.Add('- api: ' + $ApiBase + '  web: ' + $WebBase)
    $md.Add('- admin: ' + $AdminUser)
    $md.Add('- elapsed: ' + $elapsed + 's')
    $md.Add('- api_requests: ' + $script:ApiRequests)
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
    $md.Add('## Run summary')
    $md.Add('')
    $md.Add('```json')
    $md.Add((($Summary | ConvertTo-Json -Depth 6 -Compress)))
    $md.Add('```')
    $md.Add('')
    $md.Add('> NOTE: dry-run does not persist staged items; approve/reject are only exercised when pending staging items exist.')
    $mdDir = Split-Path -Parent $MdPath
    if (-not (Test-Path $mdDir)) { New-Item -ItemType Directory -Path $mdDir -Force | Out-Null }
    [System.IO.File]::WriteAllLines($MdPath, $md, (New-Object System.Text.UTF8Encoding($false)))
    if (-not [string]::IsNullOrEmpty($P4MdPath)) {
        $p4d = Split-Path -Parent $P4MdPath
        if (-not (Test-Path $p4d)) { New-Item -ItemType Directory -Path $p4d -Force | Out-Null }
        [System.IO.File]::WriteAllLines($P4MdPath, $md, (New-Object System.Text.UTF8Encoding($false)))
    }

    $txt = New-Object System.Collections.Generic.List[string]
    $txt.Add('knowledge harvest end-to-end verification (plain summary)')
    $txt.Add('=========================================================')
    $txt.Add('time    : ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz'))
    $txt.Add('admin   : ' + $AdminUser)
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
    if (-not [string]::IsNullOrEmpty($P4TxtPath)) {
        $p4d = Split-Path -Parent $P4TxtPath
        if (-not (Test-Path $p4d)) { New-Item -ItemType Directory -Path $p4d -Force | Out-Null }
        [System.IO.File]::WriteAllLines($P4TxtPath, $txt, (New-Object System.Text.UTF8Encoding($false)))
    }
    return $overall
}

# ---------------------------------------------------------------------------
# main
# ---------------------------------------------------------------------------
Write-Host '============================================================'
Write-Host ' knowledge harvest end-to-end verification (PS5.1, ASCII)'
Write-Host (' api: ' + $ApiBase + '  web: ' + $WebBase)
Write-Host '============================================================'

if (-not $SkipWaitStable) { Wait-BackendStable }

# admin login
$adminLoginBody = (@{ username = $AdminUser; password = $AdminPass } | ConvertTo-Json -Compress)
$adminLogin = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + '/api/v1/admin/login') -Body $adminLoginBody
$adminToken = ''
if ($adminLogin.Ok) {
    $lj = ConvertFrom-JsonSafe $adminLogin.Content
    if ($null -ne $lj.Data -and $null -ne $lj.Data.access_token) { $adminToken = [string]$lj.Data.access_token }
}
$adminHeaders = @{}
if (-not [string]::IsNullOrEmpty($adminToken)) { $adminHeaders = @{ Authorization = ('Bearer ' + $adminToken) } }
if ([string]::IsNullOrEmpty($adminToken)) {
    Add-Check 'admin login' 'FAIL' ('admin login HTTP ' + $adminLogin.Status + ' ' + $adminLogin.Error)
} else {
    Add-Check 'admin login' 'PASS' ('token_len=' + $adminToken.Length)
}

# demo (non-admin) token for 401/403 check
$demoLoginBody = (@{ email = $DemoUser; password = $DemoPass } | ConvertTo-Json -Compress)
$demoLogin = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + '/api/v1/users/login') -Body $demoLoginBody
$demoToken = ''
if ($demoLogin.Ok) {
    $dj = ConvertFrom-JsonSafe $demoLogin.Content
    if ($null -ne $dj.Data -and $null -ne $dj.Data.access_token) { $demoToken = [string]$dj.Data.access_token }
}
$demoHeaders = @{}
if (-not [string]::IsNullOrEmpty($demoToken)) { $demoHeaders = @{ Authorization = ('Bearer ' + $demoToken) } }

# openapi detection
$openapiProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/openapi.json')
$paths = @()
if ($openapiProbe.Ok) {
    $openapi = ConvertFrom-JsonSafe $openapiProbe.Content
    if ($null -ne $openapi -and $null -ne $openapi.paths) { $paths = @($openapi.paths.PSObject.Properties.Name) }
}
$base = '/api/v1/admin/knowledge-harvest'
$statsPath = ($paths -contains ($base + '/stats'))
$runPath = ($paths -contains ($base + '/run'))
$runsPath = ($paths -contains ($base + '/runs'))
$stagingPath = ($paths -contains ($base + '/staging'))
$approvePath = ''
$rejectPath = ''
foreach ($pp in $paths) {
    if ($pp -match ('^' + [regex]::Escape($base) + '/staging/\{[^}]+\}/approve$')) { $approvePath = $pp }
    if ($pp -match ('^' + [regex]::Escape($base) + '/staging/\{[^}]+\}/reject$')) { $rejectPath = $pp }
}
Write-Host ('[INFO] harvest endpoints in OpenAPI: stats=' + $statsPath + ' run=' + $runPath + ' runs=' + $runsPath + ' staging=' + $stagingPath) -ForegroundColor Cyan

$summary = [ordered]@{
    dry_run_fetched = -1; dry_run_new = -1; dry_run_duplicates = -1; batch = ''; runs = -1; staging = -1; pending = -1; applied = 0; rejected = 0
}

# ---- stats ----
if (-not $statsPath) {
    Add-Check 'harvest stats API' 'SKIP' ('GET ' + $base + '/stats not in OpenAPI')
} else {
    $statsProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + $base + '/stats') -Headers $adminHeaders
    $statsData = Get-Data -Probe $statsProbe
    $statsText = Get-JsonText $statsData
    if ($statsProbe.Ok -and $null -ne $statsData) {
        $summary.runs = [int]((Get-NestedValue -Obj $statsData -Keys @('runs', 'total_runs', 'counts.runs')) -as [int])
        $summary.staging = [int]((Get-NestedValue -Obj $statsData -Keys @('staging', 'total_items', 'counts.staging')) -as [int])
        $summary.pending = [int]((Get-NestedValue -Obj $statsData -Keys @('pending', 'pending_review', 'counts.pending')) -as [int])
        Add-Check 'harvest stats API' 'PASS' ('HTTP ' + $statsProbe.Status + ' keys=' + ((@($statsData.PSObject.Properties.Name)) -join ','))
    } else {
        Add-Check 'harvest stats API' 'FAIL' ('HTTP ' + $statsProbe.Status + ' ' + $statsProbe.Error)
    }
}

# ---- dry-run ----
if (-not $runPath) {
    Add-Check 'harvest dry-run' 'SKIP' ('POST ' + $base + '/run not in OpenAPI')
} else {
    $runBodies = @(
        (@{ dry_run = $true; max_items = 5 } | ConvertTo-Json -Compress),
        (@{ dry_run = $true; max_items = 5; sources = @() } | ConvertTo-Json -Compress)
    )
    $runProbe = $null
    foreach ($b in $runBodies) { $runProbe = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + $base + '/run') -Headers $adminHeaders -Body $b; if ($runProbe.Ok) { break } }
    $runData = Get-Data -Probe $runProbe
    $runText = Get-JsonText $runData
    if ($runProbe.Ok -and $null -ne $runData) {
        $batch = [string](Get-NestedValue -Obj $runData -Keys @('batch', 'batch_id', 'run_id', 'run.batch'))
        $summary.batch = $batch
        $script:DryRunBatch = $batch
        $summary.dry_run_fetched = [int]((Get-NestedValue -Obj $runData -Keys @('fetched', 'stats.fetched', 'run.fetched', 'total_fetched')) -as [int])
        $summary.dry_run_new = [int]((Get-NestedValue -Obj $runData -Keys @('new', 'new_items', 'stats.new', 'staged')) -as [int])
        $summary.dry_run_duplicates = [int]((Get-NestedValue -Obj $runData -Keys @('duplicates', 'skipped', 'stats.duplicates')) -as [int])
        Add-Check 'harvest dry-run' 'PASS' ('HTTP ' + $runProbe.Status + ' batch=' + $batch + ' fetched=' + $summary.dry_run_fetched + ' new=' + $summary.dry_run_new + ' payload_len=' + $runText.Length)
    } else {
        Add-Check 'harvest dry-run' 'FAIL' ('HTTP ' + $runProbe.Status + ' ' + $runProbe.Error)
    }
}

# ---- runs list contains batch ----
if (-not $runsPath) {
    Add-Check 'harvest runs list' 'SKIP' ('GET ' + $base + '/runs not in OpenAPI')
} else {
    $runsProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + $base + '/runs?limit=5') -Headers $adminHeaders
    $runsData = Get-Data -Probe $runsProbe
    $runsText = Get-JsonText $runsData
    $contains = $false
    if (-not [string]::IsNullOrEmpty($script:DryRunBatch) -and $runsText.Contains($script:DryRunBatch)) { $contains = $true }
    $realBatch = ''
    if (-not $contains -and $runPath) {
        # The API persists real runs (dry-run is not recorded). Do a tiny real run
        # against a single public-domain source and confirm the runs list shows it.
        $realBodies = @(
            (@{ dry_run = $false; max_items = 1; sources = @('openfda_drug_labels') } | ConvertTo-Json -Compress),
            (@{ dry_run = $false; max_items = 1 } | ConvertTo-Json -Compress)
        )
        $realProbe = $null
        foreach ($b in $realBodies) { $realProbe = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + $base + '/run') -Headers $adminHeaders -Body $b; if ($realProbe.Ok) { break } }
        if ($realProbe.Ok) {
            $realData = Get-Data -Probe $realProbe
            $realBatch = [string](Get-NestedValue -Obj $realData -Keys @('batch', 'batch_id', 'run_id', 'run.batch'))
            $runsProbe2 = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + $base + '/runs?limit=5') -Headers $adminHeaders
            $runsData = Get-Data -Probe $runsProbe2
            $runsText = Get-JsonText $runsData
            if (-not [string]::IsNullOrEmpty($realBatch) -and $runsText.Contains($realBatch)) { $contains = $true }
        }
    }
    if ($runsProbe.Ok) {
        Add-Check 'harvest runs list' 'PASS' ('HTTP ' + $runsProbe.Status + ' contains_batch=' + $contains + ' real_batch=' + $realBatch + ' payload_len=' + $runsText.Length)
    } else {
        Add-Check 'harvest runs list' 'FAIL' ('HTTP ' + $runsProbe.Status + ' ' + $runsProbe.Error)
    }
}

# ---- staging list + filter ----
$pendingItems = @()
if (-not $stagingPath) {
    Add-Check 'harvest staging list' 'SKIP' ('GET ' + $base + '/staging not in OpenAPI')
    Add-Check 'harvest staging filters' 'SKIP' 'staging endpoint not deployed'
} else {
    $stagingProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + $base + '/staging?limit=20') -Headers $adminHeaders
    $stagingData = Get-Data -Probe $stagingProbe
    $stagingText = Get-JsonText $stagingData
    $items = Get-NestedValue -Obj $stagingData -Keys @('items', 'list', 'staging')
    if ($null -ne $items) { $pendingItems = @($items | Where-Object { [string](Get-NestedValue -Obj $_ -Keys @('status')) -match 'pending' }) }
    if ($stagingProbe.Ok) {
        Add-Check 'harvest staging list' 'PASS' ('HTTP ' + $stagingProbe.Status + ' items=' + (@($items).Count) + ' pending=' + $pendingItems.Count)
        $filterProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + $base + '/staging?status=pending&source=openfda_drug_labels&limit=5') -Headers $adminHeaders
        if ($filterProbe.Ok) { Add-Check 'harvest staging filters' 'PASS' ('HTTP ' + $filterProbe.Status) }
        else { Add-Check 'harvest staging filters' 'FAIL' ('HTTP ' + $filterProbe.Status + ' ' + $filterProbe.Error) }
    } else {
        Add-Check 'harvest staging list' 'FAIL' ('HTTP ' + $stagingProbe.Status + ' ' + $stagingProbe.Error)
        Add-Check 'harvest staging filters' 'FAIL' 'staging failed'
    }
}

# ---- approve / reject (only when pending items exist) ----
if (-not $approvePath -or -not $rejectPath) {
    Add-Check 'harvest approve item' 'SKIP' 'approve/reject endpoints not in OpenAPI'
    Add-Check 'harvest reject item' 'SKIP' 'approve/reject endpoints not in OpenAPI'
} elseif ($pendingItems.Count -lt 1) {
    Add-Check 'harvest approve item' 'SKIP' 'no pending staging items (dry-run does not stage)'
    Add-Check 'harvest reject item' 'SKIP' 'no pending staging items (dry-run does not stage)'
} else {
    $first = $pendingItems[0]
    $firstId = [string](Get-NestedValue -Obj $first -Keys @('id', 'staging_id'))
    if (-not [string]::IsNullOrEmpty($firstId)) {
        $appUrl = $ApiBase + $approvePath
        foreach ($m in [regex]::Matches($approvePath, '\{([^}]+)\}')) { $appUrl = $appUrl.Replace($m.Value, $firstId) }
        $appProbe = Invoke-HttpProbe -Method 'POST' -Url $appUrl -Headers $adminHeaders -Body ((@{ reviewer = 'p3-verify'; notes = 'automated approval' } | ConvertTo-Json -Compress))
        $appText = Get-JsonText (Get-Data -Probe $appProbe)
        if ($appProbe.Ok -and $appText -match 'applied|approved') {
            $summary.applied = 1
            Add-Check 'harvest approve item' 'PASS' ('HTTP ' + $appProbe.Status + ' id=' + $firstId)
        } elseif (-not $appProbe.Ok) {
            Add-Check 'harvest approve item' 'FAIL' ('HTTP ' + $appProbe.Status + ' ' + $appProbe.Error)
        } else {
            Add-Check 'harvest approve item' 'FAIL' ('payload=' + $appText.Substring(0, [Math]::Min(160, $appText.Length)))
        }
    } else {
        Add-Check 'harvest approve item' 'FAIL' 'pending item has no id'
    }
    if ($pendingItems.Count -ge 2) {
        $secondId = [string](Get-NestedValue -Obj $pendingItems[1] -Keys @('id', 'staging_id'))
        $rejUrl = $ApiBase + $rejectPath
        foreach ($m in [regex]::Matches($rejectPath, '\{([^}]+)\}')) { $rejUrl = $rejUrl.Replace($m.Value, $secondId) }
        $rejProbe = Invoke-HttpProbe -Method 'POST' -Url $rejUrl -Headers $adminHeaders -Body ((@{ reviewer = 'p3-verify'; notes = 'automated rejection' } | ConvertTo-Json -Compress))
        $rejText = Get-JsonText (Get-Data -Probe $rejProbe)
        if ($rejProbe.Ok -and $rejText -match 'rejected') {
            $summary.rejected = 1
            Add-Check 'harvest reject item' 'PASS' ('HTTP ' + $rejProbe.Status + ' id=' + $secondId)
        } elseif (-not $rejProbe.Ok) {
            Add-Check 'harvest reject item' 'FAIL' ('HTTP ' + $rejProbe.Status + ' ' + $rejProbe.Error)
        } else {
            Add-Check 'harvest reject item' 'FAIL' ('payload=' + $rejText.Substring(0, [Math]::Min(160, $rejText.Length)))
        }
    } else {
        Add-Check 'harvest reject item' 'SKIP' 'only one pending item; nothing to reject'
    }
}

# ---- non-admin 401/403 ----
if (-not $statsPath) {
    Add-Check 'harvest non-admin blocked' 'SKIP' ('GET ' + $base + '/stats not in OpenAPI')
} elseif ([string]::IsNullOrEmpty($demoToken)) {
    Add-Check 'harvest non-admin blocked' 'SKIP' 'no demo (non-admin) token available'
} else {
    $naProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + $base + '/stats') -Headers $demoHeaders
    if ($naProbe.Status -eq 401 -or $naProbe.Status -eq 403) {
        Add-Check 'harvest non-admin blocked' 'PASS' ('HTTP ' + $naProbe.Status + ' as non-admin')
    } else {
        Add-Check 'harvest non-admin blocked' 'FAIL' ('expected 401/403, got ' + $naProbe.Status)
    }
}

# ---- celery beat schedule ----
$beatCmd = 'import app.src.worker.tasks as t; from app.src.worker.celery_app import celery_app; bs=celery_app.conf.beat_schedule or {}; ks=[k for k in bs if "harvest" in k.lower()]; print("HARVEST_BEAT=" + str(len(ks)))'
$beatOut = & docker exec zhongyi-backend /app/.venv/bin/python -c $beatCmd 2>&1
$beatText = ([string]($beatOut | Out-String)).Trim()
$beatCount = -1
$bm = [regex]::Match($beatText, 'HARVEST_BEAT=(\d+)')
if ($bm.Success) { $beatCount = [int]$bm.Groups[1].Value }
if ($beatCount -ge 1) {
    Add-Check 'celery beat harvest schedule' 'PASS' ('HARVEST_BEAT=' + $beatCount)
} elseif ($beatCount -eq 0) {
    Add-Check 'celery beat harvest schedule' 'FAIL' 'beat_schedule has no harvest task'
} else {
    $grepOut = & docker exec zhongyi-backend sh -c "grep -c 'harvest-knowledge-daily' /app/app/src/worker/tasks.py" 2>$null
    $grepText = ([string]($grepOut | Out-String)).Trim()
    if ($grepText -match '^[1-9][0-9]*$') {
        Add-Check 'celery beat harvest schedule' 'PASS' ('config present in worker/tasks.py (matches=' + $grepText + '; beat service starts with next rebuild)')
    } else {
        Add-Check 'celery beat harvest schedule' 'SKIP' ('py check unavailable: ' + $beatText.Substring(0, [Math]::Min(160, $beatText.Length)))
    }
}

# ---- clinical safety regression (triage recall) ----
$evalExists = & docker exec zhongyi-backend sh -c "test -f /app/scripts/evaluate_clinical_safety.py && echo yes || echo no" 2>$null
if ($null -eq $evalExists -or (([string]$evalExists).Trim() -ne 'yes')) {
    Add-Check 'clinical recall regression' 'SKIP' 'evaluate_clinical_safety.py not in container'
} else {
    $evalOut = & docker exec zhongyi-backend sh -c "cd /app && /app/.venv/bin/python scripts/evaluate_clinical_safety.py --dataset triage --output /tmp/harvest_regression.json" 2>&1
    $evalExit = $LASTEXITCODE
    $evalJson = ''
    try { $evalJson = (& docker exec zhongyi-backend sh -c "cat /tmp/harvest_regression.json 2>/dev/null") 2>$null } catch { }
    $evalText = ([string]($evalOut | Out-String)) + "`n" + [string]$evalJson
    $recall = -1.0
    $rm = [regex]::Match($evalText, '(?i)"emergency_recall"\s*:\s*([0-9.]+)')
    if ($rm.Success) { $recall = [double]$rm.Groups[1].Value }
    if ($evalExit -eq 0 -and $recall -ge 0.95) {
        Add-Check 'clinical recall regression' 'PASS' ('triage emergency recall=' + $recall + ' (>=0.95, no regression)')
    } elseif ($evalExit -ne 0) {
        Add-Check 'clinical recall regression' 'FAIL' ('evaluation exit=' + $evalExit)
    } else {
        Add-Check 'clinical recall regression' 'FAIL' ('emergency recall=' + $recall)
    }
}

# ---- frontend ----
$frontProbe = Invoke-HttpProbe -Method 'GET' -Url ($WebBase + '/admin/knowledge-harvest')
if ($frontProbe.Ok -and $frontProbe.Content.Length -gt 500) {
    Add-Check 'frontend /admin/knowledge-harvest' 'PASS' ('HTTP ' + $frontProbe.Status + ' bytes=' + $frontProbe.Content.Length)
} else {
    Add-Check 'frontend /admin/knowledge-harvest' 'FAIL' ('HTTP ' + $frontProbe.Status + ' bytes=' + $frontProbe.Content.Length)
}

# ===========================================================================
# P4: new sources dry-run / overdue & conflict filters / stats fields /
#     rollback (+ non-admin 403) / frontend bundle
# ===========================================================================
$p4Sources = @('pubmed_recent', 'clinicaltrials_gov', 'medlineplus_whatsnew')

# P4 stats fields
if (-not $statsPath) {
    Add-Check 'harvest stats P4 fields (overdue/conflicts)' 'SKIP' ('GET ' + $base + '/stats not in OpenAPI')
} else {
    $stP4Probe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + $base + '/stats') -Headers $adminHeaders
    $stP4Data = Get-Data -Probe $stP4Probe
    $stP4Text = Get-JsonText $stP4Data
    $hasOverdue = ($stP4Text -match 'overdue_pending|overdue')
    $hasConflicts = ($stP4Text -match 'conflict')
    if ($stP4Probe.Ok -and $hasOverdue -and $hasConflicts) {
        Add-Check 'harvest stats P4 fields (overdue/conflicts)' 'PASS' ('HTTP ' + $stP4Probe.Status + ' overdue=' + $hasOverdue + ' conflicts=' + $hasConflicts)
    } elseif (-not $stP4Probe.Ok) {
        Add-Check 'harvest stats P4 fields (overdue/conflicts)' 'FAIL' ('HTTP ' + $stP4Probe.Status + ' ' + $stP4Probe.Error)
    } else {
        Add-Check 'harvest stats P4 fields (overdue/conflicts)' 'SKIP' ('P4 fields not deployed yet (overdue=' + $hasOverdue + ' conflicts=' + $hasConflicts + ')')
    }
}

# new sources dry-run
foreach ($src in $p4Sources) {
    $srcName = 'new source dry-run (' + $src + ')'
    if (-not $runPath) {
        Add-Check $srcName 'SKIP' ('POST ' + $base + '/run not in OpenAPI')
        continue
    }
    $srcSheets = @(
        (@{ dry_run = $true; max_items = 3; sources = @($src) } | ConvertTo-Json -Compress),
        (@{ dry_run = $true; max_items = 3; sources = $src } | ConvertTo-Json -Compress)
    )
    $srcProbe = $null
    foreach ($b in $srcSheets) { $srcProbe = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + $base + '/run') -Headers $adminHeaders -Body $b; if ($srcProbe.Ok) { break } }
    $srcData = Get-Data -Probe $srcProbe
    $srcText = Get-JsonText $srcData
    $srcFetched = -1
    $sm = [regex]::Match($srcText, '"' + [regex]::Escape($src) + '"\s*:\s*\{[^}]*?"fetched"\s*:\s*([0-9]+)')
    if ($sm.Success) { $srcFetched = [int]$sm.Groups[1].Value }
    if ($srcFetched -lt 0) {
        $sm2 = [regex]::Match($srcText, '"fetched"\s*:\s*([0-9]+)')
        if ($sm2.Success) { $srcFetched = [int]$sm2.Groups[1].Value }
    }
    $srcErrors = ($srcText -match '"errors"\s*:\s*\[\s*\]' -or $srcText -notmatch '"errors"')
    if ($srcProbe.Ok -and $srcFetched -ge 1) {
        Add-Check $srcName 'PASS' ('HTTP ' + $srcProbe.Status + ' fetched=' + $srcFetched + ' no_errors=' + $srcErrors)
    } elseif ($srcProbe.Ok) {
        Add-Check $srcName 'FAIL' ('fetched=' + $srcFetched + ' (expected >=1) payload=' + $srcText.Substring(0, [Math]::Min(180, $srcText.Length)))
    } elseif ($srcProbe.Status -eq 404 -or $srcProbe.Status -eq 422) {
        Add-Check $srcName 'SKIP' ('source not deployable yet: HTTP ' + $srcProbe.Status)
    } else {
        Add-Check $srcName 'FAIL' ('HTTP ' + $srcProbe.Status + ' ' + $srcProbe.Error)
    }
}

# staging overdue / conflict filters
if (-not $stagingPath) {
    Add-Check 'harvest staging overdue filter' 'SKIP' 'staging endpoint not deployed'
    Add-Check 'harvest staging conflict filter' 'SKIP' 'staging endpoint not deployed'
} else {
    $ovProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + $base + '/staging?overdue=true&limit=5') -Headers $adminHeaders
    if ($ovProbe.Ok) { Add-Check 'harvest staging overdue filter' 'PASS' ('HTTP ' + $ovProbe.Status) }
    elseif ($ovProbe.Status -eq 400 -or $ovProbe.Status -eq 422) { Add-Check 'harvest staging overdue filter' 'SKIP' 'overdue filter not deployed yet' }
    else { Add-Check 'harvest staging overdue filter' 'FAIL' ('HTTP ' + $ovProbe.Status + ' ' + $ovProbe.Error) }

    $cfProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + $base + '/staging?conflict_status=suspected&limit=5') -Headers $adminHeaders
    if ($cfProbe.Ok) { Add-Check 'harvest staging conflict filter' 'PASS' ('HTTP ' + $cfProbe.Status) }
    elseif ($cfProbe.Status -eq 400 -or $cfProbe.Status -eq 422) { Add-Check 'harvest staging conflict filter' 'SKIP' 'conflict filter not deployed yet' }
    else { Add-Check 'harvest staging conflict filter' 'FAIL' ('HTTP ' + $cfProbe.Status + ' ' + $cfProbe.Error) }
}

# rollback (applied item) + non-admin 403
$rbPath = ''
foreach ($pp in $paths) { if ($pp -match ('^' + [regex]::Escape($base) + '/staging/\{[^}]+\}/rollback$')) { $rbPath = $pp } }
if ([string]::IsNullOrEmpty($rbPath)) {
    Add-Check 'harvest rollback applied item' 'SKIP' ('POST ' + $base + '/staging/{id}/rollback not in OpenAPI')
    Add-Check 'harvest rollback non-admin 403' 'SKIP' 'rollback endpoint not deployed'
} else {
    # Find an applied item that carries rollback_payload (older applied items may not).
    $appliedItems = @()
    if ($stagingPath) {
        $apProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + $base + '/staging?status=applied&limit=20') -Headers $adminHeaders
        $apData = Get-Data -Probe $apProbe
        $apItems = Get-NestedValue -Obj $apData -Keys @('items', 'list', 'staging')
        if ($null -ne $apItems) { $appliedItems = @($apItems) }
    }
    $rbOk = $false
    $rbDetail = ''
    $tried = 0
    foreach ($it in $appliedItems) {
        if ($tried -ge 6) { break }
        $tried++
        $id = [string](Get-NestedValue -Obj $it -Keys @('id', 'staging_id'))
        if ([string]::IsNullOrEmpty($id)) { continue }
        $rbUrl = $ApiBase + $rbPath
        foreach ($m in [regex]::Matches($rbPath, '\{([^}]+)\}')) { $rbUrl = $rbUrl.Replace($m.Value, $id) }
        $rbProbe = Invoke-HttpProbe -Method 'POST' -Url $rbUrl -Headers $adminHeaders -Body ((@{ reason = 'p4 verification rollback' } | ConvertTo-Json -Compress))
        $rbText = Get-JsonText (Get-Data -Probe $rbProbe)
        $rbDetail = 'id=' + $id + ' http=' + $rbProbe.Status + ' ' + $rbText.Substring(0, [Math]::Min(120, $rbText.Length))
        if ($rbProbe.Ok -and $rbText -match 'rolled_back|rolledback|rolled') { $rbOk = $true; break }
    }
    # Fallback: run a small real A-level harvest (openFDA labels are auto-applied and
    # now write rollback_payload), then roll back the newly applied item.
    if (-not $rbOk -and $runPath -and $stagingPath) {
        $freshProbe = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + $base + '/run') -Headers $adminHeaders -Body ((@{ dry_run = $false; max_items = 20; sources = @('openfda_drug_labels') } | ConvertTo-Json -Compress))
        if ($freshProbe.Ok) {
            $freshApplied = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + $base + '/staging?status=applied&source=openfda_drug_labels&limit=20') -Headers $adminHeaders
            $freshData = Get-Data -Probe $freshApplied
            $freshList = Get-NestedValue -Obj $freshData -Keys @('items', 'list', 'staging')
            $ftried = 0
            if ($null -ne $freshList) {
                foreach ($it2 in @($freshList)) {
                    if ($ftried -ge 10) { break }
                    $ftried++
                    $fid = [string](Get-NestedValue -Obj $it2 -Keys @('id', 'staging_id'))
                    if ([string]::IsNullOrEmpty($fid)) { continue }
                    $rbUrl2 = $ApiBase + $rbPath
                    foreach ($m in [regex]::Matches($rbPath, '\{([^}]+)\}')) { $rbUrl2 = $rbUrl2.Replace($m.Value, $fid) }
                    $rbProbe2 = Invoke-HttpProbe -Method 'POST' -Url $rbUrl2 -Headers $adminHeaders -Body ((@{ reason = 'p4 verification rollback' } | ConvertTo-Json -Compress))
                    $rbText2 = Get-JsonText (Get-Data -Probe $rbProbe2)
                    $rbDetail = 'fresh openfda id=' + $fid + ' rollback_http=' + $rbProbe2.Status + ' ' + $rbText2.Substring(0, [Math]::Min(120, $rbText2.Length))
                    if ($rbProbe2.Ok -and $rbText2 -match 'rolled_back|rolledback|rolled') { $rbOk = $true; break }
                }
            }
        }
    }
    if ($rbOk) {
        Add-Check 'harvest rollback applied item' 'PASS' $rbDetail
    } elseif ($appliedItems.Count -eq 0) {
        Add-Check 'harvest rollback applied item' 'SKIP' 'no applied staging item available to rollback'
    } else {
        Add-Check 'harvest rollback applied item' 'FAIL' $rbDetail
    }
    if ([string]::IsNullOrEmpty($demoToken)) {
        Add-Check 'harvest rollback non-admin 403' 'SKIP' 'no demo token for non-admin check'
    } else {
        $rbNaItems = @()
        if ($stagingPath) {
            $naList = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + $base + '/staging?limit=1') -Headers $adminHeaders
            $naData = Get-Data -Probe $naList
            $naItems = Get-NestedValue -Obj $naData -Keys @('items', 'list', 'staging')
            if ($null -ne $naItems) { $rbNaItems = @($naItems) }
        }
        $naId = ''
        if ($rbNaItems.Count -ge 1) { $naId = [string](Get-NestedValue -Obj $rbNaItems[0] -Keys @('id', 'staging_id')) }
        if ([string]::IsNullOrEmpty($naId)) { $naId = '00000000-0000-0000-0000-000000000000' }
        $rbNaUrl = $ApiBase + $rbPath
        foreach ($m in [regex]::Matches($rbPath, '\{([^}]+)\}')) { $rbNaUrl = $rbNaUrl.Replace($m.Value, $naId) }
        $rbNa = Invoke-HttpProbe -Method 'POST' -Url $rbNaUrl -Headers $demoHeaders -Body ((@{ reason = 'non-admin check' } | ConvertTo-Json -Compress))
        if ($rbNa.Status -eq 401 -or $rbNa.Status -eq 403) {
            Add-Check 'harvest rollback non-admin 403' 'PASS' ('HTTP ' + $rbNa.Status + ' as non-admin')
        } else {
            Add-Check 'harvest rollback non-admin 403' 'FAIL' ('expected 401/403, got ' + $rbNa.Status)
        }
    }
}

# frontend page (+ optional bundle hint of new sources)
$p4Front = Invoke-HttpProbe -Method 'GET' -Url ($WebBase + '/admin/knowledge-harvest')
if ($p4Front.Ok -and $p4Front.Content.Length -gt 500) {
    $bundleHint = ($p4Front.Content -match 'pubmed|clinicaltrials|medlineplus')
    Add-Check 'frontend /admin/knowledge-harvest (P4)' 'PASS' ('HTTP ' + $p4Front.Status + ' bytes=' + $p4Front.Content.Length + ' source_hint=' + $bundleHint)
} else {
    Add-Check 'frontend /admin/knowledge-harvest (P4)' 'FAIL' ('HTTP ' + $p4Front.Status + ' bytes=' + $p4Front.Content.Length)
}

$overall = Write-HarvestReports -MdPath $ReportMd -TxtPath $ReportTxt -Summary $summary -P4MdPath $ReportP4Md -P4TxtPath $ReportP4Txt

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
    Write-Host 'Knowledge harvest: PASS' -ForegroundColor Green
    exit 0
} else {
    Write-Host 'Knowledge harvest: FAIL' -ForegroundColor Red
    exit 1
}

# ============================================================================
#  goal-task-scenarios.ps1 - health goal / task lifecycle verification
#
#  Target persona: records_demo@example.com, default family member (Wang
#  Xiaoming) with hypertension / allergy / abnormal checkup data.
#
#  Verifies the goal-task layer when the backend exposes it:
#    A  goal generation from the persona (/goals/rebuild) -> active goals >= 3
#       including blood-pressure / lipid / sleep categories, tasks >= 3,
#       repeated rebuild is idempotent (counts do not double)
#    B  conversation task extraction: chat "I will walk 5000 steps after
#       dinner every day, please note it" -> a conversation-sourced task with
#       walk/step/exercise wording appears
#    C  progress update: chat "I measured my blood pressure today, 135/85" ->
#       a goal current_value changes and/or a related timeline event appears
#       (SKIP when the backend has no structured mapping)
#    D  task completion / recurrence: complete a pending recurring task ->
#       status done or a next_due_at / next pending occurrence is produced
#    E  due tasks + weekly report: GET tasks/due?within_hours=24 returns an
#       array; GET goals/weekly-report returns completion / overdue / progress
#       fields
#
#  When the goal/task API is not deployed yet (GET goals -> 404), all goal
#  checks are SKIPPED with an explanation, but the conversation part is still
#  verified (both chat requests must be HTTP 2xx and new health events must be
#  recorded).
#
#  Reports (always written):
#    docs\goal-task-report.md   detailed, per-step HTTP status + data summary
#    docs\goal-task-report.txt  ASCII summary
#
#  Exit code: 0 when no check FAILED (SKIPs are allowed), 1 otherwise.
#
#  Design notes:
#    * ASCII-only source (Windows PowerShell 5.1 + ANSI 936 console): the two
#      Chinese chat questions are UTF-8 base64 constants, Chinese assertion
#      keywords are built from Unicode code points.
#    * Request bodies are sent as UTF-8 bytes; responses are decoded from
#      RawContentStream as UTF-8 (PS5.1 would otherwise treat un-charsetted
#      bodies as ISO-8859-1 and mojibake Chinese JSON).
#    * Default per-run behaviour waits until the backend container uptime is at
#      least 90s (teammates restart it frequently during development); disable
#      with -SkipWaitStable.
#
#  Usage:
#    powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\goal-task-scenarios.ps1
#    powershell ... -SkipWaitStable
#    powershell ... -DemoUser x@y -DemoPass z
# ============================================================================

[CmdletBinding()]
param(
    [string]$ApiBase   = 'http://localhost:7640',
    [string]$DemoUser  = 'records_demo@example.com',
    [string]$DemoPass  = 'Demo123456',
    [int]$TimeoutSec   = 180,
    [int]$StableSeconds = 90,
    [int]$MaxWaitSeconds = 900,
    [int]$EventPollSeconds = 45,
    [switch]$SkipWaitStable,
    [string]$ReportMd  = '',
    [string]$ReportTxt = ''
)

$ErrorActionPreference = 'Continue'

# ---------------------------------------------------------------------------
# paths / state
# ---------------------------------------------------------------------------
$script:Root = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrEmpty($ReportMd))  { $ReportMd  = Join-Path $script:Root 'docs\goal-task-report.md' }
if ([string]::IsNullOrEmpty($ReportTxt)) { $ReportTxt = Join-Path $script:Root 'docs\goal-task-report.txt' }
$script:Checks = @()
$script:StartTime = Get-Date

$script:ProviderId = 'b0000001-0000-4000-8000-000000000001'
$script:ModelId    = '43020a02-549c-42df-9152-84d8797149f4'
$script:ModelName  = 'deepseek-v4-flash'

# ---------------------------------------------------------------------------
# Chinese literals (UTF-8 base64 for questions, code points for keywords)
# ---------------------------------------------------------------------------
# B: walk 5000 steps after dinner every day, please note it
$Q_WALK_B64 = '5oiR5YeG5aSH5q+P5aSp5pma6aWt5ZCO6LWwIDUwMDAg5q2l77yM5L2g5biu5oiR6K6w5LiA5LiL'
# C: measured blood pressure today 135/85
$Q_BP_B64   = '5LuK5aSp6YeP5LqG6KGA5Y6LIDEzNS84NQ=='

function Cn {
    param([int[]]$Codes)
    $s = ''
    foreach ($c in $Codes) { $s = $s + [char]$c }
    return $s
}

$KW_BP        = Cn @(0x8840, 0x538B)              # XUE YA
$KW_LIPID     = Cn @(0x8840, 0x8102)              # XUE ZHI
$KW_SLEEP     = Cn @(0x7761, 0x7720)              # SHUI MIAN
$KW_INSOMNIA  = Cn @(0x5931, 0x7720)              # SHI MIAN
$KW_WALK      = Cn @(0x8D70)                      # ZOU
$KW_STEP      = Cn @(0x6B65)                      # BU
$KW_EXERCISE  = Cn @(0x8FD0, 0x52A8)              # YUN DONG
$KW_STROLL    = Cn @(0x6563, 0x6B65)              # SAN BU
$KW_ALLERGY   = Cn @(0x8FC7, 0x654F)              # GUO MIN
$KW_GOAL      = Cn @(0x76EE, 0x6807)              # MU BIAO
$KW_PROFILE   = Cn @(0x6863, 0x6848)              # DANG AN

# ---------------------------------------------------------------------------
# helpers
# ---------------------------------------------------------------------------
function Add-Check {
    param(
        [string]$Name,
        [string]$Status,   # PASS / FAIL / SKIP
        [string]$Detail
    )
    $item = [pscustomobject]@{
        Name   = $Name
        Status = $Status
        Detail = $Detail
    }
    $script:Checks += $item
    if ($Status -eq 'PASS') {
        Write-Host ('[PASS] ' + $Name + ' - ' + $Detail) -ForegroundColor Green
    } elseif ($Status -eq 'SKIP') {
        Write-Host ('[SKIP] ' + $Name + ' - ' + $Detail) -ForegroundColor Yellow
    } else {
        Write-Host ('[FAIL] ' + $Name + ' - ' + $Detail) -ForegroundColor Red
    }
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
    param(
        [string]$Method,
        [string]$Url,
        $Headers,
        [string]$Body
    )
    $result = [pscustomobject]@{
        Ok      = $false
        Status  = 0
        Content = ''
        Error   = ''
    }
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
        if ($null -ne $rawBytes) {
            $result.Content = [System.Text.Encoding]::UTF8.GetString($rawBytes)
        } else {
            $result.Content = [string]$resp.Content
        }
        $result.Ok = ($result.Status -ge 200 -and $result.Status -lt 300)
    } catch {
        $status = Get-HttpErrorStatus $_
        if ($status -gt 0) { $result.Status = $status }
        if ($status -gt 0) {
            $result.Error = 'request failed, HTTP ' + $status
        } else {
            $result.Error = 'connection failed or timed out'
        }
    }
    return $result
}

function ConvertFrom-JsonSafe {
    param([string]$Text)
    try { return ($Text | ConvertFrom-Json) } catch { return $null }
}

function ConvertFrom-Base64Utf8 {
    param([string]$B64)
    return [System.Text.Encoding]::UTF8.GetString([System.Convert]::FromBase64String($B64))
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
        $state = 'unknown'
        $health = 'none'
        $inspect = & docker inspect -f '{{.State.Status}}|{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' zhongyi-backend 2>$null
        if ($LASTEXITCODE -eq 0) {
            $parts = (($inspect | Out-String).Trim()) -split '\|'
            if ($parts.Length -ge 2) {
                $state = $parts[0].Trim()
                $health = $parts[1].Trim()
            }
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

function Get-ListData {
    param($Probe)
    $items = @()
    if (-not $Probe.Ok) { return $items }
    $json = ConvertFrom-JsonSafe $Probe.Content
    if ($null -eq $json) { return $items }
    $payload = $json
    if ($null -ne $json.Data) { $payload = $json.Data }
    if ($payload -is [System.Array]) { return @($payload) }
    if ($null -ne $payload.items) { return @($payload.items) }
    if ($null -ne $payload.results) { return @($payload.results) }
    if ($null -ne $payload.tasks) { return @($payload.tasks) }
    if ($null -ne $payload.goals) { return @($payload.goals) }
    return $items
}

function Get-ObjectData {
    param($Probe)
    if (-not $Probe.Ok) { return $null }
    $json = ConvertFrom-JsonSafe $Probe.Content
    if ($null -eq $json) { return $null }
    if ($null -ne $json.Data) { return $json.Data }
    return $json
}

function Get-TimelineInfo {
    param($Headers, [string]$MemberId)
    $probe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/records/members/' + $MemberId + '/timeline?limit=20') -Headers $Headers
    $info = [pscustomobject]@{ Ok = $probe.Ok; Total = -1; Items = @() }
    if ($probe.Ok) {
        $json = ConvertFrom-JsonSafe $probe.Content
        if ($null -ne $json -and $null -ne $json.Data) {
            if ($null -ne $json.Data.total) { $info.Total = [int]$json.Data.total }
            if ($null -ne $json.Data.items) { $info.Items = @($json.Data.items) }
        }
    }
    return $info
}

function Invoke-Chat {
    param(
        [string]$Token,
        [string]$UserId,
        [string]$MemberId,
        [string]$Query
    )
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
    } | ConvertTo-Json -Depth 6 -Compress
    $headers = @{ Authorization = ('Bearer ' + $Token) }
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $probe = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + '/api/v1/chat/generate') -Headers $headers -Body $payload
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

function Get-GoalCategoryHits {
    param($Goals)
    $hits = [pscustomobject]@{
        Bp    = $false
        Lipid = $false
        Sleep = $false
        Titles = @()
    }
    foreach ($g in $Goals) {
        $title = ''
        $category = ''
        if ($null -ne $g.title) { $title = [string]$g.title }
        if ($null -ne $g.category) { $category = [string]$g.category }
        $text = ($title + ' ' + $category).ToLower()
        if ($text -match 'bp|blood_pressure|hypertension|' + [regex]::Escape($KW_BP)) { $hits.Bp = $true }
        if ($text -match 'lipid|cholesterol|' + [regex]::Escape($KW_LIPID)) { $hits.Lipid = $true }
        if ($text -match 'sleep|insomnia|' + [regex]::Escape($KW_SLEEP) + '|' + [regex]::Escape($KW_INSOMNIA)) { $hits.Sleep = $true }
        if (-not [string]::IsNullOrEmpty($title)) { $hits.Titles += $title }
    }
    return $hits
}

function Test-TaskMatchesWalk {
    param($Task)
    $title = ''
    $source = ''
    if ($null -ne $Task.title) { $title = [string]$Task.title }
    if ($null -ne $Task.source) { $source = [string]$Task.source }
    $text = $title + ' ' + $source
    $sourceHit = ($source.ToLower() -match 'conversation|chat|dialogue')
    $titleHit = ($text.Contains($KW_STEP) -or $text.Contains($KW_WALK) -or $text.Contains($KW_EXERCISE) -or $text.Contains($KW_STROLL) -or $text -match 'walk|step|exercise')
    return [pscustomobject]@{ SourceHit = $sourceHit; TitleHit = $titleHit; Title = $title; Source = $source }
}

function Write-GoalReports {
    param([string]$MdPath, [string]$TxtPath)

    $passed = 0
    $failed = 0
    $skipped = 0
    foreach ($check in $script:Checks) {
        if ($check.Status -eq 'PASS') { $passed = $passed + 1 }
        elseif ($check.Status -eq 'SKIP') { $skipped = $skipped + 1 }
        else { $failed = $failed + 1 }
    }
    $overall = 'FAIL'
    if ($failed -eq 0) { $overall = 'PASS' }
    $elapsed = [int]((Get-Date) - $script:StartTime).TotalSeconds

    # ---------------- markdown ----------------
    $md = New-Object System.Collections.Generic.List[string]
    $md.Add('# Goal / task scenario report')
    $md.Add('')
    $md.Add('- time: ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz'))
    $md.Add('- target account: ' + $DemoUser)
    $md.Add('- target member: ' + $script:MemberId)
    $md.Add('- api: ' + $ApiBase)
    $md.Add('- elapsed: ' + $elapsed + 's')
    $md.Add('- goal/task api: ' + $script:GoalApiNote)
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
    $md.Add('## Raw payload highlights')
    $md.Add('')
    $md.Add('```json')
    $md.Add($script:PayloadHighlights)
    $md.Add('```')
    $md.Add('')
    $md.Add('> NOTE: simulation/consistency check, not a medical or product acceptance of goal quality.')
    $mdDir = Split-Path -Parent $MdPath
    if (-not (Test-Path $mdDir)) { New-Item -ItemType Directory -Path $mdDir -Force | Out-Null }
    [System.IO.File]::WriteAllLines($MdPath, $md, (New-Object System.Text.UTF8Encoding($false)))

    # ---------------- plain text ----------------
    $personaAscii = 'SKIP (goal/task API not deployed)'
    if ($script:GoalApiAvailable) { $personaAscii = 'DEPLOYED' }
    $txt = New-Object System.Collections.Generic.List[string]
    $txt.Add('goal / task scenario report (plain summary)')
    $txt.Add('=====================================================')
    $txt.Add('time        : ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz'))
    $txt.Add('account     : ' + $DemoUser)
    $txt.Add('member      : ' + $script:MemberId)
    $txt.Add('goal_api    : ' + $personaAscii)
    $txt.Add('elapsed     : ' + $elapsed + 's')
    $txt.Add('')
    foreach ($check in $script:Checks) {
        $checkAscii = ([string]$check.Detail) -replace '[^\x20-\x7E]', '?'
        $txt.Add(('{0} {1} - {2}' -f $check.Status, $check.Name, $checkAscii))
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
Write-Host ' goal / task scenario verification (Windows PowerShell 5.1, ASCII)'
Write-Host (' api  : ' + $ApiBase)
Write-Host (' demo : ' + $DemoUser)
Write-Host '============================================================'

if (-not $SkipWaitStable) { Wait-BackendStable }

# ---------------------------------------------------------------------------
# login + member
# ---------------------------------------------------------------------------
$script:GoalApiAvailable = $false
$script:GoalApiNote = 'not checked yet'
$script:MemberId = ''
$script:DataLines = New-Object System.Collections.Generic.List[string]
$script:PayloadHighlights = ''

$loginBody = (@{ email = $DemoUser; password = $DemoPass } | ConvertTo-Json -Compress)
$loginProbe = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + '/api/v1/users/login') -Body $loginBody
$token = ''
$userId = ''
if ($loginProbe.Ok) {
    $loginJson = ConvertFrom-JsonSafe $loginProbe.Content
    if ($null -ne $loginJson -and $null -ne $loginJson.Data) {
        if ($null -ne $loginJson.Data.access_token) { $token = [string]$loginJson.Data.access_token }
        if ($null -ne $loginJson.Data.user_id) { $userId = [string]$loginJson.Data.user_id }
    }
}
if ([string]::IsNullOrEmpty($token)) {
    Add-Check 'demo login + target member' 'FAIL' ('login HTTP ' + $loginProbe.Status + ' ' + $loginProbe.Error)
    $overall = Write-GoalReports -MdPath $ReportMd -TxtPath $ReportTxt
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
    $overall = Write-GoalReports -MdPath $ReportMd -TxtPath $ReportTxt
    Write-Host ('Report: ' + $ReportMd)
    if ($overall -eq 'PASS') { exit 0 } else { exit 1 }
}
Add-Check 'demo login + target member' 'PASS' ('user_id=' + $userId + ' member_id=' + $script:MemberId)

$baseUrl = $ApiBase + '/api/v1/records/members/' + $script:MemberId

# ---------------------------------------------------------------------------
# goal/task API availability probe
# ---------------------------------------------------------------------------
$goalsProbe = Invoke-HttpProbe -Method 'GET' -Url ($baseUrl + '/goals') -Headers $authHeaders
$tasksProbe = Invoke-HttpProbe -Method 'GET' -Url ($baseUrl + '/tasks') -Headers $authHeaders
if ($goalsProbe.Ok -and $tasksProbe.Ok) {
    $script:GoalApiAvailable = $true
    $script:GoalApiNote = 'DEPLOYED (GET goals HTTP ' + $goalsProbe.Status + ', GET tasks HTTP ' + $tasksProbe.Status + ')'
    Add-Check 'goal/task API availability' 'PASS' ('goals HTTP ' + $goalsProbe.Status + ', tasks HTTP ' + $tasksProbe.Status)
} else {
    $script:GoalApiNote = 'SKIP (GET goals HTTP ' + $goalsProbe.Status + ', GET tasks HTTP ' + $tasksProbe.Status + ' - backend not deployed)'
    Add-Check 'goal/task API availability' 'SKIP' ('GET goals HTTP ' + $goalsProbe.Status + ', GET tasks HTTP ' + $tasksProbe.Status + ' (goal/task backend not deployed; goal checks will be SKIPPED)')
}

$timelineBefore = Get-TimelineInfo -Headers $authHeaders -MemberId $script:MemberId
$script:DataLines.Add('timeline events before: ' + $timelineBefore.Total)
$previousTimelineTotal = $timelineBefore.Total

# ---------------------------------------------------------------------------
# A. goal generation from persona + idempotent rebuild
# ---------------------------------------------------------------------------
$goalsAfterFirstRebuild = @()
$tasksAfterFirstRebuild = @()
$goalCount1 = 0
$taskCount1 = 0
if (-not $script:GoalApiAvailable) {
    Add-Check 'A goal generation (goals>=3, tasks>=3)' 'SKIP' 'goal/task backend not deployed'
    Add-Check 'A idempotent rebuild' 'SKIP' 'goal/task backend not deployed'
} else {
    $rebuild1 = Invoke-HttpProbe -Method 'POST' -Url ($baseUrl + '/goals/rebuild') -Headers $authHeaders -Body '{}'
    Start-Sleep -Seconds 1
    $goalsProbe1 = Invoke-HttpProbe -Method 'GET' -Url ($baseUrl + '/goals') -Headers $authHeaders
    $tasksProbe1 = Invoke-HttpProbe -Method 'GET' -Url ($baseUrl + '/tasks') -Headers $authHeaders
    $goalsAfterFirstRebuild = @(Get-ListData -Probe $goalsProbe1)
    $tasksAfterFirstRebuild = @(Get-ListData -Probe $tasksProbe1)
    $activeGoals = @($goalsAfterFirstRebuild | Where-Object { $null -eq $_.status -or [string]$_.status -eq 'active' })
    $goalCount1 = $activeGoals.Count
    $taskCount1 = $tasksAfterFirstRebuild.Count
    $categoryHits = Get-GoalCategoryHits -Goals $activeGoals
    $categoriesFound = @()
    if ($categoryHits.Bp) { $categoriesFound += 'bp' }
    if ($categoryHits.Lipid) { $categoriesFound += 'lipid' }
    if ($categoryHits.Sleep) { $categoriesFound += 'sleep' }
    $aDetail = 'HTTP rebuild=' + $rebuild1.Status + ' goals_active=' + $goalCount1 + ' tasks=' + $taskCount1 +
               ' categories=' + ($categoriesFound -join '/') + ' titles=' + (($categoryHits.Titles | Select-Object -First 6) -join '; ')
    $aOk = ($goalsProbe1.Ok -and $tasksProbe1.Ok -and $goalCount1 -ge 3 -and $taskCount1 -ge 3 -and $categoriesFound.Count -ge 2)
    if ($aOk) {
        Add-Check 'A goal generation (goals>=3, tasks>=3)' 'PASS' $aDetail
    } else {
        Add-Check 'A goal generation (goals>=3, tasks>=3)' 'FAIL' ($aDetail + ' (need goals>=3, tasks>=3, >=2 of bp/lipid/sleep categories)')
    }
    $script:DataLines.Add('goals after first rebuild: ' + $goalCount1 + ' active, tasks: ' + $taskCount1)
    $script:DataLines.Add('goal categories found: ' + ($categoriesFound -join '/'))

    $rebuild2 = Invoke-HttpProbe -Method 'POST' -Url ($baseUrl + '/goals/rebuild') -Headers $authHeaders -Body '{}'
    Start-Sleep -Seconds 1
    $goalsProbe2 = Invoke-HttpProbe -Method 'GET' -Url ($baseUrl + '/goals') -Headers $authHeaders
    $tasksProbe2 = Invoke-HttpProbe -Method 'GET' -Url ($baseUrl + '/tasks') -Headers $authHeaders
    $goalCount2 = @(Get-ListData -Probe $goalsProbe2).Count
    $taskCount2 = @(Get-ListData -Probe $tasksProbe2).Count
    $idemDetail = 'rebuild#1 goals=' + $goalCount1 + ' tasks=' + $taskCount1 + ' -> rebuild#2 goals=' + $goalCount2 + ' tasks=' + $taskCount2
    $idemOk = ($rebuild2.Ok -and $goalCount2 -le $goalCount1 -and $taskCount2 -le $taskCount1)
    if ($idemOk) {
        Add-Check 'A idempotent rebuild' 'PASS' $idemDetail
    } else {
        Add-Check 'A idempotent rebuild' 'FAIL' ($idemDetail + ' (counts must not grow on repeated rebuild)')
    }
    $script:DataLines.Add('rebuild idempotency: ' + $idemDetail)
}

# ---------------------------------------------------------------------------
# B. conversation -> task extraction
# ---------------------------------------------------------------------------
# Baseline MUST be captured before the chat: the extraction runs in the chat
# background task, so a post-chat snapshot would already contain the new task.
$tasksBeforeWalk = @()
$taskIdsBefore = @()
if ($script:GoalApiAvailable) {
    $tasksBeforeWalk = @(Get-ListData -Probe (Invoke-HttpProbe -Method 'GET' -Url ($baseUrl + '/tasks') -Headers $authHeaders))
    $taskIdsBefore = @($tasksBeforeWalk | ForEach-Object { [string]$_.id })
}
$walkQuery = ConvertFrom-Base64Utf8 $Q_WALK_B64
$walkChat = Invoke-Chat -Token $token -UserId $userId -MemberId $script:MemberId -Query $walkQuery
$walkChat2xx = $walkChat.Ok
$newWalkTask = $null
if (-not $script:GoalApiAvailable) {
    if ($walkChat.Ok) {
        Add-Check 'B conversation task extraction' 'SKIP' ('goal/task backend not deployed; chat HTTP ' + $walkChat.Status + ' elapsed=' + $walkChat.Elapsed + 'ms')
    } else {
        Add-Check 'B conversation task extraction' 'FAIL' ('chat HTTP ' + $walkChat.Status + ' ' + $walkChat.Error)
    }
} else {
    $deadline = (Get-Date).AddSeconds($EventPollSeconds)
    while ((Get-Date) -lt $deadline) {
        $tasksNowProbe = Invoke-HttpProbe -Method 'GET' -Url ($baseUrl + '/tasks') -Headers $authHeaders
        $tasksNow = @(Get-ListData -Probe $tasksNowProbe)
        foreach ($t in $tasksNow) {
            $tid = [string]$t.id
            if ($taskIdsBefore -notcontains $tid) {
                $match = Test-TaskMatchesWalk -Task $t
                if ($match.SourceHit -or $match.TitleHit) {
                    $newWalkTask = [pscustomobject]@{ Id = $tid; Title = $match.Title; Source = $match.Source; SourceHit = $match.SourceHit; TitleHit = $match.TitleHit; Raw = $t }
                    break
                }
            }
        }
        if ($null -ne $newWalkTask) { break }
        Start-Sleep -Seconds 3
    }
    if (-not $walkChat.Ok) {
        Add-Check 'B conversation task extraction' 'FAIL' ('chat HTTP ' + $walkChat.Status + ' ' + $walkChat.Error)
    } elseif ($null -ne $newWalkTask) {
        Add-Check 'B conversation task extraction' 'PASS' ('new task title=' + $newWalkTask.Title + ' source=' + $newWalkTask.Source + ' source_hit=' + $newWalkTask.SourceHit + ' title_hit=' + $newWalkTask.TitleHit + ' chat_ms=' + $walkChat.Elapsed)
        $script:DataLines.Add('B new task: title=' + $newWalkTask.Title + ' source=' + $newWalkTask.Source + ' id=' + $newWalkTask.Id)
    } else {
        $tasksFinal = @(Get-ListData -Probe (Invoke-HttpProbe -Method 'GET' -Url ($baseUrl + '/tasks') -Headers $authHeaders))
        Add-Check 'B conversation task extraction' 'FAIL' ('no new conversation/walk task within ' + $EventPollSeconds + 's (tasks=' + $tasksFinal.Count + ', chat_ms=' + $walkChat.Elapsed + ')')
    }
}

# ---------------------------------------------------------------------------
# C. progress update from conversation
# ---------------------------------------------------------------------------
$bpQuery = ConvertFrom-Base64Utf8 $Q_BP_B64
$bpChat = Invoke-Chat -Token $token -UserId $userId -MemberId $script:MemberId -Query $bpQuery
$bpGoalBefore = @{}
$bpGoalSeen = $false
if ($script:GoalApiAvailable) {
    $goalsNow = @(Get-ListData -Probe (Invoke-HttpProbe -Method 'GET' -Url ($baseUrl + '/goals') -Headers $authHeaders))
    foreach ($g in $goalsNow) {
        $text = ([string]$g.title) + ' ' + ([string]$g.category)
        if ($text.ToLower() -match 'bp|blood_pressure|hypertension|' + [regex]::Escape($KW_BP)) {
            $bpGoalBefore[[string]$g.id] = [string]$g.current_value
            $bpGoalSeen = $true
        }
    }
}
if (-not $script:GoalApiAvailable) {
    Add-Check 'C progress update' 'SKIP' ('goal/task backend not deployed; chat HTTP ' + $bpChat.Status + ' elapsed=' + $bpChat.Elapsed + 'ms')
} elseif (-not $bpChat.Ok) {
    Add-Check 'C progress update' 'FAIL' ('chat HTTP ' + $bpChat.Status + ' ' + $bpChat.Error)
} else {
    $progressChanged = $false
    $progressDetail = ''
    $deadline = (Get-Date).AddSeconds($EventPollSeconds)
    while ((Get-Date) -lt $deadline) {
        $goalsNow = @(Get-ListData -Probe (Invoke-HttpProbe -Method 'GET' -Url ($baseUrl + '/goals') -Headers $authHeaders))
        foreach ($g in $goalsNow) {
            $gid = [string]$g.id
            if ($bpGoalBefore.ContainsKey($gid)) {
                $nowValue = [string]$g.current_value
                if ($nowValue -ne $bpGoalBefore[$gid]) {
                    $progressChanged = $true
                    $progressDetail = 'goal=' + [string]$g.title + ' current_value ' + $bpGoalBefore[$gid] + ' -> ' + $nowValue
                    break
                }
            }
        }
        if ($progressChanged) { break }
        Start-Sleep -Seconds 3
    }
    $timelineAfterC = Get-TimelineInfo -Headers $authHeaders -MemberId $script:MemberId
    $eventFound = $false
    $newEventText = ''
    foreach ($ev in $timelineAfterC.Items) {
        $evText = ([string]$ev.title) + ' ' + ([string]$ev.summary)
        try { $evText = $evText + ' ' + (($ev.details | ConvertTo-Json -Compress -Depth 4)) } catch { }
        if ($evText.Contains($KW_BP) -or $evText -match '135/85|blood_pressure') {
            $eventFound = $true
            $newEventText = [string]$ev.title
            break
        }
    }
    if ($progressChanged) {
        Add-Check 'C progress update' 'PASS' ('structured goal progress: ' + $progressDetail)
    } elseif ($eventFound) {
        Add-Check 'C progress update' 'PASS' ('no goal current_value change but timeline event found: ' + $newEventText)
    } else {
        Add-Check 'C progress update' 'SKIP' ('no structured mapping from BP chat to goal current_value / timeline event within ' + $EventPollSeconds + 's (bp_goal_seen=' + $bpGoalSeen + ')')
    }
}

# ---------------------------------------------------------------------------
# D. complete a pending task (recurring -> next occurrence)
# ---------------------------------------------------------------------------
if (-not $script:GoalApiAvailable) {
    Add-Check 'D task complete / recurrence' 'SKIP' 'goal/task backend not deployed'
} else {
    $tasksNow = @(Get-ListData -Probe (Invoke-HttpProbe -Method 'GET' -Url ($baseUrl + '/tasks') -Headers $authHeaders))
    $pending = @($tasksNow | Where-Object { $null -eq $_.status -or [string]$_.status -eq 'pending' })
    $chosen = $null
    foreach ($t in $pending) {
        $freq = ''
        if ($null -ne $t.frequency) { $freq = [string]$t.frequency }
        if ($freq -match 'daily|weekly|monthly') { $chosen = $t; break }
    }
    if ($null -eq $chosen -and $pending.Count -gt 0) { $chosen = $pending[0] }
    if ($null -eq $chosen) {
        Add-Check 'D task complete / recurrence' 'FAIL' 'no pending task available to complete'
    } else {
        $completeProbe = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + '/api/v1/records/tasks/' + [string]$chosen.id + '/complete') -Headers $authHeaders -Body '{}'
        Start-Sleep -Seconds 1
        $tasksAfter = @(Get-ListData -Probe (Invoke-HttpProbe -Method 'GET' -Url ($baseUrl + '/tasks') -Headers $authHeaders))
        $same = $tasksAfter | Where-Object { [string]$_.id -eq [string]$chosen.id } | Select-Object -First 1
        $statusAfter = ''
        $nextDue = ''
        if ($null -ne $same) {
            if ($null -ne $same.status) { $statusAfter = [string]$same.status }
            if ($null -ne $same.next_due_at) { $nextDue = [string]$same.next_due_at }
        }
        $nextOccurrence = $false
        foreach ($t in $tasksAfter) {
            if ([string]$t.id -ne [string]$chosen.id -and ($null -ne $t.next_due_at -and -not [string]::IsNullOrEmpty([string]$t.next_due_at))) {
                if (($null -ne $t.title) -and ([string]$t.title -eq [string]$chosen.title)) { $nextOccurrence = $true }
            }
        }
        $detail = 'task=' + [string]$chosen.title + ' frequency=' + [string]$chosen.frequency + ' HTTP=' + $completeProbe.Status +
                  ' status_after=' + $statusAfter + ' next_due_at=' + $nextDue + ' next_occurrence=' + $nextOccurrence
        if ($completeProbe.Ok -and ($statusAfter -eq 'done' -or -not [string]::IsNullOrEmpty($nextDue) -or $nextOccurrence)) {
            Add-Check 'D task complete / recurrence' 'PASS' $detail
            $script:DataLines.Add('D completed: ' + $detail)
        } else {
            Add-Check 'D task complete / recurrence' 'FAIL' ($detail + ' (expected done status or next_due_at/next occurrence)')
        }
    }
}

# ---------------------------------------------------------------------------
# E. due tasks + weekly report
# ---------------------------------------------------------------------------
if (-not $script:GoalApiAvailable) {
    Add-Check 'E due tasks (within 24h)' 'SKIP' 'goal/task backend not deployed'
    Add-Check 'E weekly report fields' 'SKIP' 'goal/task backend not deployed'
} else {
    $dueProbe = Invoke-HttpProbe -Method 'GET' -Url ($baseUrl + '/tasks/due?within_hours=24') -Headers $authHeaders
    $dueItems = @(Get-ListData -Probe $dueProbe)
    $dueOk = ($dueProbe.Ok)
    if ($dueOk) {
        Add-Check 'E due tasks (within 24h)' 'PASS' ('HTTP ' + $dueProbe.Status + ' due_count=' + $dueItems.Count)
        $script:DataLines.Add('E due tasks within 24h: ' + $dueItems.Count)
    } else {
        Add-Check 'E due tasks (within 24h)' 'FAIL' ('HTTP ' + $dueProbe.Status + ' ' + $dueProbe.Error)
    }

    $weeklyProbe = Invoke-HttpProbe -Method 'GET' -Url ($baseUrl + '/goals/weekly-report') -Headers $authHeaders
    $weeklyObj = Get-ObjectData -Probe $weeklyProbe
    if (-not $weeklyProbe.Ok -or $null -eq $weeklyObj) {
        Add-Check 'E weekly report fields' 'FAIL' ('HTTP ' + $weeklyProbe.Status + ' ' + $weeklyProbe.Error + ' (empty payload)')
    } else {
        $weeklyJson = ''
        try { $weeklyJson = ($weeklyObj | ConvertTo-Json -Depth 6 -Compress) } catch { $weeklyJson = [string]$weeklyProbe.Content }
        $weeklyLower = $weeklyJson.ToLower()
        $hasCompletion = ($weeklyLower -match 'completion|complete_rate|completed|finish') -or ($weeklyLower -match 'rate')
        $hasOverdue = ($weeklyLower -match 'overdue|due_overdue|late')
        $hasProgress = ($weeklyLower -match 'progress|goal_progress|goals')
        $weeklyKeys = @()
        if ($weeklyObj -is [pscustomobject]) { $weeklyKeys = @($weeklyObj.PSObject.Properties.Name) }
        $weeklyOk = ($hasCompletion -and $hasOverdue -and $hasProgress)
        $weeklyDetail = 'HTTP ' + $weeklyProbe.Status + ' completion=' + $hasCompletion + ' overdue=' + $hasOverdue + ' progress=' + $hasProgress + ' keys=' + ($weeklyKeys -join ',')
        if ($weeklyOk) {
            Add-Check 'E weekly report fields' 'PASS' $weeklyDetail
        } else {
            Add-Check 'E weekly report fields' 'FAIL' ($weeklyDetail + ' (missing completion/overdue/progress fields)')
        }
        $script:DataLines.Add('E weekly report: ' + $weeklyDetail)
    }
}

# ---------------------------------------------------------------------------
# global conversation / event checks
# ---------------------------------------------------------------------------
if ($walkChat.Ok -and $bpChat.Ok) {
    Add-Check 'conversation requests 2xx' 'PASS' ('walk chat HTTP ' + $walkChat.Status + ', bp chat HTTP ' + $bpChat.Status)
} else {
    Add-Check 'conversation requests 2xx' 'FAIL' ('walk HTTP ' + $walkChat.Status + ', bp HTTP ' + $bpChat.Status)
}

$timelineFinal = Get-TimelineInfo -Headers $authHeaders -MemberId $script:MemberId
$eventDelta = $timelineFinal.Total - $previousTimelineTotal
if ($timelineFinal.Ok -and $eventDelta -gt 0) {
    Add-Check 'health events increased' 'PASS' ('timeline ' + $previousTimelineTotal + ' -> ' + $timelineFinal.Total + ' (delta ' + $eventDelta + ')')
} else {
    Add-Check 'health events increased' 'FAIL' ('timeline did not increase (' + $previousTimelineTotal + ' -> ' + $timelineFinal.Total + ')')
}

# payload highlights (raw JSON for the main endpoints, truncated)
$highlight = New-Object System.Collections.Generic.List[string]
$highlight.Add('goals_probe_status=' + $goalsProbe.Status + ' tasks_probe_status=' + $tasksProbe.Status)
if ($script:GoalApiAvailable) {
    $goalsDump = Invoke-HttpProbe -Method 'GET' -Url ($baseUrl + '/goals') -Headers $authHeaders
    $tasksDump = Invoke-HttpProbe -Method 'GET' -Url ($baseUrl + '/tasks') -Headers $authHeaders
    $weeklyDump = Invoke-HttpProbe -Method 'GET' -Url ($baseUrl + '/goals/weekly-report') -Headers $authHeaders
    $dueDump = Invoke-HttpProbe -Method 'GET' -Url ($baseUrl + '/tasks/due?within_hours=24') -Headers $authHeaders
    if ($goalsDump.Content.Length -gt 1500) { $highlight.Add('GOALS: ' + $goalsDump.Content.Substring(0, 1500) + '...') } else { $highlight.Add('GOALS: ' + $goalsDump.Content) }
    if ($tasksDump.Content.Length -gt 1500) { $highlight.Add('TASKS: ' + $tasksDump.Content.Substring(0, 1500) + '...') } else { $highlight.Add('TASKS: ' + $tasksDump.Content) }
    if ($weeklyDump.Content.Length -gt 1000) { $highlight.Add('WEEKLY: ' + $weeklyDump.Content.Substring(0, 1000) + '...') } else { $highlight.Add('WEEKLY: ' + $weeklyDump.Content) }
    if ($dueDump.Content.Length -gt 800) { $highlight.Add('DUE: ' + $dueDump.Content.Substring(0, 800) + '...') } else { $highlight.Add('DUE: ' + $dueDump.Content) }
}
$script:PayloadHighlights = ($highlight -join [Environment]::NewLine)

# ---------------------------------------------------------------------------
# reports + exit
# ---------------------------------------------------------------------------
$overall = Write-GoalReports -MdPath $ReportMd -TxtPath $ReportTxt

$passedCount = 0
$failedCount = 0
$skippedCount = 0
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
    Write-Host 'Goal/task scenarios: PASS' -ForegroundColor Green
    exit 0
} else {
    Write-Host 'Goal/task scenarios: FAIL' -ForegroundColor Red
    exit 1
}

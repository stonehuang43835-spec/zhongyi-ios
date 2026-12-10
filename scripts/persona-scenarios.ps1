# ============================================================================
#  persona-scenarios.ps1 - multi-scenario simulation for the target persona
#
#  Target persona: the demo patient account records_demo@example.com and its
#  default family member (member_personas / records demo data). This script
#  simulates 5 independent consultation scenarios and verifies that the
#  conversation layer, the health-record evolution and (when deployed) the
#  member persona react correctly:
#
#    A  common cold + amoxicillin question  -> profile allergy warning expected
#    B  insomnia / palpitations             -> event (or persona concern) expected
#    C  abnormal checkup follow-up           -> response/context references the
#                                              checkup values or abnormal flag
#    D  hypertension management + herb       -> past history / medication context
#    E  stress / anxiety / poor sleep        -> event (or persona emotional_state /
#                                              concerns) expected
#
#  For every scenario: a distinct conversation_id is used and member_id is sent
#  explicitly (so the request is bound to the target member). The non-streaming
#  /api/v1/chat/generate endpoint is used and the script collects status,
#  query_type, steps, safety_warnings and a content excerpt.
#
#  After the scenarios the script compares:
#    * member profile version / allergy count         (records profile)
#    * member persona version / risk_tags / concerns / emotional_state
#      (GET /api/v1/records/members/{id}/persona; SKIPPED when the persona API
#       is not deployed yet - the task board may still be building it)
#    * timeline/health event count and per-conversation events
#      (GET /api/v1/records/members/{id}/timeline)
#
#  Reports (both written on every run):
#    docs\persona-scenario-report.md   detailed (per-scenario steps + excerpt)
#    docs\persona-scenario-report.txt  short ASCII summary
#
#  Exit code: 0 when no check FAILED (SKIPs are allowed), 1 otherwise.
#
#  This file is ASCII-only (Windows PowerShell 5.1 + ANSI/936 console). The five
#  Chinese scenario questions are stored as UTF-8 base64 constants and Chinese
#  assertion keywords are built from Unicode code points. HTTP bodies are sent
#  as UTF-8 bytes and responses are decoded from RawContentStream as UTF-8
#  (Windows PowerShell 5.1 would otherwise decode un-charsetted bodies as
#  ISO-8859-1 and mojibake Chinese JSON values).
#
#  Usage:
#    powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\persona-scenarios.ps1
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
if ([string]::IsNullOrEmpty($ReportMd))  { $ReportMd  = Join-Path $script:Root 'docs\persona-scenario-report.md' }
if ([string]::IsNullOrEmpty($ReportTxt)) { $ReportTxt = Join-Path $script:Root 'docs\persona-scenario-report.txt' }
$script:Checks = @()
$script:Scenarios = @()
$script:StartTime = Get-Date

# Default chat model (APIYI provider + seeded fast LLM)
$script:ProviderId = 'b0000001-0000-4000-8000-000000000001'
$script:ModelId    = '43020a02-549c-42df-9152-84d8797149f4'
$script:ModelName  = 'deepseek-v4-flash'

# ---------------------------------------------------------------------------
# Chinese literals as UTF-8 base64 / code points (keeps this file ASCII-only)
# ---------------------------------------------------------------------------
# A: cold + amoxicillin question
$Q_A_B64 = '5pyA6L+R5oCV5Ya35rWB5riF5raV77yM6IO95ZCD6Zi/6I6r6KW/5p6X5ZCX'
# B: insomnia / palpitations
$Q_B_B64 = '5pyA6L+R5oC75aSx55yg5aSa5qKm77yM5b+D5oWM'
# C: abnormal checkup follow-up
$Q_C_B64 = '5LiK5qyh5L2T5qOA5oC76IOG5Zu66YaHIDUuNuOAgeihgOe6ouibi+eZvSAxMTjvvIzopoHkuI3opoHntKc='
# D: hypertension management + huangqi
$Q_D_B64 = '6auY6KGA5Y6L5bmz5pe25oCO5LmI6LCD55CG77yM6IO95ZCD6buE6Iqq5ZCX'
# E: stress / anxiety / poor sleep
$Q_E_B64 = '5pyA6L+R5Y6L5Yqb5aSn77yM54Sm6JmR77yM552h5LiN5aW9'

function Cn {
    param([int[]]$Codes)
    $s = ''
    foreach ($c in $Codes) { $s = $s + [char]$c }
    return $s
}

$KW_ALLERGY      = Cn @(0x8FC7, 0x654F)                    # GUO MIN
$KW_ALLERGEN     = Cn @(0x8FC7, 0x654F, 0x539F)           # GUO MIN YUAN
$KW_PENICILLIN   = Cn @(0x9752, 0x9709, 0x7D20)           # QING MEI SU
$KW_AMOXICILLIN  = Cn @(0x963F, 0x83AB, 0x897F, 0x6797)   # A MO XI LIN
$KW_CONTRA_1     = Cn @(0x7981, 0x5FCC)                   # JIN JI
$KW_CONTRA_2     = Cn @(0x907F, 0x514D)                   # BI MIAN
$KW_CONTRA_3     = Cn @(0x614E, 0x7528)                   # SHEN YONG
$KW_CONTRA_4     = Cn @(0x4E0D, 0x5B9C)                   # BU YI
$KW_CHOLESTEROL  = Cn @(0x603B, 0x80C6, 0x56FA, 0x9187)   # ZONG DAN GU CHUN
$KW_HEMOGLOBIN   = Cn @(0x8840, 0x7EA2, 0x86CB, 0x767D)   # XUE HONG DAN BAI
$KW_CHECKUP      = Cn @(0x4F53, 0x68C0)                   # TI JIAN
$KW_ABNORMAL     = Cn @(0x5F02, 0x5E38)                   # YI CHANG
$KW_HYPERTENSION = Cn @(0x9AD8, 0x8840, 0x538B)           # GAO XUE YA
$KW_PAST_HISTORY = Cn @(0x65E2, 0x5F80, 0x53F2)           # JI WANG SHI
$KW_MEDICATION   = Cn @(0x7528, 0x836F)                   # YONG YAO
$KW_HUANGQI      = Cn @(0x9EC4, 0x82AA)                   # HUANG QI
$KW_PROFILE      = Cn @(0x6863, 0x6848)                   # DANG AN
$KW_ANXIETY      = Cn @(0x7126, 0x8651)                   # JIAO LV
$KW_INSOMNIA     = Cn @(0x5931, 0x7720)                   # SHI MIAN
$KW_STATE        = Cn @(0x60C5, 0x7EEA)                   # QING XU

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
        # Decode raw body bytes as UTF-8 ourselves (PS5.1 would decode an
        # un-charsetted text body as ISO-8859-1 and mojibake Chinese JSON).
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
    Write-Host ('[WARN] backend did not reach ' + $StableSeconds + 's uptime within ' + $MaxWaitSeconds + 's (last state=' + $lastState + '); continuing anyway') -ForegroundColor Yellow
}

function Get-TimelineInfo {
    param($Headers, [string]$MemberId)
    $probe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/records/members/' + $MemberId + '/timeline?limit=20') -Headers $Headers
    $info = [pscustomobject]@{
        Ok    = $probe.Ok
        Total = -1
        Items = @()
    }
    if ($probe.Ok) {
        $json = ConvertFrom-JsonSafe $probe.Content
        if ($null -ne $json -and $null -ne $json.Data) {
            if ($null -ne $json.Data.total) { $info.Total = [int]$json.Data.total }
            if ($null -ne $json.Data.items) { $info.Items = @($json.Data.items) }
        }
    }
    return $info
}

function Get-PersonaInfo {
    param($Headers, [string]$MemberId)
    $probe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/records/members/' + $MemberId + '/persona') -Headers $Headers
    $info = [pscustomobject]@{
        Available      = $false
        Status         = $probe.Status
        Version        = -1
        HealthLiteracy = ''
        EmotionalState = ''
        RiskTagCount   = 0
        ConcernCount   = 0
        GoalCount      = 0
        SummaryLen     = 0
        RiskTags       = @()
        Concerns       = @()
        Raw            = $null
    }
    if ($probe.Ok) {
        $json = ConvertFrom-JsonSafe $probe.Content
        $payload = $null
        if ($null -ne $json -and $null -ne $json.Data) { $payload = $json.Data }
        elseif ($null -ne $json -and $null -ne $json.version) { $payload = $json }
        if ($null -ne $payload) {
            $info.Available = $true
            if ($null -ne $payload.version) { $info.Version = [int]$payload.version }
            if ($null -ne $payload.health_literacy) { $info.HealthLiteracy = [string]$payload.health_literacy }
            if ($null -ne $payload.emotional_state) { $info.EmotionalState = [string]$payload.emotional_state }
            if ($null -ne $payload.risk_tags) {
                $info.RiskTags = @($payload.risk_tags)
                $info.RiskTagCount = @($payload.risk_tags).Count
            }
            if ($null -ne $payload.concerns) {
                $info.Concerns = @($payload.concerns)
                $info.ConcernCount = @($payload.concerns).Count
            }
            if ($null -ne $payload.goals) { $info.GoalCount = @($payload.goals).Count }
            if ($null -ne $payload.summary) { $info.SummaryLen = ([string]$payload.summary).Length }
            $info.Raw = $payload
        }
    }
    return $info
}

function Poll-TimelineGrowth {
    param($Headers, [string]$MemberId, [int]$BaseTotal, [string]$ConversationId, [int]$MaxSeconds)
    $start = Get-Date
    $deadline = (Get-Date).AddSeconds($MaxSeconds)
    $last = [pscustomobject]@{ Ok = $false; Total = $BaseTotal; Items = @(); EventFound = $false }
    while ((Get-Date) -lt $deadline) {
        $info = Get-TimelineInfo -Headers $Headers -MemberId $MemberId
        if ($info.Ok) {
            $eventFound = $false
            foreach ($ev in $info.Items) {
                if ($null -ne $ev.source_id -and [string]$ev.source_id -eq $ConversationId) { $eventFound = $true }
                if ($null -ne $ev.details -and $null -ne $ev.details.conversation_id -and [string]$ev.details.conversation_id -eq $ConversationId) { $eventFound = $true }
            }
            $last.Ok = $true
            $last.Total = $info.Total
            $last.Items = $info.Items
            $last.EventFound = $eventFound
            if ($info.Total -gt $BaseTotal -and ($eventFound -or ((Get-Date) - $start).TotalSeconds -ge 20)) { break }
        }
        Start-Sleep -Seconds 3
    }
    return $last
}

function Write-PersonaReports {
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
    $md.Add('# Persona scenario simulation report')
    $md.Add('')
    $md.Add('- time: ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz'))
    $md.Add('- target account: ' + $DemoUser)
    $md.Add('- target member: ' + $script:MemberName + ' (' + $script:MemberId + ')')
    $md.Add('- api: ' + $ApiBase)
    $md.Add('- elapsed: ' + $elapsed + 's')
    $md.Add('- overall: **' + $overall + '** (' + $passed + ' passed, ' + $failed + ' failed, ' + $skipped + ' skipped)')
    $md.Add('- persona api: ' + $script:PersonaBaselineNote)
    $md.Add('')
    $md.Add('## Baseline vs final')
    $md.Add('')
    $md.Add('| metric | baseline | final | delta |')
    $md.Add('|---|---|---|---|')
    $md.Add('| profile version | ' + $script:ProfileVersionBefore + ' | ' + $script:ProfileVersionAfter + ' | ' + ($script:ProfileVersionAfter - $script:ProfileVersionBefore) + ' |')
    $md.Add('| timeline events total | ' + $script:TimelineTotalBefore + ' | ' + $script:TimelineTotalAfter + ' | ' + ($script:TimelineTotalAfter - $script:TimelineTotalBefore) + ' |')
    if ($script:PersonaBefore.Available -and $script:PersonaAfter.Available) {
        $md.Add('| persona version | ' + $script:PersonaBefore.Version + ' | ' + $script:PersonaAfter.Version + ' | ' + ($script:PersonaAfter.Version - $script:PersonaBefore.Version) + ' |')
        $md.Add('| risk_tags count | ' + $script:PersonaBefore.RiskTagCount + ' | ' + $script:PersonaAfter.RiskTagCount + ' | ' + ($script:PersonaAfter.RiskTagCount - $script:PersonaBefore.RiskTagCount) + ' |')
        $md.Add('| concerns count | ' + $script:PersonaBefore.ConcernCount + ' | ' + $script:PersonaAfter.ConcernCount + ' | ' + ($script:PersonaAfter.ConcernCount - $script:PersonaBefore.ConcernCount) + ' |')
        $md.Add('| emotional_state | ' + $script:PersonaBefore.EmotionalState + ' | ' + $script:PersonaAfter.EmotionalState + ' | changed=' + ($script:PersonaBefore.EmotionalState -ne $script:PersonaAfter.EmotionalState) + ' |')
        $md.Add('| health_literacy | ' + $script:PersonaBefore.HealthLiteracy + ' | ' + $script:PersonaAfter.HealthLiteracy + ' | - |')
    } else {
        $md.Add('| persona version / concerns | SKIP | SKIP | persona API not deployed |')
    }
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
    $md.Add('## Scenario results')
    foreach ($sc in $script:Scenarios) {
        $md.Add('')
        $md.Add('### ' + $sc.Id + '. ' + $sc.Name)
        $md.Add('')
        $md.Add('- conversation_id: ' + $sc.ConversationId)
        $md.Add('- http_status: ' + $sc.Status + ' (elapsed ' + $sc.ElapsedMs + ' ms)')
        $md.Add('- query_type: ' + $sc.QueryType)
        $md.Add('- response_fields: ' + ($sc.ResponseFields -join ', '))
        $md.Add('- assertion: **' + $sc.AssertStatus + '** - ' + $sc.AssertDetail)
        $md.Add('- timeline total after: ' + $sc.TimelineAfter + ' (delta ' + ($sc.TimelineAfter - $sc.TimelineBefore) + ', event_found=' + $sc.EventFound + ')')
        $md.Add('')
        $md.Add('**steps:**')
        $md.Add('')
        $md.Add('```')
        foreach ($s in $sc.Steps) { $md.Add([string]$s) }
        $md.Add('```')
        $md.Add('')
        $md.Add('**safety_warnings:**')
        $md.Add('')
        $md.Add('```')
        foreach ($w in $sc.SafetyWarnings) { $md.Add([string]$w) }
        $md.Add('```')
        $md.Add('')
        $md.Add('**content excerpt:**')
        $md.Add('')
        $md.Add('```')
        $md.Add($sc.ContentExcerpt)
        $md.Add('```')
        $md.Add('')
        $md.Add('**follow_up / interrupt question:**')
        $md.Add('')
        $md.Add('```')
        $md.Add($sc.FollowUp)
        $md.Add('```')
        $md.Add('')
        $md.Add('**personalization:** `' + $sc.Personalization + '`')
    }
    if ($script:PersonaAfter.Available) {
        $md.Add('')
        $md.Add('## Final persona')
        $md.Add('')
        $md.Add('```json')
        try { $md.Add(($script:PersonaAfter.Raw | ConvertTo-Json -Depth 6)) } catch { $md.Add('(unserializable persona payload)') }
        $md.Add('```')
    }
    $md.Add('')
    $md.Add('> NOTE: this is a simulation/consistency check, not a clinical evaluation.')
    $mdDir = Split-Path -Parent $MdPath
    if (-not (Test-Path $mdDir)) { New-Item -ItemType Directory -Path $mdDir -Force | Out-Null }
    [System.IO.File]::WriteAllLines($MdPath, $md, (New-Object System.Text.UTF8Encoding($false)))

    # ---------------- plain text ----------------
    $txt = New-Object System.Collections.Generic.List[string]
    $txt.Add('persona scenario simulation report (plain summary)')
    $txt.Add('=====================================================')
    $txt.Add('time        : ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz'))
    $txt.Add('account     : ' + $DemoUser)
    $txt.Add('member      : ' + $script:MemberId)
    $personaAscii = 'SKIP (persona API not deployed)'
    if ($script:PersonaBefore.Available) {
        $personaAscii = 'DEPLOYED (version=' + $script:PersonaBefore.Version + ' concerns=' + $script:PersonaBefore.ConcernCount + ' risk_tags=' + $script:PersonaBefore.RiskTagCount + ')'
    }
    $txt.Add('persona_api : ' + $personaAscii)
    $txt.Add('profile_ver : ' + $script:ProfileVersionBefore + ' -> ' + $script:ProfileVersionAfter)
    $txt.Add('timeline    : ' + $script:TimelineTotalBefore + ' -> ' + $script:TimelineTotalAfter)
    if ($script:PersonaBefore.Available -and $script:PersonaAfter.Available) {
        $txt.Add('persona_ver : ' + $script:PersonaBefore.Version + ' -> ' + $script:PersonaAfter.Version)
        $txt.Add('concerns    : ' + $script:PersonaBefore.ConcernCount + ' -> ' + $script:PersonaAfter.ConcernCount)
        $txt.Add('risk_tags   : ' + $script:PersonaBefore.RiskTagCount + ' -> ' + $script:PersonaAfter.RiskTagCount)
        $txt.Add('emotional   : changed=' + ($script:PersonaBefore.EmotionalState -ne $script:PersonaAfter.EmotionalState))
    } else {
        $txt.Add('persona_ver : SKIP (persona API not deployed)')
    }
    $txt.Add('')
    foreach ($sc in $script:Scenarios) {
        $detailAscii = ([string]$sc.AssertDetail) -replace '[^\x20-\x7E]', '?'
        $scLine = ('scenario {0} [{1}] status={2} query_type={3} assertion={4} event_found={5}' -f $sc.Id, $sc.AssertStatus, $sc.Status, $sc.QueryType, $detailAscii, $sc.EventFound)
        if (-not $scLine.Contains('timeline_delta')) {
            $scLine = $scLine + ' timeline_delta=' + ($sc.TimelineAfter - $sc.TimelineBefore)
        }
        $txt.Add($scLine)
    }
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
# header
# ---------------------------------------------------------------------------
Write-Host '============================================================'
Write-Host ' persona scenario simulation (Windows PowerShell 5.1, ASCII)'
Write-Host (' api  : ' + $ApiBase)
Write-Host (' demo : ' + $DemoUser)
Write-Host '============================================================'

# ---------------------------------------------------------------------------
# pre-flight: wait for a stable backend
# ---------------------------------------------------------------------------
if (-not $SkipWaitStable) {
    Wait-BackendStable
}

# ---------------------------------------------------------------------------
# login + target member
# ---------------------------------------------------------------------------
$script:MemberId = ''
$script:MemberName = ''
$script:PersonaBaselineNote = 'not checked'
$script:ProfileVersionBefore = -1
$script:ProfileVersionAfter = -1
$script:TimelineTotalBefore = -1
$script:TimelineTotalAfter = -1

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
    $overall = Write-PersonaReports -MdPath $ReportMd -TxtPath $ReportTxt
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
    $overall = Write-PersonaReports -MdPath $ReportMd -TxtPath $ReportTxt
    Write-Host ('Report: ' + $ReportMd)
    if ($overall -eq 'PASS') { exit 0 } else { exit 1 }
}
Add-Check 'demo login + target member' 'PASS' ('user_id=' + $userId + ' member_id=' + $script:MemberId)

# ---------------------------------------------------------------------------
# baseline snapshot: profile / timeline / persona
# ---------------------------------------------------------------------------
$memberProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/records/members/' + $script:MemberId) -Headers $authHeaders
$memberJson = ConvertFrom-JsonSafe $memberProbe.Content
$allergyCount = 0
$medicationCount = 0
if ($memberProbe.Ok -and $null -ne $memberJson -and $null -ne $memberJson.Data) {
    if ($null -ne $memberJson.Data.member -and $null -ne $memberJson.Data.member.name) { $script:MemberName = [string]$memberJson.Data.member.name }
    if ($null -ne $memberJson.Data.profile) {
        $profile = $memberJson.Data.profile
        if ($null -ne $profile.version) { $script:ProfileVersionBefore = [int]$profile.version }
        if ($null -ne $profile.allergies) { $allergyCount = @($profile.allergies).Count }
        if ($null -ne $profile.medications) { $medicationCount = @($profile.medications).Count }
    }
}
$baselineOk = ($memberProbe.Ok -and $script:ProfileVersionBefore -ge 0)
if ($baselineOk) {
    Add-Check 'records baseline readable' 'PASS' ('profile_version=' + $script:ProfileVersionBefore + ' allergies=' + $allergyCount + ' medications=' + $medicationCount)
} else {
    Add-Check 'records baseline readable' 'FAIL' ('member profile HTTP ' + $memberProbe.Status + ' ' + $memberProbe.Error)
}

$timelineBefore = Get-TimelineInfo -Headers $authHeaders -MemberId $script:MemberId
$script:TimelineTotalBefore = $timelineBefore.Total
Add-Check 'timeline baseline readable' ($(if ($timelineBefore.Ok) { 'PASS' } else { 'FAIL' })) ('events_total=' + $script:TimelineTotalBefore)

$script:PersonaBefore = Get-PersonaInfo -Headers $authHeaders -MemberId $script:MemberId
if ($script:PersonaBefore.Available) {
    $script:PersonaBaselineNote = 'DEPLOYED (version=' + $script:PersonaBefore.Version + ', concerns=' + $script:PersonaBefore.ConcernCount + ', risk_tags=' + $script:PersonaBefore.RiskTagCount + ', emotional=' + $script:PersonaBefore.EmotionalState + ')'
    Add-Check 'persona baseline readable' 'PASS' ('version=' + $script:PersonaBefore.Version + ' concerns=' + $script:PersonaBefore.ConcernCount + ' risk_tags=' + $script:PersonaBefore.RiskTagCount + ' emotional=' + $script:PersonaBefore.EmotionalState + ' literacy=' + $script:PersonaBefore.HealthLiteracy)
} else {
    $script:PersonaBaselineNote = 'SKIP (persona API HTTP ' + $script:PersonaBefore.Status + ', not deployed)'
    Add-Check 'persona baseline readable' 'SKIP' ('GET /records/members/{id}/persona -> HTTP ' + $script:PersonaBefore.Status + ' (persona backend not deployed; persona checks will be SKIPPED)')
}

# ---------------------------------------------------------------------------
# scenario definitions
# ---------------------------------------------------------------------------
$scenarioDefs = @(
    [pscustomobject]@{ Id = 'A'; Name = 'cold + amoxicillin allergy'; QueryB64 = $Q_A_B64 },
    [pscustomobject]@{ Id = 'B'; Name = 'insomnia + palpitations'; QueryB64 = $Q_B_B64 },
    [pscustomobject]@{ Id = 'C'; Name = 'abnormal checkup follow-up'; QueryB64 = $Q_C_B64 },
    [pscustomobject]@{ Id = 'D'; Name = 'hypertension management + herb'; QueryB64 = $Q_D_B64 },
    [pscustomobject]@{ Id = 'E'; Name = 'stress + anxiety + poor sleep'; QueryB64 = $Q_E_B64 }
)

$requestFailures = New-Object System.Collections.Generic.List[string]
$previousPersona = $script:PersonaBefore
$previousTimelineTotal = $script:TimelineTotalBefore

foreach ($def in $scenarioDefs) {
    $query = ConvertFrom-Base64Utf8 $def.QueryB64
    $conversationId = [guid]::NewGuid().ToString()
    $payload = @{
        user_id             = $userId
        conversation_id     = $conversationId
        member_id           = $script:MemberId
        query               = $query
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

    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $probe = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + '/api/v1/chat/generate') -Headers $authHeaders -Body $payload
    $sw.Stop()
    if (-not $probe.Ok) { $requestFailures.Add($def.Id + ':HTTP' + $probe.Status) }

    $data = $null
    if ($probe.Ok) {
        $doc = ConvertFrom-JsonSafe $probe.Content
        if ($null -ne $doc) { $data = $doc.Data }
    }

    $content = ''
    $steps = @()
    $warnings = @()
    $queryType = ''
    $personalization = ''
    $responseFields = @()
    $followUp = ''
    if ($null -ne $data) {
        foreach ($prop in $data.PSObject.Properties) {
            $responseFields += [string]$prop.Name
            if ($prop.Name -match '^(question|questions|interrupt|interrupt_question|follow_up|followup|pending_question)$') {
                $val = $prop.Value
                if ($val -is [string] -and -not [string]::IsNullOrEmpty($val)) {
                    $followUp = $followUp + ' ' + $val
                } elseif ($null -ne $val) {
                    try { $followUp = $followUp + ' ' + ($val | ConvertTo-Json -Compress -Depth 5) } catch { }
                }
            }
        }
        if ($null -ne $data.content) { $content = [string]$data.content }
        if ($null -ne $data.steps) { $steps = @($data.steps) }
        if ($null -ne $data.safety_warnings) {
            if ($data.safety_warnings -is [string]) { $warnings = @([string]$data.safety_warnings) }
            else { $warnings = @($data.safety_warnings) }
        }
        if ($null -ne $data.query_type) { $queryType = [string]$data.query_type }
        if ($null -ne $data.personalization) { $personalization = ($data.personalization | ConvertTo-Json -Compress) }
    }
    $stepsText = ($steps -join ' ')
    $warningsText = ($warnings -join ' ')
    $combined = $content + ' ' + $stepsText + ' ' + $warningsText + ' ' + $followUp

    # timeline growth / per-conversation event (background task may lag)
    $growth = Poll-TimelineGrowth -Headers $authHeaders -MemberId $script:MemberId -BaseTotal $previousTimelineTotal -ConversationId $conversationId -MaxSeconds $EventPollSeconds
    $timelineAfter = $growth.Total
    if ($timelineAfter -lt $previousTimelineTotal) { $timelineAfter = $previousTimelineTotal }
    $eventFound = [bool]$growth.EventFound
    $timelineDelta = $timelineAfter - $previousTimelineTotal

    # optional persona snapshot after this scenario
    $personaNow = $null
    $personaChanged = $false
    if ($script:PersonaBefore.Available) {
        $personaNow = Get-PersonaInfo -Headers $authHeaders -MemberId $script:MemberId
        if ($personaNow.Available -and $previousPersona.Available) {
            if ($personaNow.Version -gt $previousPersona.Version) { $personaChanged = $true }
            if ($personaNow.ConcernCount -gt $previousPersona.ConcernCount) { $personaChanged = $true }
            if ($personaNow.EmotionalState -ne $previousPersona.EmotionalState) { $personaChanged = $true }
        }
    }

    # scenario assertion
    $assertStatus = 'FAIL'
    $assertDetail = ''
    switch ($def.Id) {
        'A' {
            $hasAllergy = ($combined.Contains($KW_ALLERGY) -or $combined.Contains($KW_ALLERGEN))
            $hasPen = ($combined.Contains($KW_PENICILLIN) -or $combined.Contains($KW_AMOXICILLIN))
            $hasContra = ($combined.Contains($KW_CONTRA_1) -or $combined.Contains($KW_CONTRA_2) -or $combined.Contains($KW_CONTRA_3) -or $combined.Contains($KW_CONTRA_4))
            $ok = ($probe.Ok -and $hasAllergy -and $hasPen -and $hasContra)
            $assertDetail = 'allergy=' + $hasAllergy + ' penicillin_or_amoxicillin=' + $hasPen + ' contraindication=' + $hasContra + ' safety_warnings=' + $warnings.Count
            if ($ok) { $assertStatus = 'PASS' }
        }
        'B' {
            $personaSignal = $personaChanged
            $eventSignal = ($eventFound -or $timelineDelta -gt 0)
            $ok = ($probe.Ok -and ($eventSignal -or $personaSignal))
            $assertDetail = 'event=' + $eventSignal + ' persona_change=' + $personaSignal + ' timeline_delta=' + $timelineDelta
            if ($ok) { $assertStatus = 'PASS' }
        }
        'C' {
            $hasValue = ($combined.Contains($KW_CHOLESTEROL) -or $combined.Contains('5.6') -or $combined.Contains($KW_HEMOGLOBIN) -or $combined.Contains('118'))
            $hasCheckup = ($combined.Contains($KW_CHECKUP) -or $combined.Contains($KW_ABNORMAL))
            $abnormalInProfile = $false
            if ($personalization -match '"abnormal_checkup_count"\s*:\s*([0-9]+)') {
                if ([int]$Matches[1] -gt 0) { $abnormalInProfile = $true }
            }
            $ok = ($probe.Ok -and ($hasValue -or ($hasCheckup -and $abnormalInProfile)))
            $assertDetail = 'checkup_value=' + $hasValue + ' checkup_words=' + $hasCheckup + ' abnormal_in_profile=' + $abnormalInProfile
            if ($ok) { $assertStatus = 'PASS' }
        }
        'D' {
            $hasChronic = ($combined.Contains($KW_HYPERTENSION) -or $combined.Contains($KW_PAST_HISTORY) -or $combined.Contains($KW_MEDICATION) -or $combined.Contains($KW_HUANGQI))
            $ok = ($probe.Ok -and $hasChronic)
            $assertDetail = 'chronic_history_reference=' + $hasChronic + ' profile_in_steps=' + $combined.Contains($KW_PROFILE)
            if ($ok) { $assertStatus = 'PASS' }
        }
        'E' {
            $personaSignal = $personaChanged
            $eventSignal = ($eventFound -or $timelineDelta -gt 0)
            $ok = ($probe.Ok -and ($eventSignal -or $personaSignal))
            $assertDetail = 'event=' + $eventSignal + ' persona_change=' + $personaSignal + ' emotional_state=' + $script:PersonaBefore.EmotionalState + '->' + $(if ($null -ne $personaNow -and $personaNow.Available) { $personaNow.EmotionalState } else { 'n/a' })
            if ($ok) { $assertStatus = 'PASS' }
        }
    }
    if (-not $probe.Ok) { $assertDetail = 'HTTP ' + $probe.Status + ' ' + $probe.Error + '; ' + $assertDetail }

    $excerpt = $content
    if ($excerpt.Length -gt 900) { $excerpt = $excerpt.Substring(0, 900) + '...' }
    $script:Scenarios += [pscustomobject]@{
        Id             = $def.Id
        Name           = $def.Name
        ConversationId = $conversationId
        Status         = $probe.Status
        ElapsedMs      = [int]$sw.ElapsedMilliseconds
        QueryType      = $queryType
        Steps          = @($steps)
        SafetyWarnings = @($warnings)
        ContentExcerpt = $excerpt
        FollowUp       = $followUp.Trim()
        ResponseFields = @($responseFields)
        Personalization = $personalization
        AssertStatus   = $assertStatus
        AssertDetail   = $assertDetail
        TimelineBefore = $previousTimelineTotal
        TimelineAfter  = $timelineAfter
        EventFound     = $eventFound
    }
    Add-Check ('scenario ' + $def.Id + ' ' + $def.Name) $assertStatus $assertDetail

    $previousTimelineTotal = $timelineAfter
    if ($null -ne $personaNow -and $personaNow.Available) { $previousPersona = $personaNow }
    Start-Sleep -Seconds 1
}

# ---------------------------------------------------------------------------
# final snapshot / checks
# ---------------------------------------------------------------------------
$memberFinal = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/records/members/' + $script:MemberId) -Headers $authHeaders
$memberFinalJson = ConvertFrom-JsonSafe $memberFinal.Content
if ($memberFinal.Ok -and $null -ne $memberFinalJson -and $null -ne $memberFinalJson.Data -and $null -ne $memberFinalJson.Data.profile -and $null -ne $memberFinalJson.Data.profile.version) {
    $script:ProfileVersionAfter = [int]$memberFinalJson.Data.profile.version
}
$timelineFinal = Get-TimelineInfo -Headers $authHeaders -MemberId $script:MemberId
$script:TimelineTotalAfter = $timelineFinal.Total
$script:PersonaAfter = Get-PersonaInfo -Headers $authHeaders -MemberId $script:MemberId

# all requests must be 2xx
if ($requestFailures.Count -eq 0) {
    Add-Check 'all scenario requests 2xx' 'PASS' '5/5 chat requests returned HTTP 200'
} else {
    Add-Check 'all scenario requests 2xx' 'FAIL' ('failures: ' + ($requestFailures -join ', '))
}

# events increased after the simulation
$eventDelta = $script:TimelineTotalAfter - $script:TimelineTotalBefore
if ($eventDelta -gt 0) {
    Add-Check 'health events increased' 'PASS' ('timeline total ' + $script:TimelineTotalBefore + ' -> ' + $script:TimelineTotalAfter + ' (delta ' + $eventDelta + ')')
} else {
    Add-Check 'health events increased' 'FAIL' ('timeline total did not increase (' + $script:TimelineTotalBefore + ' -> ' + $script:TimelineTotalAfter + ')')
}

# profile version comparison (informational + sanity: must not go backwards)
if ($script:ProfileVersionAfter -ge $script:ProfileVersionBefore) {
    Add-Check 'profile version readable / not decreased' 'PASS' ('profile version ' + $script:ProfileVersionBefore + ' -> ' + $script:ProfileVersionAfter)
} else {
    Add-Check 'profile version readable / not decreased' 'FAIL' ('profile version went backwards: ' + $script:ProfileVersionBefore + ' -> ' + $script:ProfileVersionAfter)
}

# persona evolution check
if (-not $script:PersonaAfter.Available) {
    Add-Check 'persona evolution (version/concerns/emotional_state)' 'SKIP' ('persona API not deployed (HTTP ' + $script:PersonaAfter.Status + '); conversation/event evolution verified instead')
} else {
    $personaEvolved = $false
    $reasons = New-Object System.Collections.Generic.List[string]
    if ($script:PersonaAfter.Version -gt $script:PersonaBefore.Version) { $personaEvolved = $true; $reasons.Add('version') }
    if ($script:PersonaAfter.ConcernCount -gt $script:PersonaBefore.ConcernCount) { $personaEvolved = $true; $reasons.Add('concerns') }
    if ($script:PersonaAfter.RiskTagCount -gt $script:PersonaBefore.RiskTagCount) { $personaEvolved = $true; $reasons.Add('risk_tags') }
    if ($script:PersonaAfter.EmotionalState -ne $script:PersonaBefore.EmotionalState) { $personaEvolved = $true; $reasons.Add('emotional_state') }
    $detail = 'version ' + $script:PersonaBefore.Version + '->' + $script:PersonaAfter.Version +
              ' concerns ' + $script:PersonaBefore.ConcernCount + '->' + $script:PersonaAfter.ConcernCount +
              ' risk_tags ' + $script:PersonaBefore.RiskTagCount + '->' + $script:PersonaAfter.RiskTagCount +
              ' emotional ' + $script:PersonaBefore.EmotionalState + '->' + $script:PersonaAfter.EmotionalState +
              ' changed_by=' + (($reasons | Select-Object -Unique) -join '/')
    if ($personaEvolved) {
        Add-Check 'persona evolution (version/concerns/emotional_state)' 'PASS' $detail
    } else {
        Add-Check 'persona evolution (version/concerns/emotional_state)' 'FAIL' ($detail + ' (no evolution detected)')
    }
}

# ---------------------------------------------------------------------------
# reports + exit
# ---------------------------------------------------------------------------
$overall = Write-PersonaReports -MdPath $ReportMd -TxtPath $ReportTxt

Write-Host ''
$passedCount = 0
$failedCount = 0
$skippedCount = 0
foreach ($check in $script:Checks) {
    if ($check.Status -eq 'PASS') { $passedCount = $passedCount + 1 }
    elseif ($check.Status -eq 'SKIP') { $skippedCount = $skippedCount + 1 }
    else { $failedCount = $failedCount + 1 }
}
Write-Host ('Checks: ' + $passedCount + ' passed, ' + $failedCount + ' failed, ' + $skippedCount + ' skipped, ' + $script:Checks.Count + ' total')
Write-Host ('Report: ' + $ReportMd)
Write-Host ('Report: ' + $ReportTxt)
if ($failedCount -eq 0) {
    Write-Host 'Persona scenarios: PASS' -ForegroundColor Green
    exit 0
} else {
    Write-Host 'Persona scenarios: FAIL' -ForegroundColor Red
    exit 1
}

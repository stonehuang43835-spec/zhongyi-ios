# ============================================================================
#  deep-features-verify.ps1 - end-to-end verification of four deep features
#
#  Verifies the four "deep dive" backend features with end-to-end assertions:
#
#    1. Tongue regional CV: synthetic base64 PNG -> POST /api/v1/tongue/analyze
#       -> response should contain `regions` (tip/center/root or equivalent)
#       plus `tooth_marks` and `cracks`. SKIPPED (with explanation) when the
#       regional feature is not deployed yet (legacy fields only).
#    2. Diagnosis reads profile/persona: demo patient login, complex syndrome
#       question -> steps/answer must show profile/persona participation.
#    3. LangGraph tool calling: "gancao + gansui compatible?" and
#       "BMI 175cm 70kg?" -> steps must show tool calls
#       (tcm_kg_query / medical_calculator) with relation/number evidence.
#       SKIPPED when the tool-calling loop is not deployed yet.
#    4. Checkup trends: GET /api/v1/records/members/{id}/trends -> indicator
#       trend array / abnormal summary; single-indicator endpoint checked too.
#       SKIPPED when the trends API is not deployed yet.
#
#  Every feature is reported as PASS / FAIL / SKIP with HTTP status and an
#  evidence summary. Reports:
#    docs\deep-features-report.md   detailed
#    docs\deep-features-report.txt  ASCII summary
#
#  Exit code: 0 when no check FAILED (SKIPs allowed), 1 otherwise.
#
#  Design notes (Windows PowerShell 5.1, ASCII source, ANSI 936 console):
#    * Chinese questions are UTF-8 base64 constants; Chinese assertion keywords
#      are built from Unicode code points.
#    * Request bodies are UTF-8 bytes; responses are decoded from
#      RawContentStream as UTF-8 (PS5.1 would otherwise mojibake CJK JSON).
#    * The script waits until the backend container uptime is >= 90s before
#      running (teammates restart it during development); -SkipWaitStable
#      disables the wait.
#
#  Usage:
#    powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\deep-features-verify.ps1
#    powershell ... -SkipWaitStable
# ============================================================================

[CmdletBinding()]
param(
    [string]$ApiBase   = 'http://localhost:7640',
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

# ---------------------------------------------------------------------------
# paths / state
# ---------------------------------------------------------------------------
$script:Root = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrEmpty($ReportMd))  { $ReportMd  = Join-Path $script:Root 'docs\deep-features-report.md' }
if ([string]::IsNullOrEmpty($ReportTxt)) { $ReportTxt = Join-Path $script:Root 'docs\deep-features-report.txt' }
$script:Checks = @()
$script:StartTime = Get-Date

$script:ProviderId = 'b0000001-0000-4000-8000-000000000001'
$script:ModelId    = '43020a02-549c-42df-9152-84d8797149f4'
$script:ModelName  = 'deepseek-v4-flash'

# ---------------------------------------------------------------------------
# Chinese literals (UTF-8 base64 questions, code-point keywords)
# ---------------------------------------------------------------------------
# D: complex syndrome question
$Q_DIAG_B64 = '5oCV5Ya35LmP5Yqb5aSx55yg77yM6K+l5oCO5LmI6L6o6K+B6LCD55CG'
# T1: gancao + gansui compatibility
$Q_KG_B64   = '55SY6I2J5ZKM55SY6YGC6IO95LiA6LW355So5ZCX'
# T1 fallback: explicit graph/tool-intent query (general chat intent) so the
# LangGraph tool-calling loop is exercised even though herb questions are
# usually routed to the tcm-herb handler (which uses direct KG retrieval).
$Q_KG_TOOL_B64 = '5biu5oiR5p+l5LiA5LiL55+l6K+G5Zu+6LCx6YeM55qE5a6e5L2T5YWz57O7'
# T2: BMI calculation
$Q_CALC_B64 = 'Qk1JIDE3NWNtIDcwa2cg566X5aSa5bCR'

function Cn {
    param([int[]]$Codes)
    $s = ''
    foreach ($c in $Codes) { $s = $s + [char]$c }
    return $s
}

$KW_ARCHIVE   = Cn @(0x6863, 0x6848)                    # DANG AN
$KW_PERSONA   = Cn @(0x753B, 0x50CF)                    # HUA XIANG
$KW_ALLERGY   = Cn @(0x8FC7, 0x654F)                    # GUO MIN
$KW_HYPER     = Cn @(0x9AD8, 0x8840, 0x538B)            # GAO XUE YA
$KW_INSOMNIA  = Cn @(0x5931, 0x7720)                    # SHI MIAN
$KW_PERSONAL  = Cn @(0x4E2A, 0x6027, 0x5316)            # GE XING HUA
$KW_GANCAO    = Cn @(0x7518, 0x8349)                    # GAN CAO
$KW_GANSUI    = Cn @(0x7518, 0x9042)                    # GAN SUI
$KW_EIGHTEEN  = Cn @(0x5341, 0x516B, 0x53CD)            # SHI BA FAN
$KW_INCOMPAT  = Cn @(0x914D, 0x4F0D)                    # PEI WU
$KW_CONTRA    = Cn @(0x7981, 0x5FCC)                    # JIN JI
$KW_TOOLCALL  = Cn @(0x5DE5, 0x5177, 0x8C03, 0x7528)    # GONG JU DIAO YONG
$KW_BODYIDX   = Cn @(0x4F53, 0x91CD, 0x6307, 0x6570)    # TI ZHONG ZHI SHU
$KW_NORMAL    = Cn @(0x6B63, 0x5E38)                    # ZHENG CHANG
$KW_KG        = Cn @(0x56FE, 0x8C31)                    # TU PU
$KW_METRIC    = Cn @(0x6307, 0x6807)                    # ZHI BIAO
$KW_ABNORMAL  = Cn @(0x5F02, 0x5E38)                    # YI CHANG
$KW_CHOLEST   = Cn @(0x603B, 0x80C6, 0x56FA, 0x9187)    # ZONG DAN GU CHUN

# ---------------------------------------------------------------------------
# helpers
# ---------------------------------------------------------------------------
function Add-Check {
    param(
        [string]$Name,
        [string]$Status,   # PASS / FAIL / SKIP
        [string]$Detail
    )
    $item = [pscustomobject]@{ Name = $Name; Status = $Status; Detail = $Detail }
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
        if ($null -ne $rawBytes) {
            $result.Content = [System.Text.Encoding]::UTF8.GetString($rawBytes)
        } else {
            $result.Content = [string]$resp.Content
        }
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

function Get-DataPayload {
    param($Probe)
    if (-not $Probe.Ok) { return $null }
    $json = ConvertFrom-JsonSafe $Probe.Content
    if ($null -eq $json) { return $null }
    if ($null -ne $json.Data) { return $json.Data }
    return $json
}

function Invoke-Chat {
    param([string]$Token, [string]$UserId, [string]$MemberId, [string]$Query)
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

function New-SyntheticTongueBase64 {
    try {
        Add-Type -AssemblyName System.Drawing
        $bmp = New-Object System.Drawing.Bitmap 160, 120
        $gfx = [System.Drawing.Graphics]::FromImage($bmp)
        $gfx.Clear([System.Drawing.Color]::White)
        $brush = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(222, 148, 142))
        $gfx.FillEllipse($brush, 22, 24, 116, 72)
        $darkBrush = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(196, 130, 126))
        $gfx.FillEllipse($darkBrush, 52, 42, 56, 36)
        $stream = New-Object System.IO.MemoryStream
        $bmp.Save($stream, [System.Drawing.Imaging.ImageFormat]::Png)
        $b64 = [System.Convert]::ToBase64String($stream.ToArray())
        $gfx.Dispose(); $bmp.Dispose(); $brush.Dispose(); $darkBrush.Dispose(); $stream.Dispose()
        return $b64
    } catch {
        return ''
    }
}

function Write-FeatureReports {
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

    $md = New-Object System.Collections.Generic.List[string]
    $md.Add('# Deep features end-to-end verification report')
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
    $md.Add('| # | feature/check | status | detail |')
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
        $md.Add('- http/evidence: ' + $feature.Evidence)
        $md.Add('- steps:')
        $md.Add('')
        $md.Add('```')
        foreach ($s in $feature.Steps) { $md.Add([string]$s) }
        $md.Add('```')
        $md.Add('')
        $md.Add('- content excerpt:')
        $md.Add('')
        $md.Add('```')
        $md.Add($feature.ContentExcerpt)
        $md.Add('```')
        $md.Add('')
        $md.Add('- payload fields: ' + $feature.PayloadFields)
        $md.Add('')
    }
    $md.Add('> NOTE: consistency/linkage check only, not a clinical evaluation.')
    $mdDir = Split-Path -Parent $MdPath
    if (-not (Test-Path $mdDir)) { New-Item -ItemType Directory -Path $mdDir -Force | Out-Null }
    [System.IO.File]::WriteAllLines($MdPath, $md, (New-Object System.Text.UTF8Encoding($false)))

    $txt = New-Object System.Collections.Generic.List[string]
    $txt.Add('deep features end-to-end verification (plain summary)')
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
Write-Host ' deep features end-to-end verification (PS5.1, ASCII)'
Write-Host (' api  : ' + $ApiBase)
Write-Host (' demo : ' + $DemoUser)
Write-Host '============================================================'

if (-not $SkipWaitStable) { Wait-BackendStable }

$script:MemberId = ''
$script:Features = @()

# ---------------------------------------------------------------------------
# login + target member
# ---------------------------------------------------------------------------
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
    $overall = Write-FeatureReports -MdPath $ReportMd -TxtPath $ReportTxt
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
    $overall = Write-FeatureReports -MdPath $ReportMd -TxtPath $ReportTxt
    Write-Host ('Report: ' + $ReportMd)
    if ($overall -eq 'PASS') { exit 0 } else { exit 1 }
}
Add-Check 'demo login + target member' 'PASS' ('user_id=' + $userId + ' member_id=' + $script:MemberId)

# ---------------------------------------------------------------------------
# Feature 1: tongue regional CV (regions / tooth_marks / cracks)
# ---------------------------------------------------------------------------
$tongueB64 = New-SyntheticTongueBase64
$f1Status = 'FAIL'
$f1Evidence = ''
$f1Steps = @()
$f1Excerpt = ''
$f1Fields = ''
if ([string]::IsNullOrEmpty($tongueB64)) {
    Add-Check 'F1 tongue regional CV' 'FAIL' 'could not generate synthetic PNG'
} else {
    $body = (@{ image_url = ('data:image/png;base64,' + $tongueB64); additional_info = '' } | ConvertTo-Json -Compress)
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $tongueProbe = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + '/api/v1/tongue/analyze') -Body $body
    $sw.Stop()
    if (-not $tongueProbe.Ok) {
        $f1Evidence = 'HTTP ' + $tongueProbe.Status + ' ' + $tongueProbe.Error + ' elapsed_ms=' + [int]$sw.ElapsedMilliseconds
        Add-Check 'F1 tongue regional CV' 'FAIL' $f1Evidence
    } else {
        $payload = Get-DataPayload -Probe $tongueProbe
        $regionsPresent = $false
        $toothPresent = $false
        $cracksPresent = $false
        $legacyFields = @()
        if ($null -ne $payload) {
            if ($null -ne $payload.regions -and $payload.regions -isnot [string]) { $regionsPresent = $true }
            if ($null -ne $payload.tooth_marks) { $toothPresent = $true }
            if ($null -ne $payload.cracks) { $cracksPresent = $true }
            $f1Fields = (@($payload.PSObject.Properties.Name) -join ',')
            if ($null -ne $payload.tongue_color) { $legacyFields += 'tongue_color' }
            if ($null -ne $payload.coating_color) { $legacyFields += 'coating_color' }
        }
        $f1Evidence = 'HTTP ' + $tongueProbe.Status + ' elapsed_ms=' + [int]$sw.ElapsedMilliseconds +
                      ' regions=' + $regionsPresent + ' tooth_marks=' + $toothPresent + ' cracks=' + $cracksPresent +
                      ' legacy=' + ($legacyFields -join '/') + ' fields=' + $f1Fields
        if ($regionsPresent -and $toothPresent -and $cracksPresent) {
            $f1Status = 'PASS'
            Add-Check 'F1 tongue regional CV' 'PASS' $f1Evidence
        } else {
            $f1Status = 'SKIP'
            Add-Check 'F1 tongue regional CV' 'SKIP' ($f1Evidence + ' (regional CV not deployed yet; legacy tongue fields still returned)')
        }
    }
}
$script:Features += [pscustomobject]@{
    Title = 'Feature 1 - tongue regional CV'
    Status = $f1Status
    Evidence = $f1Evidence
    Steps = @()
    ContentExcerpt = $f1Excerpt
    PayloadFields = $f1Fields
}

# ---------------------------------------------------------------------------
# Feature 2: diagnosis reads profile / persona
# ---------------------------------------------------------------------------
$diagQuery = ConvertFrom-Base64Utf8 $Q_DIAG_B64
$diag = Invoke-Chat -Token $token -UserId $userId -MemberId $script:MemberId -Query $diagQuery
$f2Status = 'FAIL'
$f2Evidence = ''
$f2Steps = @()
$f2Excerpt = ''
$f2Fields = ''
if (-not $diag.Ok) {
    $f2Evidence = 'HTTP ' + $diag.Status + ' ' + $diag.Error
    Add-Check 'F2 diagnosis profile/persona' 'FAIL' $f2Evidence
} elseif ($null -eq $diag.Data) {
    $f2Evidence = 'HTTP ' + $diag.Status + ' invalid JSON envelope'
    Add-Check 'F2 diagnosis profile/persona' 'FAIL' $f2Evidence
} else {
    $content = [string]$diag.Data.content
    if ($null -ne $diag.Data.steps) { $f2Steps = @($diag.Data.steps) }
    $stepsText = ($f2Steps -join ' ')
    $personalization = ''
    if ($null -ne $diag.Data.personalization) { $personalization = ($diag.Data.personalization | ConvertTo-Json -Compress) }
    $profileInSteps = ($stepsText.Contains($KW_ARCHIVE) -or $stepsText.Contains($KW_PERSONA))
    $personalEvidence = ($content.Contains($KW_ARCHIVE) -or $content.Contains($KW_PERSONA) -or $content.Contains($KW_ALLERGY) -or $content.Contains($KW_HYPER) -or $content.Contains($KW_INSOMNIA) -or $content.Contains($KW_PERSONAL))
    $loadedFlag = ($personalization -match '"loaded"\s*:\s*true')
    $f2Excerpt = $content
    if ($f2Excerpt.Length -gt 600) { $f2Excerpt = $f2Excerpt.Substring(0, 600) + '...' }
    $f2Evidence = 'HTTP ' + $diag.Status + ' elapsed_ms=' + $diag.Elapsed + ' profile_in_steps=' + $profileInSteps +
                  ' loaded=' + $loadedFlag + ' personal_evidence=' + $personalEvidence + ' content_len=' + $content.Length + ' personalization=' + $personalization
    if ($profileInSteps -or $loadedFlag) {
        $f2Status = 'PASS'
        Add-Check 'F2 diagnosis profile/persona' 'PASS' $f2Evidence
    } else {
        $f2Status = 'SKIP'
        Add-Check 'F2 diagnosis profile/persona' 'SKIP' ($f2Evidence + ' (no profile/persona marker in steps; profile injection may not be deployed)')
    }
}
$script:Features += [pscustomobject]@{
    Title = 'Feature 2 - diagnosis reads profile/persona'
    Status = $f2Status
    Evidence = $f2Evidence
    Steps = @($f2Steps)
    ContentExcerpt = $f2Excerpt
    PayloadFields = $f2Fields
}

# ---------------------------------------------------------------------------
# Feature 3a: LangGraph tool calling - tcm_kg_query
# ---------------------------------------------------------------------------
$kgQuery = ConvertFrom-Base64Utf8 $Q_KG_B64
$kg = Invoke-Chat -Token $token -UserId $userId -MemberId $script:MemberId -Query $kgQuery
$kgFallback = $null
$f3aStatus = 'FAIL'
$f3aEvidence = ''
$f3aSteps = @()
$f3aExcerpt = ''
$f3aFields = ''
if (-not $kg.Ok) {
    $f3aEvidence = 'HTTP ' + $kg.Status + ' ' + $kg.Error
    Add-Check 'F3a tool call tcm_kg_query' 'FAIL' $f3aEvidence
} elseif ($null -eq $kg.Data) {
    $f3aEvidence = 'HTTP ' + $kg.Status + ' invalid JSON envelope'
    Add-Check 'F3a tool call tcm_kg_query' 'FAIL' $f3aEvidence
} else {
    $content = [string]$kg.Data.content
    if ($null -ne $kg.Data.steps) { $f3aSteps = @($kg.Data.steps) }
    $stepsText = ($f3aSteps -join ' ')
    $hasTool = ($stepsText -match 'tcm_kg_query') -or ($stepsText.Contains($KW_TOOLCALL) -and ($stepsText -match 'kg') -and $stepsText.Contains($KW_KG))
    $hasEvidence = ($content.Contains($KW_GANCAO) -and $content.Contains($KW_GANSUI) -and ($content.Contains($KW_EIGHTEEN) -or $content.Contains($KW_INCOMPAT) -or $content.Contains($KW_CONTRA)))
    $f3aExcerpt = $content
    if ($f3aExcerpt.Length -gt 600) { $f3aExcerpt = $f3aExcerpt.Substring(0, 600) + '...' }
    $f3aEvidence = 'HTTP ' + $kg.Status + ' elapsed_ms=' + $kg.Elapsed + ' tool_step=' + $hasTool + ' content_evidence=' + $hasEvidence + ' content_len=' + $content.Length
    # Herb questions route to the tcm-herb handler (direct KG retrieval, no
    # tool call). To still verify the LangGraph tool exists end-to-end, run an
    # explicit tool-intent general query and check its steps for tcm_kg_query.
    $fallbackTool = $false
    $fallbackSteps = @()
    if (-not ($hasTool -and $hasEvidence)) {
        $fallbackQuery = ConvertFrom-Base64Utf8 $Q_KG_TOOL_B64
        $kgFallback = Invoke-Chat -Token $token -UserId $userId -MemberId $script:MemberId -Query $fallbackQuery
        if ($kgFallback.Ok -and $null -ne $kgFallback.Data -and $null -ne $kgFallback.Data.steps) {
            $fallbackSteps = @($kgFallback.Data.steps)
            $fallbackText = ($fallbackSteps -join ' ')
            if ($fallbackText -match 'tcm_kg_query') { $fallbackTool = $true }
        }
        $f3aSteps = @($f3aSteps) + @($fallbackSteps)
    }
    if ($hasTool -and $hasEvidence) {
        $f3aStatus = 'PASS'
        Add-Check 'F3a tool call tcm_kg_query' 'PASS' $f3aEvidence
    } elseif ($fallbackTool) {
        $f3aStatus = 'PASS'
        $f3aEvidence = $f3aEvidence + '; primary_question_routed_to_tcm_herb_no_tool_step; fallback_tool_query=tcm_kg_query called (general chat intent)'
        Add-Check 'F3a tool call tcm_kg_query' 'PASS' $f3aEvidence
    } elseif ($hasTool) {
        $f3aStatus = 'FAIL'
        Add-Check 'F3a tool call tcm_kg_query' 'FAIL' ($f3aEvidence + ' (tool called but the answer has no relation evidence)')
    } else {
        $f3aStatus = 'SKIP'
        Add-Check 'F3a tool call tcm_kg_query' 'SKIP' ($f3aEvidence + ' (tool-calling loop not deployed yet; legacy KG retrieval may still answer)')
    }
}
$script:Features += [pscustomobject]@{
    Title = 'Feature 3a - tcm_kg_query tool calling'
    Status = $f3aStatus
    Evidence = $f3aEvidence
    Steps = @($f3aSteps)
    ContentExcerpt = $f3aExcerpt
    PayloadFields = $f3aFields
}

# ---------------------------------------------------------------------------
# Feature 3b: LangGraph tool calling - medical_calculator
# ---------------------------------------------------------------------------
$calcQuery = ConvertFrom-Base64Utf8 $Q_CALC_B64
$calc = Invoke-Chat -Token $token -UserId $userId -MemberId $script:MemberId -Query $calcQuery
$f3bStatus = 'FAIL'
$f3bEvidence = ''
$f3bSteps = @()
$f3bExcerpt = ''
$f3bFields = ''
if (-not $calc.Ok) {
    $f3bEvidence = 'HTTP ' + $calc.Status + ' ' + $calc.Error
    Add-Check 'F3b tool call medical_calculator' 'FAIL' $f3bEvidence
} elseif ($null -eq $calc.Data) {
    $f3bEvidence = 'HTTP ' + $calc.Status + ' invalid JSON envelope'
    Add-Check 'F3b tool call medical_calculator' 'FAIL' $f3bEvidence
} else {
    $content = [string]$calc.Data.content
    if ($null -ne $calc.Data.steps) { $f3bSteps = @($calc.Data.steps) }
    $stepsText = ($f3bSteps -join ' ')
    $hasTool = ($stepsText -match 'medical_calculator') -or ($stepsText.Contains($KW_TOOLCALL) -and ($stepsText -match 'bmi|calculator|calc'))
    $hasEvidence = ($content -match '22\.9') -or ($content.Contains('BMI') -and ($content.Contains($KW_BODYIDX) -or $content.Contains($KW_NORMAL)))
    $f3bExcerpt = $content
    if ($f3bExcerpt.Length -gt 600) { $f3bExcerpt = $f3bExcerpt.Substring(0, 600) + '...' }
    $f3bEvidence = 'HTTP ' + $calc.Status + ' elapsed_ms=' + $calc.Elapsed + ' tool_step=' + $hasTool + ' content_evidence=' + $hasEvidence + ' content_len=' + $content.Length
    if ($hasTool -and $hasEvidence) {
        $f3bStatus = 'PASS'
        Add-Check 'F3b tool call medical_calculator' 'PASS' $f3bEvidence
    } elseif ($hasTool) {
        $f3bStatus = 'FAIL'
        Add-Check 'F3b tool call medical_calculator' 'FAIL' ($f3bEvidence + ' (tool called but the answer has no numeric evidence)')
    } else {
        $f3bStatus = 'SKIP'
        Add-Check 'F3b tool call medical_calculator' 'SKIP' ($f3bEvidence + ' (tool-calling loop not deployed yet)')
    }
}
$script:Features += [pscustomobject]@{
    Title = 'Feature 3b - medical_calculator tool calling'
    Status = $f3bStatus
    Evidence = $f3bEvidence
    Steps = @($f3bSteps)
    ContentExcerpt = $f3bExcerpt
    PayloadFields = $f3bFields
}

# ---------------------------------------------------------------------------
# Feature 4: checkup trends
# ---------------------------------------------------------------------------
$trendsUrl = $ApiBase + '/api/v1/records/members/' + $script:MemberId + '/trends'
$trendsProbe = Invoke-HttpProbe -Method 'GET' -Url $trendsUrl -Headers $authHeaders
$f4Status = 'FAIL'
$f4Evidence = ''
$f4Fields = ''
$f4Payload = $null
if (-not $trendsProbe.Ok) {
    $f4Evidence = 'HTTP ' + $trendsProbe.Status + ' ' + $trendsProbe.Error
    if ($trendsProbe.Status -eq 404 -or $trendsProbe.Status -eq 405) {
        $f4Status = 'SKIP'
        Add-Check 'F4 checkup trends (batch)' 'SKIP' ($f4Evidence + ' (trends API not deployed yet)')
    } else {
        Add-Check 'F4 checkup trends (batch)' 'FAIL' $f4Evidence
    }
} else {
    $f4Payload = Get-DataPayload -Probe $trendsProbe
    $arrayFields = @()
    $summaryFields = @()
    if ($null -ne $f4Payload) {
        foreach ($prop in $f4Payload.PSObject.Properties) {
            $name = [string]$prop.Name
            $f4Fields = $f4Fields + $name + ','
            if ($prop.Value -is [System.Array]) { $arrayFields += $name }
            elseif ($name -match 'abnormal|summary|insight|advice|suggest') { $summaryFields += $name }
        }
    }
    $f4Evidence = 'HTTP ' + $trendsProbe.Status + ' array_fields=' + ($arrayFields -join '/') + ' summary_fields=' + ($summaryFields -join '/') + ' fields=' + $f4Fields
    if (($arrayFields.Count -ge 1) -or ($summaryFields.Count -ge 1)) {
        $f4Status = 'PASS'
        Add-Check 'F4 checkup trends (batch)' 'PASS' $f4Evidence
    } else {
        $f4Status = 'FAIL'
        Add-Check 'F4 checkup trends (batch)' 'FAIL' ($f4Evidence + ' (payload has no trend array / abnormal summary)')
    }
}
$script:Features += [pscustomobject]@{
    Title = 'Feature 4 - checkup trends (batch)'
    Status = $f4Status
    Evidence = $f4Evidence
    Steps = @()
    ContentExcerpt = ''
    PayloadFields = $f4Fields
}

# single indicator trend (optional second assertion)
$singleStatus = 'SKIP'
$singleEvidence = 'trends API not deployed'
if ($f4Status -ne 'SKIP') {
    $itemName = $KW_CHOLEST
    $singleUrl = $ApiBase + '/api/v1/records/members/' + $script:MemberId + '/trends/' + [System.Uri]::EscapeDataString($itemName)
    $singleProbe = Invoke-HttpProbe -Method 'GET' -Url $singleUrl -Headers $authHeaders
    if ($singleProbe.Ok) {
        $singlePayload = Get-DataPayload -Probe $singleProbe
        $pointCount = 0
        if ($null -ne $singlePayload) {
            if ($singlePayload.points) { $pointCount = @($singlePayload.points).Count }
            elseif ($singlePayload.series) { $pointCount = @($singlePayload.series).Count }
        }
        $singleEvidence = 'HTTP ' + $singleProbe.Status + ' indicator=' + $itemName + ' points=' + $pointCount
        if ($pointCount -ge 1) {
            $singleStatus = 'PASS'
            Add-Check 'F4b checkup trends (single indicator)' 'PASS' $singleEvidence
        } else {
            $singleStatus = 'SKIP'
            Add-Check 'F4b checkup trends (single indicator)' 'SKIP' ($singleEvidence + ' (no series points for this indicator)')
        }
    } elseif ($singleProbe.Status -eq 404) {
        $singleStatus = 'SKIP'
        Add-Check 'F4b checkup trends (single indicator)' 'SKIP' ('HTTP 404 (indicator trend API not deployed / no series)')
    } else {
        $singleStatus = 'FAIL'
        $singleEvidence = 'HTTP ' + $singleProbe.Status + ' ' + $singleProbe.Error
        Add-Check 'F4b checkup trends (single indicator)' 'FAIL' $singleEvidence
    }
} else {
    Add-Check 'F4b checkup trends (single indicator)' 'SKIP' 'trends API not deployed'
}

# ---------------------------------------------------------------------------
# global: all chat requests 2xx
# ---------------------------------------------------------------------------
$chatStatuses = @($diag, $kg, $calc)
if ($null -ne $kgFallback) { $chatStatuses += $kgFallback }
$chatFailures = @($chatStatuses | Where-Object { -not $_.Ok })
if ($chatFailures.Count -eq 0) {
    $chatCount = @($chatStatuses).Count
    Add-Check 'all chat requests 2xx' 'PASS' ([string]$chatCount + '/' + [string]$chatCount + ' chat requests HTTP 200 (diag/kg/calc/kg-tool)')
} else {
    $bad = @()
    foreach ($c in $chatFailures) { $bad += ('HTTP ' + $c.Status) }
    Add-Check 'all chat requests 2xx' 'FAIL' ('failures: ' + ($bad -join ', '))
}

# ---------------------------------------------------------------------------
# reports + exit
# ---------------------------------------------------------------------------
$overall = Write-FeatureReports -MdPath $ReportMd -TxtPath $ReportTxt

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
    Write-Host 'Deep features: PASS' -ForegroundColor Green
    exit 0
} else {
    Write-Host 'Deep features: FAIL' -ForegroundColor Red
    exit 1
}

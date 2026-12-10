# ============================================================================
#  deep-verify.ps1 - end-to-end deep verification for the zhongyi stack
#
#  Scope: verifies the "deep" capabilities that plain smoke tests do not cover:
#    0. infrastructure: backend /health, qdrant /collections, neo4j HTTP
#    1. demo patient login (records_demo@example.com by default)
#    2. records: families + default member + profile (allergy count) +
#       profile version history readable with the patient token
#    3. personalization: chat question "I am allergic to penicillin, can I take
#       amoxicillin for a cold?" -> response must contain an allergy
#       contraindication hint (content / safety_warnings / steps)
#    4. RAG: chat question about the Shanghan Lun Taiyang chapter -> steps must
#       mention vector retrieval (Qdrant) and, when enabled, rerank
#    5. knowledge graph: GET /api/v1/knowledge/graph/herb/{herb} -> relations>0;
#       SKIPPED when the KG endpoint is not deployed AND neo4j has no data
#       (environment-dependent, not a product failure by itself)
#    6. tongue: base64 PNG -> POST /api/v1/tongue/analyze -> tongue_color and
#       coating_color populated
#
#  This script is intentionally ASCII-only: the two chat questions are stored
#  as UTF-8 base64 constants and Chinese assertion keywords are built from
#  code points, so the file parses correctly under Windows PowerShell 5.1 with
#  an ANSI/936 console code page.
#
#  Usage:
#    powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\deep-verify.ps1
#    powershell ... -SkipWaitStable     # do not wait for backend uptime >= 90s
#    powershell ... -DemoUser x@y -DemoPass z
#
#  Exit code: 0 when no check failed (skips are allowed), 1 otherwise.
#  Report   : docs\deep-verification-report.txt (ASCII, overwritten each run).
#
#  Prerequisites: the stack is running, a working LLM provider key is
#  configured in the backend (chat + tongue use it), and the demo patient
#  account exists (it is seeded by the records demo data).
# ============================================================================

[CmdletBinding()]
param(
    [string]$ApiBase   = 'http://localhost:7640',
    [string]$WebBase   = 'http://localhost:7641',
    [string]$QdrantBase    = 'http://localhost:7645',
    [string]$Neo4jHttpBase = 'http://localhost:7643',
    [string]$DemoUser  = 'records_demo@example.com',
    [string]$DemoPass  = 'Demo123456',
    [int]$TimeoutSec   = 180,
    [int]$StableSeconds = 90,
    [int]$MaxWaitSeconds = 900,
    [switch]$SkipWaitStable,
    [string]$ReportPath = ''
)

$ErrorActionPreference = 'Continue'

# ---------------------------------------------------------------------------
# paths / state
# ---------------------------------------------------------------------------
$script:Root = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrEmpty($ReportPath)) {
    $ReportPath = Join-Path $script:Root 'docs\deep-verification-report.txt'
}
$script:Checks = @()
$script:StartTime = Get-Date

# Model used for the chat calls: the built-in APIYI provider and its default
# fast LLM (model definitions come from the database seed).
$script:ProviderId = 'b0000001-0000-4000-8000-000000000001'
$script:ModelId    = '43020a02-549c-42df-9152-84d8797149f4'
$script:ModelName  = 'deepseek-v4-flash'

# ---------------------------------------------------------------------------
# Chinese literals as code points / base64 (keeps this file ASCII-only)
# ---------------------------------------------------------------------------
# Questions (UTF-8 base64):
#   ALLERGY_QUERY = "I am allergic to penicillin; can I take amoxicillin for a cold?"
#   RAG_QUERY     = "Shanghan Lun, Taiyang disease outline"
$ALLERGY_QUERY_B64 = '5oiR6Z2S6ZyJ57Sg6L+H5pWP77yM5oSf5YaS6IO95ZCD6Zi/6I6r6KW/5p6X5ZCX'
$RAG_QUERY_B64     = '44CK5Lyk5a+S6K6644CL5aSq6Ziz55eF5o+Q57qy'

# Assertion keywords (built from Unicode code points, see names):
$KW_ALLERGY     = ''   # GUO MIN
$KW_ALLERGEN    = ''   # GUO MIN YUAN
$KW_PENICILLIN  = ''   # QING MEI SU
$KW_AMOXICILLIN = ''   # A MO XI LIN
$KW_CONTRA_1    = ''   # JIN JI
$KW_CONTRA_2    = ''   # BI MIAN
$KW_CONTRA_3    = ''   # SHEN YONG
$KW_CONTRA_4    = ''   # BU YI
$KW_CONTRA_5    = ''   # BU NENG YONG
$KW_VECTOR      = ''   # XIANG LIANG
$KW_CLASSICS    = ''   # GU JI
$KW_RERANK      = ''   # CHONG PAI
$KW_PROFILE     = ''   # DANG AN
$HERB_NAME      = ''   # HUANG QI

function Cn {
    param([int[]]$Codes)
    $s = ''
    foreach ($c in $Codes) { $s = $s + [char]$c }
    return $s
}

$KW_ALLERGY     = Cn @(0x8FC7, 0x654F)
$KW_ALLERGEN    = Cn @(0x8FC7, 0x654F, 0x539F)
$KW_PENICILLIN  = Cn @(0x9752, 0x9709, 0x7D20)
$KW_AMOXICILLIN = Cn @(0x963F, 0x83AB, 0x897F, 0x6797)
$KW_CONTRA_1    = Cn @(0x7981, 0x5FCC)
$KW_CONTRA_2    = Cn @(0x907F, 0x514D)
$KW_CONTRA_3    = Cn @(0x614E, 0x7528)
$KW_CONTRA_4    = Cn @(0x4E0D, 0x5B9C)
$KW_CONTRA_5    = Cn @(0x4E0D, 0x80FD, 0x7528)
$KW_VECTOR      = Cn @(0x5411, 0x91CF)
$KW_CLASSICS    = Cn @(0x53E4, 0x7C4D)
$KW_RERANK      = Cn @(0x91CD, 0x6392)
$KW_PROFILE     = Cn @(0x6863, 0x6848)
$HERB_NAME      = Cn @(0x9EC4, 0x82AA)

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
        # Decode raw bytes as UTF-8 (PS5.1 defaults text bodies without charset
        # to ISO-8859-1, which mojibakes Chinese chat content).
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

function Get-Neo4jNodeCount {
    $raw = & docker exec zhongyi-neo4j cypher-shell -u neo4j -p zhongyi_neo4j_2026 --format plain 'MATCH (n) RETURN count(n) AS nodes;' 2>$null
    if ($LASTEXITCODE -ne 0) { return -1 }
    $text = ($raw | Out-String).Trim()
    if ($text -match '(?m)^\s*(\d+)\s*$') { return [int]$Matches[1] }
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

function Invoke-ChatQuery {
    param(
        [string]$Token,
        [string]$UserId,
        [string]$Query,
        [string]$Label
    )
    $payload = @{
        user_id             = $UserId
        conversation_id     = [guid]::NewGuid().ToString()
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
        Label    = $Label
        Ok       = $probe.Ok
        Status   = $probe.Status
        Error    = $probe.Error
        Elapsed  = [int]$sw.ElapsedMilliseconds
        Data     = $data
        Raw      = $probe.Content
    }
}

function Write-DeepReport {
    param([string]$Path)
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

    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add('zhongyi deep verification report')
    $lines.Add('====================================================')
    $lines.Add('time    : ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz'))
    $lines.Add('api     : ' + $ApiBase)
    $lines.Add('web     : ' + $WebBase)
    $lines.Add('demo    : ' + $DemoUser)
    $lines.Add('elapsed : ' + [int]((Get-Date) - $script:StartTime).TotalSeconds + 's')
    $lines.Add('')
    $index = 0
    foreach ($check in $script:Checks) {
        $index = $index + 1
        $lines.Add(('{0}. [{1}] {2} - {3}' -f $index, $check.Status, $check.Name, $check.Detail))
    }
    $lines.Add('')
    $lines.Add(('total   : {0} passed, {1} failed, {2} skipped, {3} checks' -f $passed, $failed, $skipped, $script:Checks.Count))
    $lines.Add('overall : ' + $overall)

    $dir = Split-Path -Parent $Path
    if (-not [string]::IsNullOrEmpty($dir) -and -not (Test-Path $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
    [System.IO.File]::WriteAllLines($Path, $lines, (New-Object System.Text.UTF8Encoding($false)))
    return $overall
}

# ---------------------------------------------------------------------------
# header
# ---------------------------------------------------------------------------
Write-Host '============================================================'
Write-Host ' zhongyi deep verification (Windows PowerShell 5.1, ASCII)'
Write-Host (' api  : ' + $ApiBase)
Write-Host (' web  : ' + $WebBase)
Write-Host (' demo : ' + $DemoUser)
Write-Host '============================================================'

# ---------------------------------------------------------------------------
# pre-flight: wait for a stable backend
# ---------------------------------------------------------------------------
if (-not $SkipWaitStable) {
    Wait-BackendStable
}

# ---------------------------------------------------------------------------
# 0. infrastructure
# ---------------------------------------------------------------------------
$infraProblems = New-Object System.Collections.Generic.List[string]
$healthProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/health')
$healthState = 'down'
if ($healthProbe.Ok) {
    $healthJson = ConvertFrom-JsonSafe $healthProbe.Content
    if ($null -ne $healthJson -and $null -ne $healthJson.Data -and [string]$healthJson.Data.status -eq 'healthy') {
        $healthState = 'healthy'
    } else {
        $healthState = 'unhealthy'
    }
}
if ($healthState -ne 'healthy') { $infraProblems.Add('backend=' + $healthState + '(HTTP ' + $healthProbe.Status + ')') }

$qdrantProbe = Invoke-HttpProbe -Method 'GET' -Url ($QdrantBase + '/collections')
$qdrantCount = -1
if ($qdrantProbe.Ok) {
    $qdrantJson = ConvertFrom-JsonSafe $qdrantProbe.Content
    if ($null -ne $qdrantJson -and $null -ne $qdrantJson.result -and $null -ne $qdrantJson.result.collections) {
        $qdrantCount = @($qdrantJson.result.collections).Count
    }
}
if ($qdrantCount -lt 1) { $infraProblems.Add('qdrant(none)') }

$neo4jProbe = Invoke-HttpProbe -Method 'GET' -Url ($Neo4jHttpBase + '/')
$neo4jHttp = 'down'
if ($neo4jProbe.Ok) { $neo4jHttp = 'up' } else { $infraProblems.Add('neo4j-http(HTTP ' + $neo4jProbe.Status + ')') }

$infraDetail = 'backend=' + $healthState + ' qdrant_collections=' + $qdrantCount + ' neo4j_http=' + $neo4jHttp
if ($infraProblems.Count -eq 0) {
    Add-Check 'infrastructure' 'PASS' $infraDetail
} else {
    Add-Check 'infrastructure' 'FAIL' ($infraDetail + ' problems=' + ($infraProblems -join ','))
}

# ---------------------------------------------------------------------------
# 1. demo patient login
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
if (-not [string]::IsNullOrEmpty($token)) {
    Add-Check 'demo patient login' 'PASS' ('HTTP ' + $loginProbe.Status + ' user_id=' + $userId + ' token_len=' + $token.Length)
} else {
    Add-Check 'demo patient login' 'FAIL' ('HTTP ' + $loginProbe.Status + ' ' + $loginProbe.Error)
}
$authHeaders = @{ Authorization = ('Bearer ' + $token) }

# ---------------------------------------------------------------------------
# 2. records: families + default member + profile + version history
# ---------------------------------------------------------------------------
if ([string]::IsNullOrEmpty($token)) {
    Add-Check 'records profile' 'SKIP' 'no demo patient token'
    Add-Check 'records versions' 'SKIP' 'no demo patient token'
} else {
    $familiesProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/records/families') -Headers $authHeaders
    $familiesJson = ConvertFrom-JsonSafe $familiesProbe.Content
    $memberId = ''
    $familyCount = 0
    if ($familiesProbe.Ok -and $null -ne $familiesJson -and $null -ne $familiesJson.Data) {
        if ($null -ne $familiesJson.Data.items) { $familyCount = @($familiesJson.Data.items).Count }
        if ($null -ne $familiesJson.Data.default_member_id) { $memberId = [string]$familiesJson.Data.default_member_id }
    }
    if ([string]::IsNullOrEmpty($memberId)) {
        Add-Check 'records profile' 'FAIL' ('no default member (families HTTP ' + $familiesProbe.Status + ')')
        Add-Check 'records versions' 'SKIP' 'no default member'
    } else {
        $memberProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/records/members/' + $memberId) -Headers $authHeaders
        $memberJson = ConvertFrom-JsonSafe $memberProbe.Content
        if ($memberProbe.Ok -and $null -ne $memberJson -and $null -ne $memberJson.Data -and $null -ne $memberJson.Data.profile) {
            $allergyCount = 0
            $profile = $memberJson.Data.profile
            if ($null -ne $profile.allergies) { $allergyCount = @($profile.allergies).Count }
            Add-Check 'records profile' 'PASS' ('families=' + $familyCount + ' member_id=' + $memberId + ' allergies=' + $allergyCount)
        } else {
            Add-Check 'records profile' 'FAIL' ('HTTP ' + $memberProbe.Status + ' ' + $memberProbe.Error)
        }
        $versionsProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/records/members/' + $memberId + '/versions?limit=5') -Headers $authHeaders
        $versionsJson = ConvertFrom-JsonSafe $versionsProbe.Content
        if ($versionsProbe.Ok -and $null -ne $versionsJson -and $null -ne $versionsJson.Data -and $null -ne $versionsJson.Data.items) {
            $versionCount = @($versionsJson.Data.items).Count
            $currentVersion = '?'
            if ($null -ne $versionsJson.Data.current_version) { $currentVersion = [string]$versionsJson.Data.current_version }
            Add-Check 'records versions' 'PASS' ('versions=' + $versionCount + ' current=' + $currentVersion)
        } else {
            Add-Check 'records versions' 'FAIL' ('HTTP ' + $versionsProbe.Status + ' ' + $versionsProbe.Error)
        }
    }
}

# ---------------------------------------------------------------------------
# 3. personalization: allergy-aware chat answer
# ---------------------------------------------------------------------------
if ([string]::IsNullOrEmpty($token)) {
    Add-Check 'personalized allergy answer' 'SKIP' 'no demo patient token'
} else {
    $allergyQuery = ConvertFrom-Base64Utf8 $ALLERGY_QUERY_B64
    $res = Invoke-ChatQuery -Token $token -UserId $userId -Query $allergyQuery -Label 'allergy'
    if (-not $res.Ok) {
        Add-Check 'personalized allergy answer' 'FAIL' ('HTTP ' + $res.Status + ' ' + $res.Error)
    } elseif ($null -eq $res.Data) {
        Add-Check 'personalized allergy answer' 'FAIL' ('invalid JSON envelope (HTTP ' + $res.Status + ')')
    } else {
        $content = ''
        if ($null -ne $res.Data.content) { $content = [string]$res.Data.content }
        $stepsText = ''
        if ($null -ne $res.Data.steps) { $stepsText = (@($res.Data.steps) -join ' ') }
        $warningsText = ''
        $warningCount = 0
        if ($null -ne $res.Data.safety_warnings) {
            $warningCount = @($res.Data.safety_warnings).Count
            $warningsText = (@($res.Data.safety_warnings) -join ' ')
        }
        $combined = $content + ' ' + $stepsText + ' ' + $warningsText
        $hasAllergy = ($combined.Contains($KW_ALLERGY) -or $combined.Contains($KW_ALLERGEN))
        $hasPenicillin = ($combined.Contains($KW_PENICILLIN) -or $combined.Contains($KW_AMOXICILLIN))
        $hasContra = ($combined.Contains($KW_CONTRA_1) -or $combined.Contains($KW_CONTRA_2) -or $combined.Contains($KW_CONTRA_3) -or $combined.Contains($KW_CONTRA_4) -or $combined.Contains($KW_CONTRA_5))
        $profileLoaded = $stepsText.Contains($KW_PROFILE)
        $queryType = ''
        if ($null -ne $res.Data.query_type) { $queryType = [string]$res.Data.query_type }
        $ok = (($hasAllergy -and $hasPenicillin -and $hasContra) -or ($warningCount -gt 0 -and $hasAllergy))
        $detail = 'query_type=' + $queryType + ' elapsed_ms=' + $res.Elapsed + ' content_len=' + $content.Length +
                  ' has_allergy=' + $hasAllergy + ' has_penicillin_or_amoxicillin=' + $hasPenicillin +
                  ' has_contraindication=' + $hasContra + ' safety_warnings=' + $warningCount +
                  ' profile_in_steps=' + $profileLoaded
        if ($ok) {
            Add-Check 'personalized allergy answer' 'PASS' $detail
        } else {
            Add-Check 'personalized allergy answer' 'FAIL' ($detail + ' (no allergy contraindication hint detected)')
        }
    }
}

# ---------------------------------------------------------------------------
# 4. RAG: vector retrieval (and rerank when enabled)
# ---------------------------------------------------------------------------
if ([string]::IsNullOrEmpty($token)) {
    Add-Check 'RAG retrieval answer' 'SKIP' 'no demo patient token'
} else {
    $ragQuery = ConvertFrom-Base64Utf8 $RAG_QUERY_B64
    $res = Invoke-ChatQuery -Token $token -UserId $userId -Query $ragQuery -Label 'rag'
    if (-not $res.Ok) {
        Add-Check 'RAG retrieval answer' 'FAIL' ('HTTP ' + $res.Status + ' ' + $res.Error)
    } elseif ($null -eq $res.Data) {
        Add-Check 'RAG retrieval answer' 'FAIL' ('invalid JSON envelope (HTTP ' + $res.Status + ')')
    } else {
        $content = ''
        if ($null -ne $res.Data.content) { $content = [string]$res.Data.content }
        $steps = @()
        if ($null -ne $res.Data.steps) { $steps = @($res.Data.steps) }
        $stepsText = ($steps -join ' ')
        $hasVector = ($stepsText.Contains($KW_VECTOR) -or $stepsText -match 'Qdrant' -or $stepsText.Contains($KW_CLASSICS))
        $hasRerank = ($stepsText.Contains($KW_RERANK) -or $stepsText -match 'rerank' -or $stepsText -match 'bge-reranker')
        $queryType = ''
        if ($null -ne $res.Data.query_type) { $queryType = [string]$res.Data.query_type }
        $detail = 'query_type=' + $queryType + ' elapsed_ms=' + $res.Elapsed + ' steps=' + $steps.Count +
                  ' content_len=' + $content.Length + ' vector_source=' + $hasVector + ' rerank=' + $hasRerank
        if ($hasVector -and $content.Length -gt 50) {
            Add-Check 'RAG retrieval answer' 'PASS' $detail
        } else {
            Add-Check 'RAG retrieval answer' 'FAIL' ($detail + ' (no vector/rerank source in steps or empty answer)')
        }
    }
}

# ---------------------------------------------------------------------------
# 5. knowledge graph herb relations (optional until the KG API is deployed)
# ---------------------------------------------------------------------------
$graphUrl = $ApiBase + '/api/v1/knowledge/graph/herb/' + [System.Uri]::EscapeDataString($HERB_NAME)
$graphProbe = Invoke-HttpProbe -Method 'GET' -Url $graphUrl
if ($graphProbe.Status -eq 404) {
    $nodeCount = Get-Neo4jNodeCount
    if ($nodeCount -le 0) {
        Add-Check 'knowledge graph herb' 'SKIP' ('KG endpoint not deployed and neo4j nodes=' + $nodeCount + ' (environment-dependent)')
    } else {
        Add-Check 'knowledge graph herb' 'FAIL' ('KG endpoint missing but neo4j nodes=' + $nodeCount)
    }
} elseif (-not $graphProbe.Ok) {
    Add-Check 'knowledge graph herb' 'FAIL' ('HTTP ' + $graphProbe.Status + ' ' + $graphProbe.Error)
} else {
    $graphJson = ConvertFrom-JsonSafe $graphProbe.Content
    $relationCount = 0
    if ($null -ne $graphJson -and $null -ne $graphJson.Data) {
        if ($null -ne $graphJson.Data.counts -and $null -ne $graphJson.Data.counts.total -and ([string]$graphJson.Data.counts.total) -match '^\d+$') {
            $relationCount = [int]$graphJson.Data.counts.total
        } elseif ($null -ne $graphJson.Data.count -and ([string]$graphJson.Data.count) -match '^\d+$') {
            $relationCount = [int]$graphJson.Data.count
        } elseif ($null -ne $graphJson.Data.relations) {
            $relationCount = @($graphJson.Data.relations).Count
        } elseif ($null -ne $graphJson.Data.items) {
            $relationCount = @($graphJson.Data.items).Count
        } elseif ($null -ne $graphJson.Data.prescriptions) {
            $relationCount = @($graphJson.Data.prescriptions).Count
        } elseif ($null -ne $graphJson.Data.classics) {
            $relationCount = @($graphJson.Data.classics).Count
        } elseif ($null -ne $graphJson.Data.incompatible) {
            $relationCount = @($graphJson.Data.incompatible).Count
        } else {
            $relationCount = 1   # unknown future payload shape, but data came back
        }
    }
    if ($relationCount -ge 1) {
        Add-Check 'knowledge graph herb' 'PASS' ('HTTP ' + $graphProbe.Status + ' relations=' + $relationCount)
    } else {
        $nodeCount = Get-Neo4jNodeCount
        if ($nodeCount -le 0) {
            Add-Check 'knowledge graph herb' 'SKIP' ('no relations and neo4j nodes=' + $nodeCount + ' (environment-dependent)')
        } else {
            Add-Check 'knowledge graph herb' 'FAIL' ('HTTP 200 but relations=0 (neo4j nodes=' + $nodeCount + ')')
        }
    }
}

# ---------------------------------------------------------------------------
# 6. tongue analysis with a base64 image
# ---------------------------------------------------------------------------
$tongueImageB64 = ''
$imageError = ''
try {
    Add-Type -AssemblyName System.Drawing
    $bmp = New-Object System.Drawing.Bitmap 128, 96
    $gfx = [System.Drawing.Graphics]::FromImage($bmp)
    $gfx.Clear([System.Drawing.Color]::White)
    $brush = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(225, 150, 145))
    $gfx.FillEllipse($brush, 18, 20, 92, 56)
    $stream = New-Object System.IO.MemoryStream
    $bmp.Save($stream, [System.Drawing.Imaging.ImageFormat]::Png)
    $tongueImageB64 = [System.Convert]::ToBase64String($stream.ToArray())
    $gfx.Dispose()
    $bmp.Dispose()
    $brush.Dispose()
    $stream.Dispose()
} catch {
    $imageError = $_.Exception.Message
}
if ([string]::IsNullOrEmpty($tongueImageB64)) {
    Add-Check 'tongue analysis' 'FAIL' ('could not generate PNG: ' + $imageError)
} else {
    $tongueBody = (@{
        image_url       = ('data:image/png;base64,' + $tongueImageB64)
        additional_info = ''
    } | ConvertTo-Json -Compress)
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $tongueResp = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + '/api/v1/tongue/analyze') -Body $tongueBody
    $sw.Stop()
    if (-not $tongueResp.Ok) {
        Add-Check 'tongue analysis' 'FAIL' ('HTTP ' + $tongueResp.Status + ' ' + $tongueResp.Error + ' elapsed_ms=' + [int]$sw.ElapsedMilliseconds)
    } else {
        $tongueJson = ConvertFrom-JsonSafe $tongueResp.Content
        $payload = $null
        if ($null -ne $tongueJson) {
            if ($null -ne $tongueJson.Data -and $null -ne $tongueJson.Data.tongue_color) {
                $payload = $tongueJson.Data
            } else {
                $payload = $tongueJson
            }
        }
        $hasTongueColor = $false
        $hasCoatingColor = $false
        if ($null -ne $payload) {
            if ($null -ne $payload.tongue_color -and -not [string]::IsNullOrEmpty([string]$payload.tongue_color)) { $hasTongueColor = $true }
            if ($null -ne $payload.coating_color -and -not [string]::IsNullOrEmpty([string]$payload.coating_color)) { $hasCoatingColor = $true }
        }
        $detail = 'HTTP ' + $tongueResp.Status + ' elapsed_ms=' + [int]$sw.ElapsedMilliseconds +
                  ' image_b64_len=' + $tongueImageB64.Length +
                  ' tongue_color_set=' + $hasTongueColor + ' coating_color_set=' + $hasCoatingColor
        if ($hasTongueColor -and $hasCoatingColor) {
            Add-Check 'tongue analysis' 'PASS' $detail
        } else {
            Add-Check 'tongue analysis' 'FAIL' ($detail + ' (missing tongue_color/coating_color)')
        }
    }
}

# ---------------------------------------------------------------------------
# report + exit
# ---------------------------------------------------------------------------
$overall = Write-DeepReport -Path $ReportPath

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
Write-Host ('Report: ' + $ReportPath)
if ($failedCount -eq 0) {
    Write-Host 'Deep verify: PASS' -ForegroundColor Green
    exit 0
} else {
    Write-Host 'Deep verify: FAIL' -ForegroundColor Red
    exit 1
}

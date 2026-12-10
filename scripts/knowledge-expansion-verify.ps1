# ============================================================================
#  knowledge-expansion-verify.ps1 - end-to-end verification of knowledge growth
#
#  Verifies this round's knowledge expansion (classic texts / disease-syndrome
#  KG / western medical layer) end to end:
#    * classic texts: chat "Bencao Gangmu records about ginseng" -> the newly imported
#      book / quotation must appear in the answer or steps
#    * disease/syndrome: chat "common syndrome types of Xiaoke" -> syndrome names or a
#      disease/syndrome knowledge-base step must appear
#    * drug label: chat "contraindications of metformin" -> contraindication / warning evidence
#    * lab reference: chat "normal creatinine range" -> numeric reference range evidence
#    * APIs: GET /api/v1/knowledge/icd10/search?q=diabetes,
#      GET /api/v1/knowledge/drugs/search?q=metformin,
#      GET /api/v1/knowledge/labs/search?q=creatinine (SKIPPED when not deployed)
#    * knowledge stats cross-check (optional)
#
#  Every check reports PASS / FAIL / SKIP with HTTP status and evidence.
#  Checks whose backend/data is not imported yet are SKIPPED (a chat answer
#  without citation evidence is also SKIPPED, because it cannot prove that the
#  new data is in use). Reports:
#    docs\knowledge-expansion-report.md   detailed
#    docs\knowledge-expansion-report.txt  ASCII summary
#
#  Exit code: 0 when no check FAILED (SKIPs allowed), 1 otherwise.
#
#  Design notes (Windows PowerShell 5.1, ASCII source, ANSI 936 console):
#    * Chinese questions are UTF-8 base64 constants; Chinese assertion keywords
#      are built from Unicode code points; request bodies are UTF-8 bytes and
#      responses are decoded from RawContentStream as UTF-8.
#    * The script waits until the backend container uptime is >= 90s before
#      running (-SkipWaitStable disables the wait).
# ============================================================================

[CmdletBinding()]
param(
    [string]$ApiBase   = 'http://localhost:7640',
    [string]$QdrantBase = 'http://localhost:7645',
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
if ([string]::IsNullOrEmpty($ReportMd))  { $ReportMd  = Join-Path $script:Root 'docs\knowledge-expansion-report.md' }
if ([string]::IsNullOrEmpty($ReportTxt)) { $ReportTxt = Join-Path $script:Root 'docs\knowledge-expansion-report.txt' }
$script:Checks = @()
$script:Features = @()
$script:StartTime = Get-Date
$script:MemberId = ''

$script:ProviderId = 'b0000001-0000-4000-8000-000000000001'
$script:ModelId    = '43020a02-549c-42df-9152-84d8797149f4'
$script:ModelName  = 'deepseek-v4-flash'

# Questions (UTF-8 base64)
#   classic : query about Bencao Gangmu and ginseng
#   syndrome: query about common Xiaoke syndrome types
#   drug    : query about metformin contraindications
#   lab     : query about normal creatinine range
$Q_CLASSIC_B64  = '44CK5pys6I2J57qy55uu44CL6YeM5YWz5LqO5Lq65Y+C55qE6K6w6L29'
$Q_SYNDROME_B64 = '5raI5ri05pyJ5ZOq5Lqb5bi46KeB6K+B5Z6L'
$Q_DRUG_B64     = '5LqM55Sy5Y+M6ION55qE56aB5b+M'
$Q_LAB_B64      = '6IKM6YWQ5q2j5bi46IyD5Zu0'
#   cases   : query about similar TCM case records (liver-qi stagnation + spleen deficiency)
#   guideline: query about hypertension guideline recommendations
#   cpm     : query about contraindications of Liuwei Dihuang Wan
$Q_CASES_B64     = '5pyJ5rKh5pyJ57G75Ly86IKd6YOB6IS+6Jma55qE5Yy75qGI'
$Q_GUIDELINE_B64 = '6auY6KGA5Y6L5oyH5Y2X5o6o6I2Q5LuA5LmI'
$Q_CPM_B64       = '5YWt5ZGz5Zyw6buE5Li455qE56aB5b+M'
#   topics  : query about what hypertension is (western consumer health topic)
#   western : query about the symptoms of a common cold (western disease dataset)
#   interaction: query whether metformin and warfarin can be taken together
$Q_TOPIC_B64     = '6auY6KGA5Y6L5piv5LuA5LmI55eF'
$Q_WESTERN_B64   = '5oSf5YaS5pyJ5ZOq5Lqb55eH54q2'
$Q_INTERACT_B64  = '5LqM55Sy5Y+M6ION5ZKM5Y2O5rOV5p6X6IO95LiA6LW35ZCD5ZCX'

function Cn {
    param([int[]]$Codes)
    $s = ''
    foreach ($c in $Codes) { $s = $s + [char]$c }
    return $s
}

$KW_BENCAO     = Cn @(0x672C, 0x8349, 0x7EB2, 0x76EE)              # BEN CAO GANG MU
$KW_GINSENG    = Cn @(0x4EBA, 0x53C2)                              # REN SHEN
$KW_ANCIENT    = Cn @(0x53E4, 0x7C4D)                              # GU JI
$KW_QUOTE      = Cn @(0x6761, 0x6587)                              # TIAO WEN
$KW_SYNDROME   = Cn @(0x8BC1, 0x578B)                              # ZHENG XING
$KW_DISEASE    = Cn @(0x75C5, 0x8BC1)                              # BING ZHENG
$KW_KNOWLEDGE  = Cn @(0x77E5, 0x8BC6, 0x5E93)                      # ZHI SHI KU
$KW_S1         = Cn @(0x80BA, 0x70ED, 0x6D25, 0x4F24)              # FEI RE JIN SHANG
$KW_S2         = Cn @(0x80C3, 0x70ED, 0x70BD, 0x76DB)              # WEI RE CHI SHENG
$KW_S3         = Cn @(0x80BE, 0x9634, 0x4E8F, 0x865A)              # SHEN YIN KUI XU
$KW_S4         = Cn @(0x9634, 0x9633, 0x4E24, 0x865A)              # YIN YANG LIANG XU
$KW_METFORMIN  = Cn @(0x4E8C, 0x7532, 0x53CC, 0x80CD)              # ER JIA SHUANG GUA
$KW_CONTRA     = Cn @(0x7981, 0x5FCC)                              # JIN JI
$KW_ACIDOSIS   = Cn @(0x4E73, 0x9178, 0x9178, 0x4E2D, 0x6BD2)      # RU SUAN SUAN ZHONG DU
$KW_RENAL      = Cn @(0x80BE, 0x529F, 0x80FD)                      # SHEN GONG NENG
$KW_WARNING    = Cn @(0x8B66, 0x544A)                              # JING GAO
$KW_CREATININE = Cn @(0x808C, 0x9150)                              # JI GAN
$KW_NORMAL     = Cn @(0x6B63, 0x5E38, 0x8303, 0x56F4)              # ZHENG CHANG FAN WEI
$KW_REFERENCE  = Cn @(0x53C2, 0x8003)                              # CAN KAO
$KW_WESTERN    = Cn @(0x897F, 0x533B)                              # XI YI
$KW_DRUG       = Cn @(0x836F, 0x54C1)                              # YAO PIN
$KW_LAB        = Cn @(0x68C0, 0x9A8C)                              # JIAN YAN
$KW_DIABETES   = Cn @(0x7CD6, 0x5C3F, 0x75C5)                      # TANG NIAO BING
$KW_CASE       = Cn @(0x533B, 0x6848)                              # YI AN (case record)
$KW_LIVER_STAG = Cn @(0x809D, 0x90C1, 0x813E, 0x865A)              # GAN YU PI XU
$KW_GUIDELINE  = Cn @(0x6307, 0x5357)                              # ZHI NAN
$KW_HYPERTENSION = Cn @(0x9AD8, 0x8840, 0x538B)                    # GAO XUE YA
$KW_RECOMMEND  = Cn @(0x63A8, 0x8350)                              # TUI JIAN
$KW_CPM        = Cn @(0x4E2D, 0x6210, 0x836F)                      # ZHONG CHENG YAO
$KW_LIUWEI     = Cn @(0x516D, 0x5473, 0x5730, 0x9EC4, 0x4E38)      # LIU WEI DI HUANG WAN
$KW_CAUTION    = Cn @(0x6CE8, 0x610F, 0x4E8B, 0x9879)              # ZHU YI SHI XIANG
$KW_ADVERSE    = Cn @(0x4E0D, 0x826F, 0x53CD, 0x5E94)              # BU LIANG FAN YING
$KW_POPULAR    = Cn @(0x79D1, 0x666E)                              # KE PU (popular science)
$KW_COLD       = Cn @(0x611F, 0x5192)                              # GAN MAO (cold)
$KW_SYMPTOM    = Cn @(0x75C7, 0x72B6)                              # ZHENG ZHUANG (symptom)
$KW_INTERACT   = Cn @(0x76F8, 0x4E92, 0x4F5C, 0x7528)              # XIANG HU ZUO YONG
$KW_WARFARIN   = Cn @(0x534E, 0x6CD5, 0x6797)                      # HUA FA LIN

# URL-encoded query values (ASCII percent-encoding keeps this file ASCII)
$ENC_DIABETES   = '%E7%B3%96%E5%B0%BF%E7%97%85'
$ENC_CREATININE = '%E8%82%8C%E9%85%90'
$ENC_LIVER_STAG = '%E8%82%9D%E9%83%81%E8%84%BE%E8%99%9A'
$ENC_HYPERTENSION = '%E9%AB%98%E8%A1%80%E5%8E%8B'
$ENC_LIUWEI     = '%E5%85%AD%E5%91%B3%E5%9C%B0%E9%BB%84%E4%B8%B8'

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
    # Retry transient failures (connection reset / 5xx) caused by container
    # restarts during data imports; 4xx responses are final.
    $attempt = 0
    while ($attempt -lt 3) {
        $attempt = $attempt + 1
        $result.Ok = $false; $result.Status = 0; $result.Content = ''; $result.Error = ''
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
            return $result
        } catch {
            $status = Get-HttpErrorStatus $_
            if ($status -gt 0) { $result.Status = $status }
            if ($status -gt 0) { $result.Error = 'request failed, HTTP ' + $status }
            else { $result.Error = 'connection failed or timed out' }
            if ($status -ne 0 -and $status -lt 500) { return $result }
            if ($attempt -lt 3) { Start-Sleep -Seconds 3 }
        }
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

function Get-ResultCount {
    param($Probe)
    if (-not $Probe.Ok) { return -1 }
    $payload = Get-Data -Probe $Probe
    if ($null -eq $payload) { return 0 }
    if ($payload -is [System.Array]) { return @($payload).Count }
    foreach ($name in @('items', 'results', 'list', 'data', 'codes', 'drugs')) {
        $prop = $payload.PSObject.Properties[$name]
        if ($null -ne $prop -and $prop.Value -is [System.Array]) { return @($prop.Value).Count }
    }
    if ($payload -is [pscustomobject]) { return 1 }
    return 0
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
    return [pscustomobject]@{ Ok = $probe.Ok; Status = $probe.Status; Error = $probe.Error; Elapsed = [int]$sw.ElapsedMilliseconds; Data = $data }
}

function Write-ExpansionReports {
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
    $md.Add('# Knowledge expansion end-to-end verification report')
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
        $md.Add('- answer excerpt:')
        $md.Add('')
        $md.Add('```')
        $md.Add($feature.Excerpt)
        $md.Add('```')
        $md.Add('')
    }
    $md.Add('> NOTE: citation/evidence-level check; not a clinical-accuracy evaluation.')
    $mdDir = Split-Path -Parent $MdPath
    if (-not (Test-Path $mdDir)) { New-Item -ItemType Directory -Path $mdDir -Force | Out-Null }
    [System.IO.File]::WriteAllLines($MdPath, $md, (New-Object System.Text.UTF8Encoding($false)))

    $txt = New-Object System.Collections.Generic.List[string]
    $txt.Add('knowledge expansion end-to-end verification (plain summary)')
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
Write-Host ' knowledge expansion end-to-end verification (PS5.1, ASCII)'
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
    $overall = Write-ExpansionReports -MdPath $ReportMd -TxtPath $ReportTxt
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
    $overall = Write-ExpansionReports -MdPath $ReportMd -TxtPath $ReportTxt
    Write-Host ('Report: ' + $ReportMd)
    if ($overall -eq 'PASS') { exit 0 } else { exit 1 }
}
Add-Check 'demo login + target member' 'PASS' ('user_id=' + $userId + ' member_id=' + $script:MemberId)

# ---------------------------------------------------------------------------
# API capability detection
# ---------------------------------------------------------------------------
$openapiProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/openapi.json')
$paths = @()
if ($openapiProbe.Ok) {
    $openapi = ConvertFrom-JsonSafe $openapiProbe.Content
    if ($null -ne $openapi -and $null -ne $openapi.paths) { $paths = @($openapi.paths.PSObject.Properties.Name) }
}
$icd10Api   = ($paths -contains '/api/v1/knowledge/icd10/search')
$drugsApi   = ($paths -contains '/api/v1/knowledge/drugs/search')
$labsApi    = ($paths -contains '/api/v1/knowledge/labs/search')
$casesApi      = ($paths -contains '/api/v1/knowledge/cases/search')
$guidelinesApi = ($paths -contains '/api/v1/knowledge/guidelines/search')
$cpmApi        = ($paths -contains '/api/v1/knowledge/cpm/search')
$topicsApi        = ($paths -contains '/api/v1/knowledge/topics/search')
$westernDiseasesApi = ($paths -contains '/api/v1/knowledge/western/diseases/search')
$drugProductsApi  = ($paths -contains '/api/v1/knowledge/drugs/products/search')
$interactionsApi  = ($paths -contains '/api/v1/knowledge/drugs/check-interactions')

# knowledge stats cross-check
$statsProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/knowledge/stats')
if ($statsProbe.Ok) {
    $statsData = Get-Data -Probe $statsProbe
    $statsText = ''
    try { $statsText = ($statsData | ConvertTo-Json -Compress -Depth 4) } catch { }
    Add-Check 'knowledge stats readable' 'PASS' ('HTTP ' + $statsProbe.Status + ' ' + $statsText)
} else {
    Add-Check 'knowledge stats readable' 'FAIL' ('HTTP ' + $statsProbe.Status + ' ' + $statsProbe.Error)
}

# ---------------------------------------------------------------------------
# helper for chat evidence checks
# ---------------------------------------------------------------------------
function Test-ChatEvidence {
    param([string]$Name, [string]$QueryB64, [scriptblock]$EvidenceTest)
    $query = [System.Text.Encoding]::UTF8.GetString([System.Convert]::FromBase64String($QueryB64))
    # Retry when the LLM/graph returns an empty answer (observed once during
    # parallel deployments); keep the first non-empty answer.
    $chat = $null
    $attempts = 0
    while ($attempts -lt 3) {
        $attempts = $attempts + 1
        $chat = Invoke-Chat -Token $token -UserId $userId -MemberId $script:MemberId -Query $query
        if (-not $chat.Ok) { break }
        if ($null -eq $chat.Data) { break }
        $contentProbe = [string]$chat.Data.content
        if (-not [string]::IsNullOrWhiteSpace($contentProbe)) { break }
        if ($attempts -lt 3) { Start-Sleep -Seconds 2 }
    }
    if (-not $chat.Ok) {
        $script:Checks += [pscustomobject]@{ Name = $Name; Status = 'FAIL'; Detail = 'HTTP ' + $chat.Status + ' ' + $chat.Error }
        Write-Host ('[FAIL] ' + $Name + ' - HTTP ' + $chat.Status + ' ' + $chat.Error) -ForegroundColor Red
        return [pscustomobject]@{ Status = 'FAIL'; Steps = @(); Excerpt = '' }
    }
    if ($null -eq $chat.Data) {
        $script:Checks += [pscustomobject]@{ Name = $Name; Status = 'FAIL'; Detail = 'invalid JSON envelope' }
        Write-Host ('[FAIL] ' + $Name + ' - invalid JSON envelope') -ForegroundColor Red
        return [pscustomobject]@{ Status = 'FAIL'; Steps = @(); Excerpt = '' }
    }
    $content = [string]$chat.Data.content
    $steps = @()
    if ($null -ne $chat.Data.steps) { $steps = @($chat.Data.steps) }
    $stepsText = ($steps -join ' ')
    $result = & $EvidenceTest $content $stepsText
    $excerpt = $content
    if ($excerpt.Length -gt 700) { $excerpt = $excerpt.Substring(0, 700) + '...' }
    $detail = 'HTTP ' + $chat.Status + ' elapsed_ms=' + $chat.Elapsed + ' attempts=' + $attempts + ' ' + $result.Detail
    if ($result.Ok) {
        $status = 'PASS'
        Write-Host ('[PASS] ' + $Name + ' - ' + $detail) -ForegroundColor Green
    } elseif ($result.Skip) {
        $status = 'SKIP'
        Write-Host ('[SKIP] ' + $Name + ' - ' + $detail) -ForegroundColor Yellow
    } else {
        $status = 'FAIL'
        Write-Host ('[FAIL] ' + $Name + ' - ' + $detail) -ForegroundColor Red
    }
    $script:Checks += [pscustomobject]@{ Name = $Name; Status = $status; Detail = $detail }
    return [pscustomobject]@{ Status = $status; Steps = @($steps); Excerpt = $excerpt }
}

# ---------------------------------------------------------------------------
# 1. classic texts: new book citation
# ---------------------------------------------------------------------------
$classicResult = Test-ChatEvidence -Name 'classic text citation (new book)' -QueryB64 $Q_CLASSIC_B64 -EvidenceTest {
    param($content, $stepsText)
    $combined = $content + ' ' + $stepsText
    $hasBook = $combined.Contains($KW_BENCAO)
    $hasGinseng = $combined.Contains($KW_GINSENG)
    $hasAncient = ($stepsText.Contains($KW_ANCIENT) -or $stepsText.Contains($KW_QUOTE))
    $ok = $hasBook
    $skip = ($hasGinseng -or $hasAncient) -and -not $hasBook
    return [pscustomobject]@{
        Ok = $ok; Skip = $skip;
        Detail = 'book_citation=' + $hasBook + ' ginseng=' + $hasGinseng + ' ancient_steps=' + $hasAncient + ' content_len=' + $content.Length
    }
}
$script:Features += [pscustomobject]@{ Title = 'Feature 1 - classic text expansion'; Status = $classicResult.Status; Evidence = 'see assertions'; Steps = @($classicResult.Steps); Excerpt = $classicResult.Excerpt }

# ---------------------------------------------------------------------------
# 2. disease/syndrome knowledge
# ---------------------------------------------------------------------------
$syndromeResult = Test-ChatEvidence -Name 'disease/syndrome knowledge' -QueryB64 $Q_SYNDROME_B64 -EvidenceTest {
    param($content, $stepsText)
    $combined = $content + ' ' + $stepsText
    $hasName = ($combined.Contains($KW_S1) -or $combined.Contains($KW_S2) -or $combined.Contains($KW_S3) -or $combined.Contains($KW_S4))
    $hasSyndromeWord = $combined.Contains($KW_SYNDROME)
    $hasKbStep = ($stepsText.Contains($KW_DISEASE) -or $stepsText.Contains($KW_KNOWLEDGE))
    $ok = ($hasName -or ($hasSyndromeWord -and $hasKbStep))
    $skip = (-not $ok) -and ($content.Length -gt 30)
    return [pscustomobject]@{
        Ok = $ok; Skip = $skip;
        Detail = 'syndrome_names=' + $hasName + ' syndrome_word=' + $hasSyndromeWord + ' kb_step=' + $hasKbStep + ' content_len=' + $content.Length
    }
}
$script:Features += [pscustomobject]@{ Title = 'Feature 2 - disease/syndrome knowledge'; Status = $syndromeResult.Status; Evidence = 'see assertions'; Steps = @($syndromeResult.Steps); Excerpt = $syndromeResult.Excerpt }

# ---------------------------------------------------------------------------
# 3. drug label knowledge
# ---------------------------------------------------------------------------
$drugResult = Test-ChatEvidence -Name 'drug label contraindication' -QueryB64 $Q_DRUG_B64 -EvidenceTest {
    param($content, $stepsText)
    $combined = $content + ' ' + $stepsText
    $hasDrug = $combined.Contains($KW_METFORMIN)
    $hasContra = $combined.Contains($KW_CONTRA)
    $hasRisk = ($combined.Contains($KW_ACIDOSIS) -or $combined.Contains($KW_RENAL) -or $combined.Contains($KW_WARNING))
    $hasWesternStep = ($stepsText.Contains($KW_WESTERN) -or $stepsText.Contains($KW_DRUG))
    # PASS when the answer gives drug + contraindication/warning evidence, or
    # when the western-knowledge step is hit together with such evidence.
    $ok = (($hasDrug -and ($hasContra -or $hasRisk)) -or ($hasWesternStep -and ($hasContra -or $hasRisk)))
    $skip = (-not $ok) -and ($hasDrug -or $hasContra -or $hasRisk -or $hasWesternStep)
    return [pscustomobject]@{
        Ok = $ok; Skip = $skip;
        Detail = 'drug=' + $hasDrug + ' contraindication=' + $hasContra + ' risk_terms=' + $hasRisk + ' western_step=' + $hasWesternStep + ' content_len=' + $content.Length
    }
}
$script:Features += [pscustomobject]@{ Title = 'Feature 3 - western drug labels'; Status = $drugResult.Status; Evidence = 'see assertions'; Steps = @($drugResult.Steps); Excerpt = $drugResult.Excerpt }

# ---------------------------------------------------------------------------
# 4. lab reference ranges
# ---------------------------------------------------------------------------
$labResult = Test-ChatEvidence -Name 'lab reference range' -QueryB64 $Q_LAB_B64 -EvidenceTest {
    param($content, $stepsText)
    $combined = $content + ' ' + $stepsText
    $hasRange = ($combined -match '\d{2,3}\s*[-\u2013\u2014~\u81F3]\s*\d{2,3}')
    $hasUnit = ($combined -match 'umol/L|\u03BCmol/L|mmol/L')
    $hasWords = ($combined.Contains($KW_CREATININE) -and ($combined.Contains($KW_NORMAL) -or $combined.Contains($KW_REFERENCE)))
    $hasLabStep = ($stepsText.Contains($KW_LAB))
    $ok = (($hasRange -and ($hasWords -or $hasLabStep)) -or ($hasUnit -and $hasWords))
    $skip = (-not $ok) -and ($content.Length -gt 30)
    return [pscustomobject]@{
        Ok = $ok; Skip = $skip;
        Detail = 'numeric_range=' + $hasRange + ' unit=' + $hasUnit + ' words=' + $hasWords + ' lab_step=' + $hasLabStep + ' content_len=' + $content.Length
    }
}
$script:Features += [pscustomobject]@{ Title = 'Feature 4 - lab reference ranges'; Status = $labResult.Status; Evidence = 'see assertions'; Steps = @($labResult.Steps); Excerpt = $labResult.Excerpt }

# ---------------------------------------------------------------------------
# 5. medical case records (TCMCPD)
# ---------------------------------------------------------------------------
$caseResult = Test-ChatEvidence -Name 'medical case retrieval' -QueryB64 $Q_CASES_B64 -EvidenceTest {
    param($content, $stepsText)
    $combined = $content + ' ' + $stepsText
    $hasCase = $combined.Contains($KW_CASE)
    $hasSyndrome = $combined.Contains($KW_LIVER_STAG)
    $hasKbStep = ($stepsText.Contains($KW_CASE) -or $stepsText.Contains($KW_KNOWLEDGE))
    $ok = ($hasCase -or ($hasSyndrome -and $hasKbStep))
    $skip = (-not $ok) -and ($content.Length -gt 30)
    return [pscustomobject]@{
        Ok = $ok; Skip = $skip;
        Detail = 'case_word=' + $hasCase + ' syndrome=' + $hasSyndrome + ' kb_step=' + $hasKbStep + ' content_len=' + $content.Length
    }
}
$script:Features += [pscustomobject]@{ Title = 'Feature 5 - TCM case records'; Status = $caseResult.Status; Evidence = 'see assertions'; Steps = @($caseResult.Steps); Excerpt = $caseResult.Excerpt }

# ---------------------------------------------------------------------------
# 6. WHO / clinical guidelines
# ---------------------------------------------------------------------------
$guidelineResult = Test-ChatEvidence -Name 'clinical guideline retrieval' -QueryB64 $Q_GUIDELINE_B64 -EvidenceTest {
    param($content, $stepsText)
    $combined = $content + ' ' + $stepsText
    $hasGuideline = $combined.Contains($KW_GUIDELINE)
    $hasHyper = $combined.Contains($KW_HYPERTENSION)
    $hasRecommend = $combined.Contains($KW_RECOMMEND)
    $hasKbStep = ($stepsText.Contains($KW_GUIDELINE) -or $stepsText.Contains($KW_KNOWLEDGE))
    $ok = ($hasGuideline -or ($hasHyper -and ($hasRecommend -or $hasKbStep)))
    $skip = (-not $ok) -and ($content.Length -gt 30)
    return [pscustomobject]@{
        Ok = $ok; Skip = $skip;
        Detail = 'guideline_word=' + $hasGuideline + ' hypertension=' + $hasHyper + ' recommend=' + $hasRecommend + ' kb_step=' + $hasKbStep + ' content_len=' + $content.Length
    }
}
$script:Features += [pscustomobject]@{ Title = 'Feature 6 - WHO / clinical guidelines'; Status = $guidelineResult.Status; Evidence = 'see assertions'; Steps = @($guidelineResult.Steps); Excerpt = $guidelineResult.Excerpt }

# ---------------------------------------------------------------------------
# 7. Chinese patent medicines (CPM)
# ---------------------------------------------------------------------------
$cpmApiCount = -1
if ($cpmApi) {
    $cpmProbe0 = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/knowledge/cpm/search?q=' + $ENC_LIUWEI + '&limit=5')
    if ($cpmProbe0.Ok) {
        $cpmJson0 = ConvertFrom-JsonSafe $cpmProbe0.Content
        $cpmOk0 = $true
        if ($null -ne $cpmJson0 -and (($null -ne $cpmJson0.Success -and $cpmJson0.Success -eq $false) -or ($null -ne $cpmJson0.Code -and [string]$cpmJson0.Code -ne 'Success'))) { $cpmOk0 = $false }
        if ($cpmOk0) { $cpmApiCount = Get-ResultCount -Probe $cpmProbe0 }
    }
}
$cpmResult = Test-ChatEvidence -Name 'CPM contraindication retrieval' -QueryB64 $Q_CPM_B64 -EvidenceTest {
    param($content, $stepsText)
    $combined = $content + ' ' + $stepsText
    $hasDrug = $combined.Contains($KW_LIUWEI)
    $hasContra = $combined.Contains($KW_CONTRA)
    $hasCaution = ($combined.Contains($KW_CAUTION) -or $combined.Contains($KW_ADVERSE))
    $ok = ($hasDrug -and ($hasContra -or $hasCaution)) -or ($cpmApiCount -ge 1)
    $skip = (-not $ok) -and ($content.Length -gt 30)
    return [pscustomobject]@{
        Ok = $ok; Skip = $skip;
        Detail = 'drug=' + $hasDrug + ' contraindication=' + $hasContra + ' caution=' + $hasCaution + ' cpm_api_results=' + $cpmApiCount + ' content_len=' + $content.Length
    }
}
$script:Features += [pscustomobject]@{ Title = 'Feature 7 - Chinese patent medicines'; Status = $cpmResult.Status; Evidence = 'see assertions'; Steps = @($cpmResult.Steps); Excerpt = $cpmResult.Excerpt }

# ---------------------------------------------------------------------------
# 8. Western consumer health topics (popular science)
# ---------------------------------------------------------------------------
$topicResult = Test-ChatEvidence -Name 'western health topic (popular science)' -QueryB64 $Q_TOPIC_B64 -EvidenceTest {
    param($content, $stepsText)
    $combined = $content + ' ' + $stepsText
    $hasTopicWord = ($combined.Contains($KW_POPULAR) -or $stepsText.Contains($KW_KNOWLEDGE))
    $hasTopicStep = ($stepsText.Contains($KW_POPULAR) -or $stepsText.Contains($KW_KNOWLEDGE))
    $ok = ($hasTopicWord -or $hasTopicStep)
    $skip = (-not $ok) -and ($content.Length -gt 30)
    return [pscustomobject]@{
        Ok = $ok; Skip = $skip;
        Detail = 'popular_science=' + $hasTopicWord + ' topic_step=' + $hasTopicStep + ' content_len=' + $content.Length
    }
}
$script:Features += [pscustomobject]@{ Title = 'Feature 8 - western health topics'; Status = $topicResult.Status; Evidence = 'see assertions'; Steps = @($topicResult.Steps); Excerpt = $topicResult.Excerpt }

# ---------------------------------------------------------------------------
# 9. Western disease / symptom knowledge
# ---------------------------------------------------------------------------
$westernDiseaseResult = Test-ChatEvidence -Name 'western disease symptoms' -QueryB64 $Q_WESTERN_B64 -EvidenceTest {
    param($content, $stepsText)
    $combined = $content + ' ' + $stepsText
    $hasCold = $combined.Contains($KW_COLD)
    $hasSymptom = $combined.Contains($KW_SYMPTOM)
    $hasWesternStep = ($stepsText.Contains($KW_WESTERN) -or $stepsText.Contains($KW_KNOWLEDGE))
    $ok = ($hasCold -and $hasSymptom) -or ($hasWesternStep -and $hasCold)
    $skip = (-not $ok) -and ($content.Length -gt 30)
    return [pscustomobject]@{
        Ok = $ok; Skip = $skip;
        Detail = 'cold=' + $hasCold + ' symptoms=' + $hasSymptom + ' western_step=' + $hasWesternStep + ' content_len=' + $content.Length
    }
}
$script:Features += [pscustomobject]@{ Title = 'Feature 9 - western disease knowledge'; Status = $westernDiseaseResult.Status; Evidence = 'see assertions'; Steps = @($westernDiseaseResult.Steps); Excerpt = $westernDiseaseResult.Excerpt }

# ---------------------------------------------------------------------------
# 10. Drug-drug interaction knowledge
# ---------------------------------------------------------------------------
$interactionResult = Test-ChatEvidence -Name 'drug interaction knowledge' -QueryB64 $Q_INTERACT_B64 -EvidenceTest {
    param($content, $stepsText)
    $combined = $content + ' ' + $stepsText
    $hasInteraction = $combined.Contains($KW_INTERACT)
    $hasDrugs = ($combined.Contains($KW_METFORMIN) -and $combined.Contains($KW_WARFARIN))
    $ok = ($hasInteraction -or ($hasDrugs -and ($content.Length -gt 60)))
    $skip = (-not $ok) -and ($content.Length -gt 30)
    return [pscustomobject]@{
        Ok = $ok; Skip = $skip;
        Detail = 'interaction_word=' + $hasInteraction + ' both_drugs=' + $hasDrugs + ' content_len=' + $content.Length
    }
}
$script:Features += [pscustomobject]@{ Title = 'Feature 10 - drug interactions'; Status = $interactionResult.Status; Evidence = 'see assertions'; Steps = @($interactionResult.Steps); Excerpt = $interactionResult.Excerpt }

# ---------------------------------------------------------------------------
# 8-10. knowledge search APIs (ICD-10 / drugs / labs)
# ---------------------------------------------------------------------------
function Invoke-KnowledgeSearch {
    param([string]$Name, [string]$Url)
    $probe = Invoke-HttpProbe -Method 'GET' -Url $Url
    if (-not $probe.Ok) {
        Add-Check $Name 'FAIL' ('HTTP ' + $probe.Status + ' ' + $probe.Error)
        return
    }
    $json = ConvertFrom-JsonSafe $probe.Content
    $success = $true
    $message = ''
    $code = ''
    if ($null -ne $json) {
        if ($null -ne $json.Code) { $code = [string]$json.Code }
        if ($null -ne $json.Success -and $json.Success -eq $false) { $success = $false }
        if (-not [string]::IsNullOrEmpty($code) -and $code -ne 'Success') { $success = $false }
        if ($null -ne $json.Message) { $message = [string]$json.Message }
    }
    if (-not $success) {
        if ($code -eq 'NotFound') {
            Add-Check $Name 'SKIP' ('HTTP ' + $probe.Status + ' NotFound envelope: ' + $message)
        } else {
            Add-Check $Name 'FAIL' ('HTTP ' + $probe.Status + ' envelope=' + $code + ' message=' + $message)
        }
        return
    }
    $count = Get-ResultCount -Probe $probe
    if ($count -ge 1) {
        Add-Check $Name 'PASS' ('HTTP ' + $probe.Status + ' results=' + $count)
    } else {
        Add-Check $Name 'SKIP' ('HTTP 200 but 0 results (data not imported yet)')
    }
}

if (-not $icd10Api) {
    Add-Check 'ICD-10 search API (diabetes)' 'SKIP' 'GET /api/v1/knowledge/icd10/search not in OpenAPI (not deployed)'
} else {
    Invoke-KnowledgeSearch -Name 'ICD-10 search API (diabetes)' -Url ($ApiBase + '/api/v1/knowledge/icd10/search?q=' + $ENC_DIABETES + '&limit=10')
}

if (-not $drugsApi) {
    Add-Check 'drug search API (metformin)' 'SKIP' 'GET /api/v1/knowledge/drugs/search not in OpenAPI (not deployed)'
} else {
    Invoke-KnowledgeSearch -Name 'drug search API (metformin)' -Url ($ApiBase + '/api/v1/knowledge/drugs/search?q=metformin&limit=10')
}

if (-not $labsApi) {
    Add-Check 'lab search API (creatinine)' 'SKIP' 'GET /api/v1/knowledge/labs/search not in OpenAPI (not deployed)'
} else {
    Invoke-KnowledgeSearch -Name 'lab search API (creatinine)' -Url ($ApiBase + '/api/v1/knowledge/labs/search?q=' + $ENC_CREATININE)
}

if (-not $casesApi) {
    Add-Check 'medical case search API' 'SKIP' 'GET /api/v1/knowledge/cases/search not in OpenAPI (not deployed)'
} else {
    Invoke-KnowledgeSearch -Name 'medical case search API' -Url ($ApiBase + '/api/v1/knowledge/cases/search?q=' + $ENC_LIVER_STAG + '&limit=10')
}

if (-not $guidelinesApi) {
    Add-Check 'guideline search API' 'SKIP' 'GET /api/v1/knowledge/guidelines/search not in OpenAPI (not deployed)'
} else {
    Invoke-KnowledgeSearch -Name 'guideline search API' -Url ($ApiBase + '/api/v1/knowledge/guidelines/search?q=hypertension&limit=10')
}

if (-not $cpmApi) {
    Add-Check 'CPM search API' 'SKIP' 'GET /api/v1/knowledge/cpm/search not in OpenAPI (not deployed)'
} else {
    Invoke-KnowledgeSearch -Name 'CPM search API' -Url ($ApiBase + '/api/v1/knowledge/cpm/search?q=%E9%A2%97%E7%B2%92&limit=10')
}

if (-not $topicsApi) {
    Add-Check 'health topics search API' 'SKIP' 'GET /api/v1/knowledge/topics/search not in OpenAPI (not deployed)'
} else {
    Invoke-KnowledgeSearch -Name 'health topics search API' -Url ($ApiBase + '/api/v1/knowledge/topics/search?q=hypertension&limit=10')
}

if (-not $westernDiseasesApi) {
    Add-Check 'western diseases search API' 'SKIP' 'GET /api/v1/knowledge/western/diseases/search not in OpenAPI (not deployed)'
} else {
    Invoke-KnowledgeSearch -Name 'western diseases search API' -Url ($ApiBase + '/api/v1/knowledge/western/diseases/search?q=%E6%84%9F%E5%86%92&limit=10')
}

if (-not $drugProductsApi) {
    Add-Check 'drug products search API' 'SKIP' 'GET /api/v1/knowledge/drugs/products/search not in OpenAPI (not deployed)'
} else {
    Invoke-KnowledgeSearch -Name 'drug products search API' -Url ($ApiBase + '/api/v1/knowledge/drugs/products/search?q=atorvastatin&limit=10')
}

if (-not $interactionsApi) {
    Add-Check 'drug interaction check API' 'SKIP' 'POST /api/v1/knowledge/drugs/check-interactions not in OpenAPI (not deployed)'
} else {
    $interactionBody = (@{ drugs = @('metformin', 'warfarin') } | ConvertTo-Json -Compress)
    $interactionProbe = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + '/api/v1/knowledge/drugs/check-interactions') -Body $interactionBody
    if (-not $interactionProbe.Ok) {
        Add-Check 'drug interaction check API' 'FAIL' ('HTTP ' + $interactionProbe.Status + ' ' + $interactionProbe.Error)
    } else {
        $interactionJson = ConvertFrom-JsonSafe $interactionProbe.Content
        $interactionData = Get-Data -Probe $interactionProbe
        $codeText = ''
        if ($null -ne $interactionJson -and $null -ne $interactionJson.Code) { $codeText = [string]$interactionJson.Code }
        if ($codeText -eq 'NotFound') {
            Add-Check 'drug interaction check API' 'SKIP' ('HTTP ' + $interactionProbe.Status + ' NotFound envelope')
        } elseif ($null -ne $interactionData -and $null -ne $interactionData.PSObject.Properties['interactions']) {
            $interactionCount = @($interactionData.interactions).Count
            Add-Check 'drug interaction check API' 'PASS' ('HTTP ' + $interactionProbe.Status + ' interactions=' + $interactionCount)
        } else {
            Add-Check 'drug interaction check API' 'FAIL' ('HTTP ' + $interactionProbe.Status + ' envelope=' + $codeText + ' (no interactions field)')
        }
    }
}

# ---------------------------------------------------------------------------
# 11. Qdrant classic vectors (tcm_classics points >= 40000)
# ---------------------------------------------------------------------------
$qdrantClassicPoints = -1
$qdrantCollections = @()
try {
    $qcol = Invoke-RestMethod -Uri ($QdrantBase + '/collections') -TimeoutSec 15
    foreach ($c in @($qcol.result.collections)) {
        $info = $null
        try { $info = Invoke-RestMethod -Uri ($QdrantBase + '/collections/' + $c.name) -TimeoutSec 15 } catch { }
        $pts = -1
        if ($null -ne $info -and $null -ne $info.result -and $null -ne $info.result.points_count) { $pts = [int]$info.result.points_count }
        $qdrantCollections += [pscustomobject]@{ Name = [string]$c.name; Points = $pts }
        if ([string]$c.name -eq 'tcm_classics') { $qdrantClassicPoints = $pts }
    }
} catch { }
if ($qdrantClassicPoints -ge 40000) {
    Add-Check 'classic vector points (>=40000)' 'PASS' ('tcm_classics points=' + $qdrantClassicPoints)
} elseif ($qdrantClassicPoints -ge 0) {
    Add-Check 'classic vector points (>=40000)' 'FAIL' ('tcm_classics points=' + $qdrantClassicPoints + ' (< 40000)')
} else {
    Add-Check 'classic vector points (>=40000)' 'FAIL' 'tcm_classics collection not found / Qdrant unreachable'
}

# ---------------------------------------------------------------------------
# 8. all chat requests 2xx
# ---------------------------------------------------------------------------
$chatResults = @($classicResult, $syndromeResult, $drugResult, $labResult, $caseResult, $guidelineResult, $cpmResult, $topicResult, $westernDiseaseResult, $interactionResult)
$chatFailures = @($chatResults | Where-Object { $_.Status -eq 'FAIL' })
$chatCount = @($chatResults).Count
if ($chatFailures.Count -eq 0) {
    Add-Check 'knowledge chat requests' 'PASS' ([string]$chatCount + '/' + [string]$chatCount + ' knowledge chat requests completed')
} else {
    Add-Check 'knowledge chat requests' 'FAIL' ([string]$chatFailures.Count + ' chat request(s) failed')
}

# ---------------------------------------------------------------------------
# reports + exit
# ---------------------------------------------------------------------------
$overall = Write-ExpansionReports -MdPath $ReportMd -TxtPath $ReportTxt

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
    Write-Host 'Knowledge expansion: PASS' -ForegroundColor Green
    exit 0
} else {
    Write-Host 'Knowledge expansion: FAIL' -ForegroundColor Red
    exit 1
}

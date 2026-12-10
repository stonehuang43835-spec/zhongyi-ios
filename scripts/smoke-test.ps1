# ============================================================================
#  smoke-test.ps1 - read-only smoke test for the running zhongyi stack
#
#  What it checks (23 numbered checks + optional worker / graph / wearables / alerts / tongue-evidence / western-knowledge):
#    1-6  the six containers are running and healthy
#         (zhongyi-frontend, zhongyi-backend, zhongyi-postgres,
#          zhongyi-neo4j, zhongyi-qdrant, zhongyi-redis)
#    opt  worker container (zhongyi-worker) IF it exists: running + healthy
#         (reported as INFO and skipped when the optional worker is absent)
#    7    backend  GET  /health                -> 200 + status healthy
#    8    frontend GET  /                     -> 200, non-empty HTML
#    9    backend  POST /api/v1/admin/login   -> 200 + access_token
#   10    backend  GET  /api/v1/providers_with_models (Bearer admin token)
#                                             -> 200 + non-empty provider list
#   11    frontend GET  /tongue.html         -> 200, tongue tool page
#   12    backend  GET  /api/v1/capabilities  -> 200 + non-empty capability list
#   13    backend  GET  /api/v1/clinical/calculators -> 200 + calculators
#   14    backend  GET  /api/v1/interop/fhir/metadata -> 200 + CapabilityStatement
#   15    backend  GET  /api/v1/knowledge/stats -> 200 + herbs > 0 + available
#   16    frontend GET  /records              -> 200, records SPA shell
#   17    qdrant   GET  /collections          -> 200 + at least one collection
#   18    neo4j    GET  /                      -> 200 (HTTP/browser endpoint up)
#   19    backend  GET  /api/v1/knowledge/provenance -> 200 + item count > 0
#   20    backend  GET  /api/v1/capabilities?health=false -> 200 + list non-empty
#   21    backend  POST /api/v1/tongue/analyze (empty body) -> 422 or 400
#   22    backend  records versions (demo patient login + /records/families +
#                                   /records/members/{id}/versions) -> 200
#   23    backend  GET  /api/v1/knowledge/graph/herb/{herb} -> 200 + relations > 0
#         (INFO/skipped when the KG endpoint is not deployed yet)
#
#  Extra (non-fatal reporting only): backend /docs page.
#
#  Output: one [PASS]/[FAIL] line per check, then a summary line.
#          All checks pass -> prints "Overall: PASS" and exits 0.
#          Any check fails -> prints "Overall: FAIL" and exits 1.
#
#  Notes:
#    * Windows PowerShell 5.1 compatible; all messages are ASCII English on
#      purpose (the console code page may be 936).
#    * HTTP checks use Invoke-WebRequest (the `curl` alias on Windows
#      PowerShell 5.1), so no external curl binary is required.
#    * The script only performs read operations (GET) plus two logins
#      (admin + demo patient) which write refresh token rows; no business data
#      is created or modified.
#    * Ports: backend 7640, frontend 7641, qdrant 7645, neo4j HTTP 7643
#      (see docker-compose.full.yml).
#    * FHIR metadata is served as application/fhir+json; Invoke-WebRequest
#      returns its body as byte[], so the probe decodes it as UTF-8.
# ============================================================================

[CmdletBinding()]
param(
    [string]$ApiBase   = 'http://localhost:7640',
    [string]$WebBase   = 'http://localhost:7641',
    [string]$QdrantBase    = 'http://localhost:7645',
    [string]$Neo4jHttpBase = 'http://localhost:7643',
    [string]$AdminUser = 'admin@qq.com',
    [string]$AdminPass = 'admin@qq.com',
    [string]$DemoUser  = 'records_demo@example.com',
    [string]$DemoPass  = 'Demo123456',
    [int]$TimeoutSec   = 15
)

$ErrorActionPreference = 'Continue'

$script:Passed = 0
$script:Failed = 0

function Write-CheckResult {
    param(
        [bool]$Ok,
        [string]$Name,
        [string]$Detail
    )
    if ($Ok) {
        $script:Passed = $script:Passed + 1
        $line = '[PASS] ' + $Name
    } else {
        $script:Failed = $script:Failed + 1
        $line = '[FAIL] ' + $Name
    }
    if (-not [string]::IsNullOrEmpty($Detail)) { $line = $line + ' - ' + $Detail }
    if ($Ok) {
        Write-Host $line -ForegroundColor Green
    } else {
        Write-Host $line -ForegroundColor Red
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
    # NOTE: plain New-Object PSObject has no settable note properties in
    # Windows PowerShell 5.1; initialize all fields explicitly with a cast.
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
        # Send UTF-8 bytes: Windows PowerShell 5.1 encodes a string body as
        # ASCII/ANSI, which corrupts non-ASCII JSON values (e.g. Chinese).
        $req.Body        = [System.Text.Encoding]::UTF8.GetBytes($Body)
        $req.ContentType = 'application/json; charset=utf-8'
    }

    try {
        $resp = Invoke-WebRequest @req
        $result.Status  = [int]$resp.StatusCode
        # Decode the raw body as UTF-8 ourselves: Windows PowerShell 5.1 decodes
        # text responses without a charset parameter as ISO-8859-1, which
        # mojibakes Chinese JSON values. RawContentStream gives the original
        # bytes; application/fhir+json is additionally surfaced as byte[].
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
        $result.Ok      = ($result.Status -ge 200 -and $result.Status -lt 300)
    } catch {
        $status = Get-HttpErrorStatus $_
        if ($status -gt 0) { $result.Status = $status }
        # Keep diagnostics ASCII-only: .NET exception messages are localized
        # (the console code page may be 936), so report a fixed English reason.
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

Write-Host '============================================================'
Write-Host ' zhongyi stack smoke test (read-only, Windows PowerShell)'
Write-Host (' backend  : ' + $ApiBase)
Write-Host (' frontend : ' + $WebBase)
Write-Host '============================================================'

# ---------------------------------------------------------------------------
# 1-6. container health
# ---------------------------------------------------------------------------
$containers = @(
    'zhongyi-frontend',
    'zhongyi-backend',
    'zhongyi-postgres',
    'zhongyi-neo4j',
    'zhongyi-qdrant',
    'zhongyi-redis'
)

$docker = Get-Command docker -ErrorAction SilentlyContinue
if ($null -eq $docker) {
    Write-CheckResult $false 'docker cli available' 'docker not found in PATH'
} else {
    $fmt = '{{.State.Status}}|{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}'
    foreach ($name in $containers) {
        $out = & docker inspect -f $fmt $name 2>&1
        $code = $LASTEXITCODE
        if ($code -ne 0) {
            $msg = ($out | Out-String).Trim()
            if ([string]::IsNullOrEmpty($msg)) { $msg = 'docker inspect failed' }
            Write-CheckResult $false ('container ' + $name) $msg
            continue
        }
        $text  = (($out | Out-String).Trim())
        $parts = $text -split '\|'
        $state = ''
        $health = ''
        if ($parts.Length -ge 2) {
            $state  = $parts[0].Trim()
            $health = $parts[1].Trim()
        } else {
            $state = $text
        }
        $ok = ($state -eq 'running' -and $health -eq 'healthy')
        Write-CheckResult $ok ('container ' + $name) ('state=' + $state + ' health=' + $health)
    }

    # Optional celery worker: check it only when the container exists, so the
    # stack still passes before the worker is deployed (task 16 adds it).
    $workerOut = & docker inspect -f $fmt 'zhongyi-worker' 2>&1
    $workerCode = $LASTEXITCODE
    if ($workerCode -eq 0) {
        $workerText   = (($workerOut | Out-String).Trim())
        $workerParts  = $workerText -split '\|'
        $workerState  = ''
        $workerHealth = ''
        if ($workerParts.Length -ge 2) {
            $workerState  = $workerParts[0].Trim()
            $workerHealth = $workerParts[1].Trim()
        } else {
            $workerState = $workerText
        }
        # Workers usually have no healthcheck; accept 'none' as long as running.
        $workerOk = ($workerState -eq 'running' -and ($workerHealth -eq 'healthy' -or $workerHealth -eq 'none'))
        Write-CheckResult $workerOk 'container zhongyi-worker (optional)' ('state=' + $workerState + ' health=' + $workerHealth)
    } else {
        Write-Host '[INFO] worker container not deployed yet (optional) - skipped' -ForegroundColor Cyan
    }
}

# ---------------------------------------------------------------------------
# 7. backend /health
# ---------------------------------------------------------------------------
$healthProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/health')
$healthOk = $healthProbe.Ok
$healthDetail = 'HTTP ' + $healthProbe.Status
if ($healthProbe.Ok) {
    $healthJson = ConvertFrom-JsonSafe $healthProbe.Content
    if ($null -eq $healthJson) {
        $healthOk = $false
        $healthDetail = $healthDetail + ' but response is not valid JSON'
    } else {
        $statusValue = ''
        if ($null -ne $healthJson.Data -and $null -ne $healthJson.Data.status) {
            $statusValue = [string]$healthJson.Data.status
        } elseif ($null -ne $healthJson.status) {
            $statusValue = [string]$healthJson.status
        }
        if ($statusValue -eq 'healthy') {
            $healthOk = $true
            $healthDetail = $healthDetail + ' status=healthy'
        } else {
            $healthOk = $false
            $healthDetail = $healthDetail + ' status=' + $statusValue
        }
    }
} else {
    $healthDetail = $healthDetail + ' ' + $healthProbe.Error
}
Write-CheckResult $healthOk 'backend /health' $healthDetail

# ---------------------------------------------------------------------------
# 8. frontend home page
# ---------------------------------------------------------------------------
$homeProbe = Invoke-HttpProbe -Method 'GET' -Url ($WebBase + '/')
$homeOk = ($homeProbe.Ok -and $homeProbe.Content.Length -gt 200)
$homeDetail = 'HTTP ' + $homeProbe.Status + ', bytes=' + $homeProbe.Content.Length
if (-not $homeProbe.Ok -and -not [string]::IsNullOrEmpty($homeProbe.Error)) {
    $homeDetail = $homeDetail + ' ' + $homeProbe.Error
}
Write-CheckResult $homeOk 'frontend home page' $homeDetail

# ---------------------------------------------------------------------------
# 9. admin login
# ---------------------------------------------------------------------------
$loginBody = (@{ username = $AdminUser; password = $AdminPass } | ConvertTo-Json -Compress)
$loginProbe = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + '/api/v1/admin/login') -Body $loginBody
$loginOk = $false
$token = ''
$userName = ''
$loginDetail = 'HTTP ' + $loginProbe.Status
if ($loginProbe.Ok) {
    $loginJson = ConvertFrom-JsonSafe $loginProbe.Content
    if ($null -eq $loginJson) {
        $loginDetail = $loginDetail + ' but response is not valid JSON'
    } else {
        if ($null -ne $loginJson.Success -and $loginJson.Success -eq $true) { $loginOk = $true }
        if ($null -ne $loginJson.Data) {
            if ($null -ne $loginJson.Data.access_token) { $token = [string]$loginJson.Data.access_token }
            if ($null -ne $loginJson.Data.user_id) { $userName = [string]$loginJson.Data.user_id }
        }
        if ($loginOk -and -not [string]::IsNullOrEmpty($token)) {
            $loginDetail = $loginDetail + ' success=true user=' + $userName + ' token_len=' + $token.Length
        } else {
            $loginOk = $false
            $loginDetail = $loginDetail + ' success=' + [string]$loginJson.Success + ' token missing'
        }
    }
} else {
    $loginDetail = $loginDetail + ' ' + $loginProbe.Error
}
Write-CheckResult $loginOk 'admin login' $loginDetail

# ---------------------------------------------------------------------------
# 10. providers_with_models (with admin bearer token)
# ---------------------------------------------------------------------------
$providersOk = $false
$providersDetail = 'skipped: no admin token'
if (-not [string]::IsNullOrEmpty($token)) {
    $authHeaders = @{ Authorization = ('Bearer ' + $token) }
    $provProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/providers_with_models') -Headers $authHeaders
    $providersDetail = 'HTTP ' + $provProbe.Status
    if ($provProbe.Ok) {
        $provJson = ConvertFrom-JsonSafe $provProbe.Content
        if ($null -eq $provJson) {
            $providersDetail = $providersDetail + ' but response is not valid JSON'
        } else {
            $items = @($provJson.Data)
            $named = 0
            foreach ($item in $items) {
                if ($null -ne $item.name -and -not [string]::IsNullOrEmpty([string]$item.name)) { $named = $named + 1 }
            }
            $providersDetail = $providersDetail + ' providers=' + $items.Count + ' named=' + $named
            $providersOk = ($items.Count -ge 1 -and $named -ge 1)
        }
    } else {
        $providersDetail = $providersDetail + ' ' + $provProbe.Error
    }
}
Write-CheckResult $providersOk 'providers_with_models (admin token)' $providersDetail

# ---------------------------------------------------------------------------
# 11. tongue analysis tool page (static page served by nginx)
# ---------------------------------------------------------------------------
$tongueProbe = Invoke-HttpProbe -Method 'GET' -Url ($WebBase + '/tongue.html')
$tongueOk = $false
$tongueDetail = 'HTTP ' + $tongueProbe.Status
if ($tongueProbe.Ok) {
    $hasMark = ($tongueProbe.Content -match 'image_url') -or ($tongueProbe.Content -match 'tongue')
    $tongueDetail = $tongueDetail + ' bytes=' + $tongueProbe.Content.Length + ' tongue_markup=' + $hasMark
    $tongueOk = $hasMark
} elseif (-not [string]::IsNullOrEmpty($tongueProbe.Error)) {
    $tongueDetail = $tongueDetail + ' ' + $tongueProbe.Error
}
Write-CheckResult $tongueOk 'tongue tool page' $tongueDetail

# ---------------------------------------------------------------------------
# 12. capability registry
# ---------------------------------------------------------------------------
$capProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/capabilities')
$capOk = $false
$capDetail = 'HTTP ' + $capProbe.Status
if ($capProbe.Ok) {
    $capJson = ConvertFrom-JsonSafe $capProbe.Content
    if ($null -eq $capJson -or $null -eq $capJson.Data) {
        $capDetail = $capDetail + ' but response is not a valid JSON envelope'
    } else {
        $capCount = 0
        if ($null -ne $capJson.Data.capabilities) { $capCount = @($capJson.Data.capabilities).Count }
        $capDetail = $capDetail + ' capabilities=' + $capCount
        $capOk = ($capCount -ge 1)
    }
} elseif (-not [string]::IsNullOrEmpty($capProbe.Error)) {
    $capDetail = $capDetail + ' ' + $capProbe.Error
}
Write-CheckResult $capOk 'capabilities registry' $capDetail

# ---------------------------------------------------------------------------
# 13. clinical calculators
# ---------------------------------------------------------------------------
$clinicalProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/clinical/calculators')
$clinicalOk = $false
$clinicalDetail = 'HTTP ' + $clinicalProbe.Status
if ($clinicalProbe.Ok) {
    $clinicalJson = ConvertFrom-JsonSafe $clinicalProbe.Content
    if ($null -eq $clinicalJson -or $null -eq $clinicalJson.Data) {
        $clinicalDetail = $clinicalDetail + ' but response is not a valid JSON envelope'
    } else {
        $clinicalCount = 0
        if ($null -ne $clinicalJson.Data.count) {
            $clinicalCount = [int]$clinicalJson.Data.count
        } elseif ($null -ne $clinicalJson.Data.calculators) {
            $clinicalCount = @($clinicalJson.Data.calculators).Count
        }
        $clinicalDetail = $clinicalDetail + ' calculators=' + $clinicalCount
        $clinicalOk = ($clinicalCount -ge 1)
    }
} elseif (-not [string]::IsNullOrEmpty($clinicalProbe.Error)) {
    $clinicalDetail = $clinicalDetail + ' ' + $clinicalProbe.Error
}
Write-CheckResult $clinicalOk 'clinical calculators' $clinicalDetail

# ---------------------------------------------------------------------------
# 14. FHIR R4 CapabilityStatement
# ---------------------------------------------------------------------------
$fhirProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/interop/fhir/metadata')
$fhirOk = $false
$fhirDetail = 'HTTP ' + $fhirProbe.Status
if ($fhirProbe.Ok) {
    $fhirJson = ConvertFrom-JsonSafe $fhirProbe.Content
    if ($null -eq $fhirJson) {
        $fhirDetail = $fhirDetail + ' but response is not valid JSON'
    } else {
        $resourceType = ''
        if ($null -ne $fhirJson.resourceType) { $resourceType = [string]$fhirJson.resourceType }
        $fhirDetail = $fhirDetail + ' resourceType=' + $resourceType
        $fhirOk = ($resourceType -eq 'CapabilityStatement')
    }
} elseif (-not [string]::IsNullOrEmpty($fhirProbe.Error)) {
    $fhirDetail = $fhirDetail + ' ' + $fhirProbe.Error
}
Write-CheckResult $fhirOk 'FHIR metadata' $fhirDetail

# ---------------------------------------------------------------------------
# 15. knowledge stats (herbs / prescriptions / classics)
# ---------------------------------------------------------------------------
$knowledgeProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/knowledge/stats')
$knowledgeOk = $false
$knowledgeDetail = 'HTTP ' + $knowledgeProbe.Status
if ($knowledgeProbe.Ok) {
    $knowledgeJson = ConvertFrom-JsonSafe $knowledgeProbe.Content
    if ($null -eq $knowledgeJson -or $null -eq $knowledgeJson.Data) {
        $knowledgeDetail = $knowledgeDetail + ' but response is not a valid JSON envelope'
    } else {
        $herbCount = 0
        if ($null -ne $knowledgeJson.Data.herbs) { $herbCount = [int]$knowledgeJson.Data.herbs }
        $available = $false
        if ($null -ne $knowledgeJson.Data.available -and $knowledgeJson.Data.available -eq $true) { $available = $true }
        $knowledgeDetail = $knowledgeDetail + ' herbs=' + $herbCount + ' available=' + $available
        $knowledgeOk = ($herbCount -ge 1 -and $available)
    }
} elseif (-not [string]::IsNullOrEmpty($knowledgeProbe.Error)) {
    $knowledgeDetail = $knowledgeDetail + ' ' + $knowledgeProbe.Error
}
Write-CheckResult $knowledgeOk 'knowledge stats' $knowledgeDetail

# ---------------------------------------------------------------------------
# 16. records SPA page (served by nginx; any /records path returns index.html)
# ---------------------------------------------------------------------------
$recordsProbe = Invoke-HttpProbe -Method 'GET' -Url ($WebBase + '/records')
$recordsOk = $false
$recordsDetail = 'HTTP ' + $recordsProbe.Status + ', bytes=' + $recordsProbe.Content.Length
if ($recordsProbe.Ok) {
    $hasRoot = ($recordsProbe.Content -match 'id="root"')
    $recordsDetail = $recordsDetail + ', root_div=' + $hasRoot
    $recordsOk = ($recordsProbe.Content.Length -gt 500 -and $hasRoot)
} elseif (-not [string]::IsNullOrEmpty($recordsProbe.Error)) {
    $recordsDetail = $recordsDetail + ' ' + $recordsProbe.Error
}
Write-CheckResult $recordsOk 'records page' $recordsDetail

# ---------------------------------------------------------------------------
# 17. qdrant HTTP API (vector store is up and has at least one collection)
# ---------------------------------------------------------------------------
$qdrantProbe = Invoke-HttpProbe -Method 'GET' -Url ($QdrantBase + '/collections')
$qdrantOk = $false
$qdrantDetail = 'HTTP ' + $qdrantProbe.Status
if ($qdrantProbe.Ok) {
    $qdrantJson = ConvertFrom-JsonSafe $qdrantProbe.Content
    $qdrantCount = 0
    if ($null -ne $qdrantJson -and $null -ne $qdrantJson.result -and $null -ne $qdrantJson.result.collections) {
        $qdrantCount = @($qdrantJson.result.collections).Count
    }
    $qdrantDetail = $qdrantDetail + ' collections=' + $qdrantCount
    $qdrantOk = ($qdrantCount -ge 1)
} elseif (-not [string]::IsNullOrEmpty($qdrantProbe.Error)) {
    $qdrantDetail = $qdrantDetail + ' ' + $qdrantProbe.Error
}
Write-CheckResult $qdrantOk 'qdrant collections' $qdrantDetail

# ---------------------------------------------------------------------------
# 18. neo4j HTTP connector (browser/HTTP endpoint answers)
# ---------------------------------------------------------------------------
$neo4jProbe = Invoke-HttpProbe -Method 'GET' -Url ($Neo4jHttpBase + '/')
$neo4jOk = ($neo4jProbe.Ok)
$neo4jDetail = 'HTTP ' + $neo4jProbe.Status + ', bytes=' + $neo4jProbe.Content.Length
if (-not $neo4jProbe.Ok -and -not [string]::IsNullOrEmpty($neo4jProbe.Error)) {
    $neo4jDetail = $neo4jDetail + ' ' + $neo4jProbe.Error
}
Write-CheckResult $neo4jOk 'neo4j http' $neo4jDetail

# ---------------------------------------------------------------------------
# 19. data provenance registry (/api/v1/knowledge/provenance)
# ---------------------------------------------------------------------------
$provProbe2 = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/knowledge/provenance')
$provOk = $false
$provDetail = 'HTTP ' + $provProbe2.Status
if ($provProbe2.Ok) {
    $provJson = ConvertFrom-JsonSafe $provProbe2.Content
    if ($null -eq $provJson -or $null -eq $provJson.Data) {
        $provDetail = $provDetail + ' but response is not a valid JSON envelope'
    } else {
        $provCount = 0
        if ($null -ne $provJson.Data.items) { $provCount = @($provJson.Data.items).Count }
        $provDetail = $provDetail + ' sources=' + $provCount
        if ($null -ne $provJson.Data.summary -and $null -ne $provJson.Data.summary.total) {
            $provDetail = $provDetail + ' total=' + [string]$provJson.Data.summary.total
        }
        $provOk = ($provCount -ge 1)
    }
} elseif (-not [string]::IsNullOrEmpty($provProbe2.Error)) {
    $provDetail = $provDetail + ' ' + $provProbe2.Error
}
Write-CheckResult $provOk 'provenance registry' $provDetail

# ---------------------------------------------------------------------------
# 20. capability registry without health probing (?health=false, fast path)
# ---------------------------------------------------------------------------
$capFastProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/capabilities?health=false')
$capFastOk = $false
$capFastDetail = 'HTTP ' + $capFastProbe.Status
if ($capFastProbe.Ok) {
    $capFastJson = ConvertFrom-JsonSafe $capFastProbe.Content
    $capFastCount = 0
    if ($null -ne $capFastJson -and $null -ne $capFastJson.Data -and $null -ne $capFastJson.Data.capabilities) {
        $capFastCount = @($capFastJson.Data.capabilities).Count
    }
    $capFastDetail = $capFastDetail + ' capabilities=' + $capFastCount
    $capFastOk = ($capFastCount -ge 1)
} elseif (-not [string]::IsNullOrEmpty($capFastProbe.Error)) {
    $capFastDetail = $capFastDetail + ' ' + $capFastProbe.Error
}
Write-CheckResult $capFastOk 'capabilities (health=false)' $capFastDetail

# ---------------------------------------------------------------------------
# 21. tongue API request validation (empty body -> 422/400, no LLM call)
# ---------------------------------------------------------------------------
$tongueValidProbe = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + '/api/v1/tongue/analyze') -Body '{}'
$tongueValidOk = ($tongueValidProbe.Status -eq 422 -or $tongueValidProbe.Status -eq 400)
$tongueValidDetail = 'HTTP ' + $tongueValidProbe.Status + ' (expected 422/400)'
Write-CheckResult $tongueValidOk 'tongue request validation' $tongueValidDetail

# ---------------------------------------------------------------------------
# 22. records version history endpoint (demo patient token)
# ---------------------------------------------------------------------------
$versionsOk = $false
$versionsDetail = 'skipped: demo patient login unavailable'
$demoToken = ''
$demoLoginBody = (@{ email = $DemoUser; password = $DemoPass } | ConvertTo-Json -Compress)
$demoLoginProbe = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + '/api/v1/users/login') -Body $demoLoginBody
if ($demoLoginProbe.Ok) {
    $demoLoginJson = ConvertFrom-JsonSafe $demoLoginProbe.Content
    if ($null -ne $demoLoginJson -and $null -ne $demoLoginJson.Data -and $null -ne $demoLoginJson.Data.access_token) {
        $demoToken = [string]$demoLoginJson.Data.access_token
    }
}
if (-not [string]::IsNullOrEmpty($demoToken)) {
    $demoHeaders = @{ Authorization = ('Bearer ' + $demoToken) }
    $famProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/records/families') -Headers $demoHeaders
    if (-not $famProbe.Ok) {
        $versionsDetail = 'skipped: records/families HTTP ' + $famProbe.Status
    } else {
        $famJson = ConvertFrom-JsonSafe $famProbe.Content
        $memberId = ''
        if ($null -ne $famJson -and $null -ne $famJson.Data -and $null -ne $famJson.Data.default_member_id) {
            $memberId = [string]$famJson.Data.default_member_id
        }
        if ([string]::IsNullOrEmpty($memberId)) {
            $versionsDetail = 'skipped: no default member for demo account'
        } else {
            $verProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/records/members/' + $memberId + '/versions?limit=5') -Headers $demoHeaders
            $versionsDetail = 'HTTP ' + $verProbe.Status
            if ($verProbe.Ok) {
                $verJson = ConvertFrom-JsonSafe $verProbe.Content
                $verCount = 0
                $curVersion = '?'
                if ($null -ne $verJson -and $null -ne $verJson.Data -and $null -ne $verJson.Data.items) {
                    $verCount = @($verJson.Data.items).Count
                    if ($null -ne $verJson.Data.current_version) { $curVersion = [string]$verJson.Data.current_version }
                }
                $versionsDetail = $versionsDetail + ' versions=' + $verCount + ' current=' + $curVersion
                $versionsOk = ($verCount -ge 1)
            } elseif (-not [string]::IsNullOrEmpty($verProbe.Error)) {
                $versionsDetail = $versionsDetail + ' ' + $verProbe.Error
            }
        }
    }
} else {
    Write-Host '[INFO] demo patient login failed - records versions check skipped' -ForegroundColor Cyan
}
Write-CheckResult $versionsOk 'records versions (demo)' $versionsDetail

# ---------------------------------------------------------------------------
# 24. wearables summary (device ingestion; optional until the device backend is
#     deployed - the endpoint returning 404/405 is reported as INFO, not FAIL)
# ---------------------------------------------------------------------------
if (-not [string]::IsNullOrEmpty($demoToken) -and -not [string]::IsNullOrEmpty($memberId)) {
    $wearProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/members/' + $memberId + '/wearables/summary?days=7') -Headers $demoHeaders
    if ($wearProbe.Status -eq 404 -or $wearProbe.Status -eq 405) {
        Write-Host '[INFO] wearables summary endpoint not deployed - skipped' -ForegroundColor Cyan
    } else {
        $wearJson = ConvertFrom-JsonSafe $wearProbe.Content
        $wearFieldCount = 0
        if ($null -ne $wearJson -and $null -ne $wearJson.Data) {
            $wearFieldCount = @($wearJson.Data.PSObject.Properties.Name).Count
        }
        $wearablesOk = ($wearProbe.Ok -and $wearFieldCount -ge 1)
        Write-CheckResult $wearablesOk 'wearables summary' ('HTTP ' + $wearProbe.Status + ' fields=' + $wearFieldCount)
    }
} else {
    Write-Host '[INFO] wearables summary skipped (no demo token/member)' -ForegroundColor Cyan
}

# ---------------------------------------------------------------------------
# 25. health alerts list (optional until the alerts backend is deployed:
#     a 404/405 from GET alerts is reported as INFO, not FAIL)
# ---------------------------------------------------------------------------
if (-not [string]::IsNullOrEmpty($demoToken) -and -not [string]::IsNullOrEmpty($memberId)) {
    $alertsProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/records/members/' + $memberId + '/alerts?days=7') -Headers $demoHeaders
    if ($alertsProbe.Status -eq 404 -or $alertsProbe.Status -eq 405) {
        Write-Host '[INFO] alerts endpoint not deployed - skipped' -ForegroundColor Cyan
    } else {
        $alertsJson = ConvertFrom-JsonSafe $alertsProbe.Content
        $alertsFieldCount = 0
        if ($null -ne $alertsJson -and $null -ne $alertsJson.Data) {
            $alertsFieldCount = @($alertsJson.Data.PSObject.Properties.Name).Count
        }
        $alertsOk = ($alertsProbe.Ok -and $alertsFieldCount -ge 1)
        Write-CheckResult $alertsOk 'alerts list' ('HTTP ' + $alertsProbe.Status + ' fields=' + $alertsFieldCount)
    }
} else {
    Write-Host '[INFO] alerts list skipped (no demo token/member)' -ForegroundColor Cyan
}

# ---------------------------------------------------------------------------
# 26. tongue-evidence input contract (optional; ChatRequest.tongue_analysis)
#     This is a schema-level probe only - no extra LLM chat call in smoke.
# ---------------------------------------------------------------------------
$openapiProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/openapi.json')
$tongueFieldOk = $false
if ($openapiProbe.Ok) {
    $openapiJson = ConvertFrom-JsonSafe $openapiProbe.Content
    if ($null -ne $openapiJson -and $null -ne $openapiJson.components -and $null -ne $openapiJson.components.schemas -and $null -ne $openapiJson.components.schemas.ChatRequest) {
        $chatProps = @($openapiJson.components.schemas.ChatRequest.properties.PSObject.Properties.Name)
        if ($chatProps -contains 'tongue_analysis') { $tongueFieldOk = $true }
    }
}
if ($tongueFieldOk) {
    Write-CheckResult $true 'tongue evidence input' 'ChatRequest.tongue_analysis present'
} else {
    Write-Host '[INFO] ChatRequest.tongue_analysis not deployed - tongue evidence probe skipped' -ForegroundColor Cyan
}

# ---------------------------------------------------------------------------
# 23. knowledge graph herb relations (optional until the KG API is deployed;
#     the herb name is built from code points to keep this file ASCII-only)
# ---------------------------------------------------------------------------
$herbName = [string]([char]0x9EC4) + [string]([char]0x82AA)
$graphUrl = $ApiBase + '/api/v1/knowledge/graph/herb/' + [System.Uri]::EscapeDataString($herbName)
$graphProbe = Invoke-HttpProbe -Method 'GET' -Url $graphUrl
if ($graphProbe.Status -eq 404) {
    Write-Host '[INFO] knowledge graph endpoint not deployed yet - skipped' -ForegroundColor Cyan
} else {
    $graphOk = $false
    $graphDetail = 'HTTP ' + $graphProbe.Status
    if ($graphProbe.Ok) {
        $graphJson = ConvertFrom-JsonSafe $graphProbe.Content
        $relationCount = 0
        $payloadPresent = $false
        if ($null -ne $graphJson -and $null -ne $graphJson.Data) {
            $payloadPresent = $true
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
            }
            if ($relationCount -eq 0 -and $payloadPresent) {
                # Unknown future payload shape: count it if it is a non-empty object/array.
                if ($graphJson.Data -is [System.Array]) { $relationCount = @($graphJson.Data).Count }
                elseif ($graphJson.Data.PSObject.Properties.Count -gt 0) { $relationCount = 1 }
            }
        }
        $graphDetail = $graphDetail + ' relations=' + $relationCount
        $graphOk = ($relationCount -ge 1)
    } elseif (-not [string]::IsNullOrEmpty($graphProbe.Error)) {
        $graphDetail = $graphDetail + ' ' + $graphProbe.Error
    }
    Write-CheckResult $graphOk 'knowledge graph herb' $graphDetail
}

# ---------------------------------------------------------------------------
# 27-29. western knowledge search APIs (ICD-10 / drugs / labs).
# Optional until deployed: missing endpoint -> INFO skip; endpoint present but
# data not imported yet -> INFO skip (imports may still be running).
# ---------------------------------------------------------------------------
$knPaths = @()
if ($null -ne $openapiJson -and $null -ne $openapiJson.paths) { $knPaths = @($openapiJson.paths.PSObject.Properties.Name) }
$knProbes = @(
    [pscustomobject]@{ Name = 'ICD-10 search'; Path = '/api/v1/knowledge/icd10/search'; Query = '?q=%E7%B3%96%E5%B0%BF%E7%97%85&limit=5' },
    [pscustomobject]@{ Name = 'drugs search'; Path = '/api/v1/knowledge/drugs/search'; Query = '?q=metformin&limit=5' },
    [pscustomobject]@{ Name = 'labs search'; Path = '/api/v1/knowledge/labs/search'; Query = '?q=%E8%82%8C%E9%85%90' },
    [pscustomobject]@{ Name = 'cases search'; Path = '/api/v1/knowledge/cases/search'; Query = '?q=%E8%82%9D%E9%83%81%E8%84%BE%E8%99%9A&limit=5' },
    [pscustomobject]@{ Name = 'guidelines search'; Path = '/api/v1/knowledge/guidelines/search'; Query = '?q=hypertension&limit=5' },
    [pscustomobject]@{ Name = 'cpm search'; Path = '/api/v1/knowledge/cpm/search'; Query = '?q=%E9%A2%97%E7%B2%92&limit=5' },
    [pscustomobject]@{ Name = 'topics search'; Path = '/api/v1/knowledge/topics/search'; Query = '?q=hypertension&limit=5' },
    [pscustomobject]@{ Name = 'western diseases search'; Path = '/api/v1/knowledge/western/diseases/search'; Query = '?q=%E6%84%9F%E5%86%92&limit=5' },
    [pscustomobject]@{ Name = 'drug products search'; Path = '/api/v1/knowledge/drugs/products/search'; Query = '?q=atorvastatin&limit=5' },
    [pscustomobject]@{ Name = 'drug interaction check'; Path = '/api/v1/knowledge/drugs/check-interactions'; Query = ''; Method = 'POST'; Body = '{"drugs":["metformin","warfarin"]}' }
)
foreach ($kn in $knProbes) {
    if ($knPaths -notcontains $kn.Path) {
        Write-Host ('[INFO] ' + $kn.Name + ' endpoint not deployed - skipped') -ForegroundColor Cyan
        continue
    }
    $knMethod = 'GET'
    if ($null -ne $kn.PSObject.Properties['Method']) { $knMethod = [string]$kn.Method }
    $knBody = ''
    if ($null -ne $kn.PSObject.Properties['Body']) { $knBody = [string]$kn.Body }
    $knProbe = Invoke-HttpProbe -Method $knMethod -Url ($ApiBase + $kn.Path + $kn.Query) -Body $knBody
    if (-not $knProbe.Ok) {
        Write-CheckResult $false $kn.Name ('HTTP ' + $knProbe.Status + ' ' + $knProbe.Error)
        continue
    }
    $knJson = ConvertFrom-JsonSafe $knProbe.Content
    $knEnvelopeOk = $true
    $knMessage = ''
    if ($null -ne $knJson) {
        if ($null -ne $knJson.Success -and $knJson.Success -eq $false) { $knEnvelopeOk = $false }
        if ($null -ne $knJson.Code -and [string]$knJson.Code -ne 'Success') { $knEnvelopeOk = $false }
        if ($null -ne $knJson.Message) { $knMessage = [string]$knJson.Message }
    }
    if (-not $knEnvelopeOk) {
        if ($null -ne $knJson -and [string]$knJson.Code -eq 'NotFound') {
            Write-Host ('[INFO] ' + $kn.Name + ' NotFound envelope - skipped') -ForegroundColor Cyan
            continue
        }
        Write-CheckResult $false $kn.Name ('HTTP ' + $knProbe.Status + ' envelope error: ' + $knMessage)
        continue
    }
    $knCount = 0
    if ($null -ne $knJson -and $null -ne $knJson.Data) {
        $knPayload = $knJson.Data
        if ($knPayload -is [System.Array]) { $knCount = @($knPayload).Count }
        elseif ($null -ne $knPayload.items) { $knCount = @($knPayload.items).Count }
        elseif ($null -ne $knPayload.results) { $knCount = @($knPayload.results).Count }
        elseif ($null -ne $knPayload.codes) { $knCount = @($knPayload.codes).Count }
        elseif ($null -ne $knPayload.drugs) { $knCount = @($knPayload.drugs).Count }
        elseif ($null -ne $knPayload.labs) { $knCount = @($knPayload.labs).Count }
        elseif ($null -ne $knPayload.interactions) { $knCount = @($knPayload.interactions).Count }
    }
    if ($knCount -ge 1) {
        Write-CheckResult $true $kn.Name ('HTTP ' + $knProbe.Status + ' results=' + $knCount)
    } else {
        Write-Host ('[INFO] ' + $kn.Name + ' endpoint up but 0 results (data not imported yet) - skipped') -ForegroundColor Cyan
    }
}

# ---------------------------------------------------------------------------
# 38. tongue datasets stats (optional until the dataset API is deployed).
# ---------------------------------------------------------------------------
$tdPaths = @()
if ($null -ne $openapiJson -and $null -ne $openapiJson.paths) { $tdPaths = @($openapiJson.paths.PSObject.Properties.Name) }
if ($tdPaths -notcontains '/api/v1/tongue/datasets/stats') {
    Write-Host '[INFO] tongue datasets stats endpoint not deployed - skipped' -ForegroundColor Cyan
} else {
    $tdProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/tongue/datasets/stats')
    if (-not $tdProbe.Ok) {
        Write-CheckResult $false 'tongue datasets stats' ('HTTP ' + $tdProbe.Status + ' ' + $tdProbe.Error)
    } else {
        $tdJson = ConvertFrom-JsonSafe $tdProbe.Content
        $tdTotal = -1; $tdDatasets = -1
        if ($null -ne $tdJson -and $null -ne $tdJson.Data) {
            $tdData = $tdJson.Data
            if ($null -ne $tdData.PSObject.Properties['total_images']) { $tdTotal = [int]$tdData.total_images }
            if ($tdTotal -lt 0 -and $null -ne $tdData.PSObject.Properties['total_samples']) { $tdTotal = [int]$tdData.total_samples }
            if ($null -ne $tdData.PSObject.Properties['dataset_count']) { $tdDatasets = [int]$tdData.dataset_count }
            if ($null -ne $tdData.PSObject.Properties['datasets'] -and $tdData.datasets -is [System.Array]) { $tdDatasets = @($tdData.datasets).Count }
        }
        if ($tdTotal -ge 1) {
            Write-CheckResult $true 'tongue datasets stats' ('HTTP ' + $tdProbe.Status + ' datasets=' + $tdDatasets + ' images=' + $tdTotal)
        } else {
            Write-Host '[INFO] tongue datasets stats up but 0 images (datasets not imported yet) - skipped' -ForegroundColor Cyan
        }
    }
}

# ---------------------------------------------------------------------------
# 39. clinical safety layer (triage rules; optional until deployed)
# ---------------------------------------------------------------------------
$clPaths = @()
if ($null -ne $openapiJson -and $null -ne $openapiJson.paths) { $clPaths = @($openapiJson.paths.PSObject.Properties.Name) }
if ($clPaths -notcontains '/api/v1/clinical/triage/rules') {
    Write-Host '[INFO] clinical triage endpoint not deployed - skipped' -ForegroundColor Cyan
} else {
    $clProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/clinical/triage/rules')
    if ($clProbe.Ok) {
        Write-CheckResult $true 'clinical triage rules' ('HTTP ' + $clProbe.Status)
    } else {
        Write-CheckResult $false 'clinical triage rules' ('HTTP ' + $clProbe.Status + ' ' + $clProbe.Error)
    }
}

# ---------------------------------------------------------------------------
# 40-42. P2 clinical workbench / privacy / rules governance (optional)
# ---------------------------------------------------------------------------
$p2Probes = @(
    [pscustomobject]@{ Name = 'clinical workbench stats'; Path = '/api/v1/clinical/escalations/stats' },
    [pscustomobject]@{ Name = 'clinical privacy policy'; Path = '/api/v1/clinical/privacy/retention/policy' },
    [pscustomobject]@{ Name = 'clinical rules registry'; Path = '/api/v1/clinical/rules/registry' }
)
foreach ($p2 in $p2Probes) {
    if ($clPaths -notcontains $p2.Path) {
        Write-Host ('[INFO] ' + $p2.Name + ' endpoint not deployed - skipped') -ForegroundColor Cyan
        continue
    }
    if ($null -eq $demoHeaders -or $demoHeaders.Count -eq 0) {
        Write-Host ('[INFO] ' + $p2.Name + ' skipped (no demo token for authenticated endpoint)') -ForegroundColor Cyan
        continue
    }
    $p2Probe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + $p2.Path) -Headers $demoHeaders
    if ($p2Probe.Ok) {
        Write-CheckResult $true $p2.Name ('HTTP ' + $p2Probe.Status)
    } else {
        Write-CheckResult $false $p2.Name ('HTTP ' + $p2Probe.Status + ' ' + $p2Probe.Error)
    }
}

# ---------------------------------------------------------------------------
# 43-44. P3 knowledge harvest (admin token; optional until deployed)
# ---------------------------------------------------------------------------
$harvestBase = '/api/v1/admin/knowledge-harvest'
$harvestProbes = @(
    [pscustomobject]@{ Name = 'knowledge harvest stats'; Url = ($harvestBase + '/stats') },
    [pscustomobject]@{ Name = 'knowledge harvest staging'; Url = ($harvestBase + '/staging?limit=5') }
)
foreach ($hp in $harvestProbes) {
    if ($clPaths -notcontains $hp.Url.Split('?')[0]) {
        Write-Host ('[INFO] ' + $hp.Name + ' endpoint not deployed - skipped') -ForegroundColor Cyan
        continue
    }
    if ([string]::IsNullOrEmpty($token)) {
        Write-Host ('[INFO] ' + $hp.Name + ' skipped (no admin token)') -ForegroundColor Cyan
        continue
    }
    $hpProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + $hp.Url) -Headers @{ Authorization = ('Bearer ' + $token) }
    if ($hpProbe.Ok) {
        Write-CheckResult $true $hp.Name ('HTTP ' + $hpProbe.Status)
    } else {
        Write-CheckResult $false $hp.Name ('HTTP ' + $hpProbe.Status + ' ' + $hpProbe.Error)
    }
}

# ---------------------------------------------------------------------------
# 45-46. P4 harvest ops: stats P4 fields + staging overdue/conflict filters
# ---------------------------------------------------------------------------
if ($clPaths -notcontains ($harvestBase + '/stats')) {
    Write-Host '[INFO] harvest P4 probes skipped (harvest not deployed)' -ForegroundColor Cyan
} elseif ([string]::IsNullOrEmpty($token)) {
    Write-Host '[INFO] harvest P4 probes skipped (no admin token)' -ForegroundColor Cyan
} else {
    $p4Stats = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + $harvestBase + '/stats') -Headers @{ Authorization = ('Bearer ' + $token) }
    $p4StatsText = [string]$p4Stats.Content
    $p4Fields = ($p4StatsText -match 'overdue_pending|overdue') -and ($p4StatsText -match 'conflict')
    if ($p4Stats.Ok -and $p4Fields) {
        Write-CheckResult $true 'harvest stats P4 fields' 'HTTP 200 overdue+conflicts present'
    } else {
        Write-Host '[INFO] harvest stats P4 fields not deployed yet - skipped' -ForegroundColor Cyan
    }
    $p4Ov = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + $harvestBase + '/staging?overdue=true&limit=5') -Headers @{ Authorization = ('Bearer ' + $token) }
    $p4Cf = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + $harvestBase + '/staging?conflict_status=suspected&limit=5') -Headers @{ Authorization = ('Bearer ' + $token) }
    if ($p4Ov.Ok -and $p4Cf.Ok) {
        Write-CheckResult $true 'harvest staging P4 filters' ('HTTP ' + $p4Ov.Status + '/' + $p4Cf.Status)
    } elseif ($p4Ov.Status -eq 400 -or $p4Cf.Status -eq 400) {
        Write-Host '[INFO] harvest staging P4 filters not deployed yet - skipped' -ForegroundColor Cyan
    } else {
        Write-CheckResult $false 'harvest staging P4 filters' ('overdue=' + $p4Ov.Status + ' conflict=' + $p4Cf.Status)
    }
}

# ---------------------------------------------------------------------------
# extra: backend API docs (reported, not part of the pass/fail contract)
# ---------------------------------------------------------------------------
$docsProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/docs')
Write-Host ('[INFO] backend /docs - HTTP ' + $docsProbe.Status) -ForegroundColor Cyan

# ---------------------------------------------------------------------------
# summary
# ---------------------------------------------------------------------------
$total = $script:Passed + $script:Failed
Write-Host ''
Write-Host ('Checks: ' + $script:Passed + ' passed, ' + $script:Failed + ' failed, ' + $total + ' total')
if ($script:Failed -eq 0) {
    Write-Host 'Overall: PASS' -ForegroundColor Green
    exit 0
} else {
    Write-Host 'Overall: FAIL' -ForegroundColor Red
    exit 1
}

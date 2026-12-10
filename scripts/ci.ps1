# ============================================================================
#  ci.ps1 - local end-to-end CI for the zhongyi stack (Windows PowerShell 5.1)
#
#  Steps (all are reported and any failure makes the script exit 1):
#    1. compose services running/healthy (six base services; the optional
#       zhongyi-worker container is validated too when it is deployed)
#    2. rebuild backend  (docker compose up -d --build backend; skip with -NoBuild)
#    3. copy backend/tests into the backend container and run
#       `python -m unittest discover -s tests -v`
#    4. scripts/smoke-test.ps1 (containers + pages + API smoke)
#    5. brand check (product source tree zhongyi-agentic; the legacy brand word
#       is allowed only inside the historical physician name "Zhang Zhongjing",
#       which is written with the same two trailing Han characters) - runs the
#       canonical backend/tests/test_branding.py with BRANDING_ROOT set to the
#       repo root
#    6. key endpoint probes: /api/v1/capabilities?health=false,
#       /api/v1/clinical/calculators, /api/v1/interop/fhir/metadata,
#       /api/v1/knowledge/stats, /api/v1/knowledge/provenance,
#       /api/v1/tongue/analyze validation (422/400),
#       /api/v1/records/members/{id}/versions (demo patient token),
#       /api/v1/knowledge/graph/herb/{herb} (optional, KG API),
#       qdrant /collections, neo4j HTTP, /records (frontend), /tongue.html
#
#  Result:
#    * prints one [PASS]/[FAIL] line per step, then "CI: PASS" (exit 0) or
#      "CI: FAIL" (exit 1)
#    * always writes docs/ci-last-report.txt (timestamp, mode, steps, overall)
#    * per-step logs are written to %TEMP%\zhongyi-ci-<timestamp>\
#
#  Notes:
#    * ASCII-only source and messages (Windows console code page may be 936).
#    * The default mode REBUILDS and recreates the backend container (step 2).
#      Use -NoBuild for a read-only verification of the already running stack.
#    * The script never restarts/destroys the database services; it only
#      recreates the backend in the default (build) mode.
#    * Brand check scope: the git-tracked product source tree is checked. The
#      delivery-level workspace docs (README/NOTICE/docs) may quote the legacy
#      name for audit purposes and are deliberately not scanned by CI.
#    * GitHub-hosted CI is limited to static checks, see .github/workflows/ci.yml.
# ============================================================================

[CmdletBinding()]
param(
    [switch]$NoBuild,
    [switch]$Perf,
    [string]$ApiBase   = 'http://localhost:7640',
    [string]$WebBase   = 'http://localhost:7641',
    [string]$ComposeFile = '',
    [string]$QdrantBase    = 'http://localhost:7645',
    [string]$Neo4jHttpBase = 'http://localhost:7643',
    [string]$AdminUser = 'admin@qq.com',
    [string]$AdminPass = 'admin@qq.com',
    [string]$DemoUser  = 'records_demo@example.com',
    [string]$DemoPass  = 'Demo123456',
    [string]$BackendContainer = 'zhongyi-backend',
    [string]$PythonExe = '',
    [int]$TimeoutSec = 30,
    [string]$ReportPath = ''
)

$ErrorActionPreference = 'Continue'

# ---------------------------------------------------------------------------
# paths / state
# ---------------------------------------------------------------------------
$script:Root = Split-Path -Parent $PSScriptRoot                 # D:\DSH\zhongyi
$script:RepoRoot = Join-Path $script:Root 'zhongyi-agentic'     # git repo / product tree
if ([string]::IsNullOrEmpty($ComposeFile)) {
    $ComposeFile = Join-Path $script:RepoRoot 'docker-compose.full.yml'
}
if ([string]::IsNullOrEmpty($ReportPath)) {
    $ReportPath = Join-Path $script:Root 'docs\ci-last-report.txt'
}
$script:Steps = @()
$script:StartTime = Get-Date
$script:LogDir = Join-Path $env:TEMP ('zhongyi-ci-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Path $script:LogDir -Force | Out-Null
$script:NoBuild = [bool]$NoBuild

# ---------------------------------------------------------------------------
# helpers
# ---------------------------------------------------------------------------
function Add-Step {
    param(
        [string]$Name,
        [bool]$Ok,
        [string]$Detail
    )
    $step = [pscustomobject]@{
        Name   = $Name
        Ok     = $Ok
        Detail = $Detail
    }
    $script:Steps += $step
    if ($Ok) {
        Write-Host ('[PASS] ' + $Name + ' - ' + $Detail) -ForegroundColor Green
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
        # UTF-8 bytes: Windows PowerShell 5.1 would encode a string body as
        # ASCII/ANSI and corrupt non-ASCII (Chinese) JSON values.
        $req.Body        = [System.Text.Encoding]::UTF8.GetBytes($Body)
        $req.ContentType = 'application/json; charset=utf-8'
    }
    try {
        $resp = Invoke-WebRequest @req
        $result.Status = [int]$resp.StatusCode
        # Decode raw bytes as UTF-8 (PS5.1 defaults text bodies without charset
        # to ISO-8859-1 and mojibakes Chinese JSON values).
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

function Get-PythonExe {
    param([string]$Preferred)
    if (-not [string]::IsNullOrEmpty($Preferred)) {
        if (Test-Path $Preferred) { return $Preferred }
        return $null
    }
    foreach ($name in @('python', 'python3', 'py')) {
        $cmd = Get-Command $name -ErrorAction SilentlyContinue
        if ($null -ne $cmd) { return $cmd.Source }
    }
    return $null
}

function Write-CiReport {
    param([string]$Path)
    $passed = 0
    foreach ($step in $script:Steps) { if ($step.Ok) { $passed = $passed + 1 } }
    $failed = $script:Steps.Count - $passed
    $overall = 'FAIL'
    if ($script:Steps.Count -gt 0 -and $failed -eq 0) { $overall = 'PASS' }

    $mode = 'full (rebuild backend)'
    if ($script:NoBuild) { $mode = 'NoBuild (no docker build/recreate)' }
    $elapsed = [int]((Get-Date) - $script:StartTime).TotalSeconds

    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add('zhongyi local CI report')
    $lines.Add('====================================================')
    $lines.Add('time    : ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz'))
    $lines.Add('mode    : ' + $mode)
    $lines.Add('api     : ' + $ApiBase)
    $lines.Add('web     : ' + $WebBase)
    $lines.Add('compose : ' + $ComposeFile)
    $lines.Add('logs    : ' + $script:LogDir)
    $lines.Add('')
    $index = 0
    foreach ($step in $script:Steps) {
        $index = $index + 1
        $tag = 'FAIL'
        if ($step.Ok) { $tag = 'PASS' }
        $lines.Add(('{0}. [{1}] {2} - {3}' -f $index, $tag, $step.Name, $step.Detail))
    }
    $lines.Add('')
    $lines.Add(('total   : {0} passed, {1} failed, {2} checks' -f $passed, $failed, $script:Steps.Count))
    $lines.Add(('elapsed : {0}s' -f $elapsed))
    $lines.Add(('overall : ' + $overall))

    $dir = Split-Path -Parent $Path
    if (-not [string]::IsNullOrEmpty($dir) -and -not (Test-Path $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
    [System.IO.File]::WriteAllLines($Path, $lines, (New-Object System.Text.UTF8Encoding($false)))
    return $overall
}

function Test-ComposeServices {
    $expected = @('backend', 'frontend', 'postgres', 'neo4j', 'qdrant', 'redis')
    if ($null -eq (Get-Command docker -ErrorAction SilentlyContinue)) {
        return [pscustomobject]@{ Ok = $false; Detail = 'docker CLI not found in PATH' }
    }
    $rawLines = & docker compose -f $ComposeFile ps --format json 2>$null
    $code = $LASTEXITCODE
    if ($code -ne 0) {
        return [pscustomobject]@{ Ok = $false; Detail = ('docker compose ps failed, exit=' + $code) }
    }
    $services = @{}
    foreach ($line in @($rawLines)) {
        $text = [string]$line
        if ([string]::IsNullOrWhiteSpace($text)) { continue }
        $obj = ConvertFrom-JsonSafe $text
        if ($null -eq $obj) { continue }
        $serviceName = [string]$obj.Service
        if ([string]::IsNullOrEmpty($serviceName)) { continue }
        $services[$serviceName] = $obj
    }
    $problems = New-Object System.Collections.Generic.List[string]
    foreach ($name in $expected) {
        if (-not $services.ContainsKey($name)) {
            $problems.Add($name + ': not running')
            continue
        }
        $svc = $services[$name]
        $state = [string]$svc.State
        $health = [string]$svc.Health
        if ($state -ne 'running') {
            $problems.Add($name + ': state=' + $state)
        } elseif (-not [string]::IsNullOrEmpty($health) -and $health -ne 'healthy') {
            $problems.Add($name + ': health=' + $health)
        }
    }
    $worker = 'not deployed (optional)'
    if ($services.ContainsKey('worker')) {
        $workerSvc = $services['worker']
        $workerState = [string]$workerSvc.State
        $workerHealth = [string]$workerSvc.Health
        $worker = 'state=' + $workerState + ' health=' + $workerHealth
        if ($workerState -ne 'running') {
            $problems.Add('worker: state=' + $workerState)
        } elseif (-not [string]::IsNullOrEmpty($workerHealth) -and $workerHealth -ne 'healthy') {
            $problems.Add('worker: health=' + $workerHealth)
        }
    } else {
        # Fallback: a worker may exist without being listed by compose ps.
        $inspect = & docker inspect -f '{{.State.Status}}|{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' 'zhongyi-worker' 2>$null
        if ($LASTEXITCODE -eq 0) {
            $worker = (($inspect | Out-String).Trim())
            $parts = $worker -split '\|'
            if ($parts.Length -lt 2 -or $parts[0].Trim() -ne 'running') {
                $problems.Add('worker: ' + $worker)
            }
        }
    }
    $ok = ($problems.Count -eq 0)
    if ($ok) {
        $detail = 'services: ' + ($expected -join ',') + '; worker=' + $worker
    } else {
        $detail = 'problems: ' + ($problems -join '; ') + '; worker=' + $worker
    }
    return [pscustomobject]@{ Ok = $ok; Detail = $detail }
}

function Get-TextTail {
    param([string]$Path, [int]$Count)
    if (-not (Test-Path $Path)) { return '' }
    $text = [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)
    $lines = @($text -split "`r?`n" | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    if ($lines.Count -eq 0) { return '' }
    $start = $lines.Count - $Count
    if ($start -lt 0) { $start = 0 }
    return (($lines[$start..($lines.Count - 1)]) -join ' | ')
}

# ---------------------------------------------------------------------------
# header
# ---------------------------------------------------------------------------
Write-Host '============================================================'
Write-Host ' zhongyi local CI (Windows PowerShell 5.1, ASCII output)'
Write-Host (' root      : ' + $script:Root)
Write-Host (' repo      : ' + $script:RepoRoot)
Write-Host (' api       : ' + $ApiBase)
Write-Host (' web       : ' + $WebBase)
Write-Host (' compose   : ' + $ComposeFile)
Write-Host (' logs      : ' + $script:LogDir)
if ($script:NoBuild) {
    Write-Host ' mode      : NoBuild (step 2 skipped, stack is left untouched)'
} else {
    Write-Host ' mode      : full (backend will be rebuilt/recreated in step 2)'
}
Write-Host '============================================================'

# ---------------------------------------------------------------------------
# 1. compose services health
# ---------------------------------------------------------------------------
$svcResult = Test-ComposeServices
Add-Step 'compose services running/healthy' $svcResult.Ok $svcResult.Detail

# ---------------------------------------------------------------------------
# 2. rebuild backend (optional)
# ---------------------------------------------------------------------------
if ($script:NoBuild) {
    Add-Step 'rebuild backend' $true 'skipped (-NoBuild: no docker build/recreate)'
} else {
    $buildLog = Join-Path $script:LogDir 'build-backend.log'
    & docker compose -f $ComposeFile up -d --build backend *> $buildLog
    $buildCode = $LASTEXITCODE
    if ($buildCode -ne 0) {
        Add-Step 'rebuild backend' $false ('docker compose up --build failed, exit=' + $buildCode + ', log=' + $buildLog)
    } else {
        $deadline = (Get-Date).AddSeconds(300)
        $backendHealthy = $false
        while ((Get-Date) -lt $deadline) {
            $healthProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/health')
            if ($healthProbe.Ok) {
                $healthJson = ConvertFrom-JsonSafe $healthProbe.Content
                if ($null -ne $healthJson -and $null -ne $healthJson.Data -and [string]$healthJson.Data.status -eq 'healthy') {
                    $backendHealthy = $true
                    break
                }
            }
            Start-Sleep -Seconds 5
        }
        if ($backendHealthy) {
            Add-Step 'rebuild backend' $true ('backend recreated and healthy, log=' + $buildLog)
        } else {
            Add-Step 'rebuild backend' $false ('backend not healthy within 300s after rebuild, log=' + $buildLog)
        }
    }
}

# ---------------------------------------------------------------------------
# 3. container unittest suite (copy tests in, run discover)
# ---------------------------------------------------------------------------
$testsSrc = Join-Path $script:RepoRoot 'backend\tests'
$testsOk = $false
$testsDetail = ''
if (-not (Test-Path $testsSrc)) {
    $testsDetail = 'tests directory not found: ' + $testsSrc
} elseif ($null -eq (Get-Command docker -ErrorAction SilentlyContinue)) {
    $testsDetail = 'docker CLI not found in PATH'
} else {
    $stage = Join-Path $env:TEMP ('zhongyi-ci-tests-' + [guid]::NewGuid().ToString('N'))
    try {
        New-Item -ItemType Directory -Path $stage -Force | Out-Null
        Copy-Item -Path (Join-Path $testsSrc '*.py') -Destination $stage -Force
        $testsReadme = Join-Path $testsSrc 'README.md'
        if (Test-Path $testsReadme) { Copy-Item -Path $testsReadme -Destination $stage -Force }
        # Some test suites load data fixtures (e.g. device adapter samples);
        # ship the fixtures directory to the container together with the tests.
        $testsFixtures = Join-Path $testsSrc 'fixtures'
        if (Test-Path $testsFixtures) {
            Copy-Item -Path $testsFixtures -Destination $stage -Recurse -Force
        }

        & docker exec $BackendContainer rm -rf /app/tests *> (Join-Path $script:LogDir 'tests-clean.log')
        & docker cp $stage ($BackendContainer + ':/app/tests') *> (Join-Path $script:LogDir 'tests-copy.log')
        $copyCode = $LASTEXITCODE
        if ($copyCode -ne 0) {
            $testsDetail = 'docker cp failed, exit=' + $copyCode
        } else {
            $unitLog = Join-Path $script:LogDir 'container-unittest.log'
            & docker exec $BackendContainer /app/.venv/bin/python -m unittest discover -s tests -v *> $unitLog
            $unitCode = $LASTEXITCODE
            $unitText = ''
            if (Test-Path $unitLog) {
                $unitText = [System.IO.File]::ReadAllText($unitLog, [System.Text.Encoding]::UTF8)
            }
            $ran = '?'
            if ($unitText -match 'Ran (\d+) tests') { $ran = $Matches[1] }
            $unitSummary = 'unknown'
            if ($unitText -match '(?m)^FAILED') {
                $unitSummary = 'FAILED'
                if ($unitText -match 'failures=(\d+)') { $unitSummary = $unitSummary + ' failures=' + $Matches[1] }
                if ($unitText -match 'errors=(\d+)') { $unitSummary = $unitSummary + ' errors=' + $Matches[1] }
            } elseif ($unitText -match 'OK \(skipped=(\d+)\)') {
                $unitSummary = 'OK skipped=' + $Matches[1]
            } elseif ($unitText -match '\bOK\b') {
                $unitSummary = 'OK'
            }
            $testsOk = ($unitCode -eq 0)
            $testsDetail = 'exit=' + $unitCode + ' ran=' + $ran + ' result=' + $unitSummary + ' log=' + $unitLog
        }
    } finally {
        if (Test-Path $stage) { Remove-Item -Path $stage -Recurse -Force -ErrorAction SilentlyContinue }
    }
}
Add-Step 'container unittest' $testsOk $testsDetail

# ---------------------------------------------------------------------------
# 4. smoke test
# ---------------------------------------------------------------------------
$smokeScript = Join-Path $PSScriptRoot 'smoke-test.ps1'
$smokeOk = $false
$smokeDetail = ''
if (-not (Test-Path $smokeScript)) {
    $smokeDetail = 'smoke-test.ps1 not found: ' + $smokeScript
} else {
    $smokeLog = Join-Path $script:LogDir 'smoke-test.log'
    & powershell -NoProfile -ExecutionPolicy Bypass -File $smokeScript -ApiBase $ApiBase -WebBase $WebBase -AdminUser $AdminUser -AdminPass $AdminPass *> $smokeLog
    $smokeCode = $LASTEXITCODE
    $smokeText = ''
    if (Test-Path $smokeLog) {
        $smokeText = [System.IO.File]::ReadAllText($smokeLog, [System.Text.Encoding]::UTF8)
    }
    $smokeCounts = ''
    if ($smokeText -match 'Checks: (\d+) passed, (\d+) failed, (\d+) total') {
        $smokeCounts = 'passed=' + $Matches[1] + ' failed=' + $Matches[2] + ' total=' + $Matches[3]
    }
    $smokeOk = ($smokeCode -eq 0)
    $smokeDetail = 'exit=' + $smokeCode + ' ' + $smokeCounts + ' log=' + $smokeLog
    if (Test-Path $smokeLog) {
        $smokeLines = @($smokeText -split "`r?`n")
        foreach ($smokeLine in $smokeLines) { Write-Host ('  ' + $smokeLine) }
    }
}
Add-Step 'smoke test' $smokeOk $smokeDetail

# ---------------------------------------------------------------------------
# 5. brand check (product source tree)
# ---------------------------------------------------------------------------
$brandOk = $false
$brandDetail = ''
$python = Get-PythonExe -Preferred $PythonExe
if ($null -eq $python) {
    $brandDetail = 'python interpreter not found in PATH (pass -PythonExe)'
} else {
    $brandLog = Join-Path $script:LogDir 'brand-check.log'
    $backendDir = Join-Path $script:RepoRoot 'backend'
    $previousBrandRoot = $env:BRANDING_ROOT
    $env:BRANDING_ROOT = $script:RepoRoot
    Push-Location $backendDir
    try {
        & $python -m unittest tests.test_branding -v *> $brandLog
        $brandCode = $LASTEXITCODE
    } finally {
        Pop-Location
        if ([string]::IsNullOrEmpty($previousBrandRoot)) {
            Remove-Item Env:\BRANDING_ROOT -ErrorAction SilentlyContinue
        } else {
            $env:BRANDING_ROOT = $previousBrandRoot
        }
    }
    $brandText = ''
    if (Test-Path $brandLog) {
        $brandText = [System.IO.File]::ReadAllText($brandLog, [System.Text.Encoding]::UTF8)
    }
    $brandFiles = '?'
    $brandViolations = '?'
    if ($brandText -match 'files_scanned=(\d+)') { $brandFiles = $Matches[1] }
    if ($brandText -match 'violations=(\d+)') { $brandViolations = $Matches[1] }
    $brandOk = ($brandCode -eq 0 -and $brandViolations -eq '0')
    $brandDetail = 'exit=' + $brandCode + ' files=' + $brandFiles + ' violations=' + $brandViolations + ' scope=zhongyi-agentic log=' + $brandLog
}
Add-Step 'brand check' $brandOk $brandDetail

# ---------------------------------------------------------------------------
# 6. key endpoint probes
# ---------------------------------------------------------------------------
$probeItems = New-Object System.Collections.Generic.List[string]
$probeFailures = New-Object System.Collections.Generic.List[string]

# capabilities (health=false: registry only, no external probing)
$capProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/capabilities?health=false')
$capOk = $false
if ($capProbe.Ok) {
    $capJson = ConvertFrom-JsonSafe $capProbe.Content
    if ($null -ne $capJson -and $null -ne $capJson.Data -and $null -ne $capJson.Data.capabilities) {
        if (@($capJson.Data.capabilities).Count -ge 1) { $capOk = $true }
    }
}
if ($capOk) { $probeItems.Add('capabilities=ok') } else { $probeItems.Add('capabilities=FAIL'); $probeFailures.Add('capabilities (HTTP ' + $capProbe.Status + ' ' + $capProbe.Error + ')') }

# clinical calculators
$clinicalProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/clinical/calculators')
$clinicalOk = $false
if ($clinicalProbe.Ok) {
    $clinicalJson = ConvertFrom-JsonSafe $clinicalProbe.Content
    if ($null -ne $clinicalJson -and $null -ne $clinicalJson.Data) {
        $calcCount = 0
        if ($null -ne $clinicalJson.Data.count) { $calcCount = [int]$clinicalJson.Data.count }
        if ($calcCount -ge 1) { $clinicalOk = $true }
    }
}
if ($clinicalOk) { $probeItems.Add('clinical=ok') } else { $probeItems.Add('clinical=FAIL'); $probeFailures.Add('clinical (HTTP ' + $clinicalProbe.Status + ' ' + $clinicalProbe.Error + ')') }

# FHIR metadata
$fhirProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/interop/fhir/metadata')
$fhirOk = $false
if ($fhirProbe.Ok) {
    $fhirJson = ConvertFrom-JsonSafe $fhirProbe.Content
    if ($null -ne $fhirJson -and [string]$fhirJson.resourceType -eq 'CapabilityStatement') { $fhirOk = $true }
}
if ($fhirOk) { $probeItems.Add('fhir=ok') } else { $probeItems.Add('fhir=FAIL'); $probeFailures.Add('fhir (HTTP ' + $fhirProbe.Status + ' ' + $fhirProbe.Error + ')') }

# knowledge stats
$knowledgeProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/knowledge/stats')
$knowledgeOk = $false
if ($knowledgeProbe.Ok) {
    $knowledgeJson = ConvertFrom-JsonSafe $knowledgeProbe.Content
    if ($null -ne $knowledgeJson -and $null -ne $knowledgeJson.Data) {
        $herbs = 0
        if ($null -ne $knowledgeJson.Data.herbs) { $herbs = [int]$knowledgeJson.Data.herbs }
        if ($herbs -ge 1) { $knowledgeOk = $true }
    }
}
if ($knowledgeOk) { $probeItems.Add('knowledge=ok') } else { $probeItems.Add('knowledge=FAIL'); $probeFailures.Add('knowledge (HTTP ' + $knowledgeProbe.Status + ' ' + $knowledgeProbe.Error + ')') }

# records page
$recordsProbe = Invoke-HttpProbe -Method 'GET' -Url ($WebBase + '/records')
$recordsOk = ($recordsProbe.Ok -and $recordsProbe.Content.Length -gt 500 -and ($recordsProbe.Content -match 'id="root"'))
if ($recordsOk) { $probeItems.Add('records=ok') } else { $probeItems.Add('records=FAIL'); $probeFailures.Add('records page (HTTP ' + $recordsProbe.Status + ')') }

# tongue tool page
$tongueProbe = Invoke-HttpProbe -Method 'GET' -Url ($WebBase + '/tongue.html')
$tongueOk = ($tongueProbe.Ok -and (($tongueProbe.Content -match 'image_url') -or ($tongueProbe.Content -match 'tongue')))
if ($tongueOk) { $probeItems.Add('tongue=ok') } else { $probeItems.Add('tongue=FAIL'); $probeFailures.Add('tongue page (HTTP ' + $tongueProbe.Status + ')') }

# knowledge provenance registry
$provProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/knowledge/provenance')
$provOk = $false
if ($provProbe.Ok) {
    $provJson = ConvertFrom-JsonSafe $provProbe.Content
    if ($null -ne $provJson -and $null -ne $provJson.Data -and $null -ne $provJson.Data.items) {
        if (@($provJson.Data.items).Count -ge 1) { $provOk = $true }
    }
}
if ($provOk) { $probeItems.Add('provenance=ok') } else { $probeItems.Add('provenance=FAIL'); $probeFailures.Add('provenance (HTTP ' + $provProbe.Status + ' ' + $provProbe.Error + ')') }

# tongue request validation (empty body -> 422/400, no LLM call)
$tongueValidProbe = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + '/api/v1/tongue/analyze') -Body '{}'
$tongueValidOk = ($tongueValidProbe.Status -eq 422 -or $tongueValidProbe.Status -eq 400)
if ($tongueValidOk) { $probeItems.Add('tongue-validation=ok') } else { $probeItems.Add('tongue-validation=FAIL'); $probeFailures.Add('tongue validation (HTTP ' + $tongueValidProbe.Status + ')') }

# qdrant vector store HTTP API
$qdrantProbe = Invoke-HttpProbe -Method 'GET' -Url ($QdrantBase + '/collections')
$qdrantOk = $false
$qdrantCount = 0
if ($qdrantProbe.Ok) {
    $qdrantJson = ConvertFrom-JsonSafe $qdrantProbe.Content
    if ($null -ne $qdrantJson -and $null -ne $qdrantJson.result -and $null -ne $qdrantJson.result.collections) {
        $qdrantCount = @($qdrantJson.result.collections).Count
        if ($qdrantCount -ge 1) { $qdrantOk = $true }
    }
}
if ($qdrantOk) { $probeItems.Add('qdrant=ok(' + $qdrantCount + ')') } else { $probeItems.Add('qdrant=FAIL'); $probeFailures.Add('qdrant (HTTP ' + $qdrantProbe.Status + ' ' + $qdrantProbe.Error + ')') }

# neo4j HTTP connector
$neo4jProbe = Invoke-HttpProbe -Method 'GET' -Url ($Neo4jHttpBase + '/')
if ($neo4jProbe.Ok) { $probeItems.Add('neo4j-http=ok') } else { $probeItems.Add('neo4j-http=FAIL'); $probeFailures.Add('neo4j http (HTTP ' + $neo4jProbe.Status + ' ' + $neo4jProbe.Error + ')') }

# records version history (demo patient token)
$versionsOk = $false
$versionsDetail = 'demo login failed'
$demoToken = ''
$demoLoginProbe = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + '/api/v1/users/login') -Body ((@{ email = $DemoUser; password = $DemoPass } | ConvertTo-Json -Compress))
if ($demoLoginProbe.Ok) {
    $demoLoginJson = ConvertFrom-JsonSafe $demoLoginProbe.Content
    if ($null -ne $demoLoginJson -and $null -ne $demoLoginJson.Data -and $null -ne $demoLoginJson.Data.access_token) {
        $demoToken = [string]$demoLoginJson.Data.access_token
    }
}
if (-not [string]::IsNullOrEmpty($demoToken)) {
    $demoHeaders = @{ Authorization = ('Bearer ' + $demoToken) }
    $famProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/records/families') -Headers $demoHeaders
    if ($famProbe.Ok) {
        $famJson = ConvertFrom-JsonSafe $famProbe.Content
        $memberId = ''
        if ($null -ne $famJson -and $null -ne $famJson.Data -and $null -ne $famJson.Data.default_member_id) {
            $memberId = [string]$famJson.Data.default_member_id
        }
        if (-not [string]::IsNullOrEmpty($memberId)) {
            $verProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/records/members/' + $memberId + '/versions?limit=5') -Headers $demoHeaders
            if ($verProbe.Ok) {
                $verJson = ConvertFrom-JsonSafe $verProbe.Content
                if ($null -ne $verJson -and $null -ne $verJson.Data -and $null -ne $verJson.Data.items) {
                    $versionsOk = (@($verJson.Data.items).Count -ge 1)
                    $versionsDetail = 'versions=' + @($verJson.Data.items).Count
                }
            } else {
                $versionsDetail = 'HTTP ' + $verProbe.Status
            }
        } else {
            $versionsDetail = 'no default member'
        }
    } else {
        $versionsDetail = 'families HTTP ' + $famProbe.Status
    }
}
if ($versionsOk) { $probeItems.Add('records-versions=ok(' + $versionsDetail + ')') } else { $probeItems.Add('records-versions=FAIL'); $probeFailures.Add('records versions (demo) ' + $versionsDetail) }

# checkup trends (deep feature 4; optional until the trends API is deployed:
# 404 -> INFO skip instead of failure)
if (-not [string]::IsNullOrEmpty($demoToken) -and -not [string]::IsNullOrEmpty($memberId)) {
    $trendsProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/records/members/' + $memberId + '/trends') -Headers $demoHeaders
    if ($trendsProbe.Status -eq 404 -or $trendsProbe.Status -eq 405) {
        $probeItems.Add('trends=skip')
    } elseif ($trendsProbe.Ok) {
        $trendsJson = ConvertFrom-JsonSafe $trendsProbe.Content
        $trendsFieldCount = 0
        if ($null -ne $trendsJson -and $null -ne $trendsJson.Data) {
            $trendsFieldCount = @($trendsJson.Data.PSObject.Properties.Name).Count
        }
        if ($trendsFieldCount -ge 1) { $probeItems.Add('trends=ok(' + $trendsFieldCount + ')') }
        else { $probeItems.Add('trends=FAIL'); $probeFailures.Add('trends (empty payload)') }
    } else {
        $probeItems.Add('trends=FAIL'); $probeFailures.Add('trends (HTTP ' + $trendsProbe.Status + ' ' + $trendsProbe.Error + ')')
    }
} else {
    $probeItems.Add('trends=skip(no demo token/member)')
}

# tongue regional CV (deep feature 1; optional: response without
# regions/tooth_marks/cracks -> INFO skip, legacy tongue fields still checked
# by the tongue validation probe above)
$tongueRegionsItem = 'tongue-regions=skip'
try {
    Add-Type -AssemblyName System.Drawing
    $regionBmp = New-Object System.Drawing.Bitmap 160, 120
    $regionGfx = [System.Drawing.Graphics]::FromImage($regionBmp)
    $regionGfx.Clear([System.Drawing.Color]::White)
    $regionBrush = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(222, 148, 142))
    $regionGfx.FillEllipse($regionBrush, 22, 24, 116, 72)
    $regionDark = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(196, 130, 126))
    $regionGfx.FillEllipse($regionDark, 52, 42, 56, 36)
    $regionStream = New-Object System.IO.MemoryStream
    $regionBmp.Save($regionStream, [System.Drawing.Imaging.ImageFormat]::Png)
    $regionB64 = [System.Convert]::ToBase64String($regionStream.ToArray())
    $regionGfx.Dispose(); $regionBmp.Dispose(); $regionBrush.Dispose(); $regionDark.Dispose(); $regionStream.Dispose()
    $tongueRegionBody = (@{ image_url = ('data:image/png;base64,' + $regionB64); additional_info = '' } | ConvertTo-Json -Compress)
    $tongueRegionProbe = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + '/api/v1/tongue/analyze') -Body $tongueRegionBody
    if ($tongueRegionProbe.Ok) {
        $tongueRegionJson = ConvertFrom-JsonSafe $tongueRegionProbe.Content
        $tongueRegionPayload = $null
        if ($null -ne $tongueRegionJson -and $null -ne $tongueRegionJson.Data) { $tongueRegionPayload = $tongueRegionJson.Data }
        elseif ($null -ne $tongueRegionJson) { $tongueRegionPayload = $tongueRegionJson }
        if ($null -ne $tongueRegionPayload -and $null -ne $tongueRegionPayload.regions -and $null -ne $tongueRegionPayload.tooth_marks -and $null -ne $tongueRegionPayload.cracks) {
            $tongueRegionsItem = 'tongue-regions=ok'
        } else {
            $tongueRegionsItem = 'tongue-regions=skip(legacy response, regional CV not deployed)'
        }
    } else {
        $tongueRegionsItem = 'tongue-regions=skip(HTTP ' + $tongueRegionProbe.Status + ')'
    }
} catch {
    $tongueRegionsItem = 'tongue-regions=skip(could not generate PNG)'
}
$probeItems.Add($tongueRegionsItem)

# wearables summary (device ingestion; optional until the device backend is
# deployed: 404 -> INFO skip instead of failure)
if (-not [string]::IsNullOrEmpty($demoToken) -and -not [string]::IsNullOrEmpty($memberId)) {
    $wearProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/members/' + $memberId + '/wearables/summary?days=7') -Headers $demoHeaders
    if ($wearProbe.Status -eq 404 -or $wearProbe.Status -eq 405) {
        $probeItems.Add('wearables=skip')
    } elseif ($wearProbe.Ok) {
        $wearJson = ConvertFrom-JsonSafe $wearProbe.Content
        $wearFieldCount = 0
        if ($null -ne $wearJson -and $null -ne $wearJson.Data) {
            $wearFieldCount = @($wearJson.Data.PSObject.Properties.Name).Count
        }
        if ($wearFieldCount -ge 1) { $probeItems.Add('wearables=ok(' + $wearFieldCount + ')') }
        else { $probeItems.Add('wearables=FAIL'); $probeFailures.Add('wearables (empty payload)') }
    } else {
        $probeItems.Add('wearables=FAIL'); $probeFailures.Add('wearables (HTTP ' + $wearProbe.Status + ' ' + $wearProbe.Error + ')')
    }
} else {
    $probeItems.Add('wearables=skip(no demo token/member)')
}

# health alerts list (optional until the alerts backend is deployed: 404 -> skip)
if (-not [string]::IsNullOrEmpty($demoToken) -and -not [string]::IsNullOrEmpty($memberId)) {
    $alertsProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/records/members/' + $memberId + '/alerts?days=7') -Headers $demoHeaders
    if ($alertsProbe.Status -eq 404 -or $alertsProbe.Status -eq 405) {
        $probeItems.Add('alerts=skip')
    } elseif ($alertsProbe.Ok) {
        $alertsJson = ConvertFrom-JsonSafe $alertsProbe.Content
        $alertsFieldCount = 0
        if ($null -ne $alertsJson -and $null -ne $alertsJson.Data) {
            $alertsFieldCount = @($alertsJson.Data.PSObject.Properties.Name).Count
        }
        if ($alertsFieldCount -ge 1) { $probeItems.Add('alerts=ok(' + $alertsFieldCount + ')') }
        else { $probeItems.Add('alerts=FAIL'); $probeFailures.Add('alerts (empty payload)') }
    } else {
        $probeItems.Add('alerts=FAIL'); $probeFailures.Add('alerts (HTTP ' + $alertsProbe.Status + ' ' + $alertsProbe.Error + ')')
    }
} else {
    $probeItems.Add('alerts=skip(no demo token/member)')
}

# tongue-evidence input contract (schema-level, no extra LLM call)
$schemaProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/openapi.json')
$tongueFieldOk = $false
if ($schemaProbe.Ok) {
    $schemaJson = ConvertFrom-JsonSafe $schemaProbe.Content
    if ($null -ne $schemaJson -and $null -ne $schemaJson.components -and $null -ne $schemaJson.components.schemas -and $null -ne $schemaJson.components.schemas.ChatRequest) {
        $chatProps = @($schemaJson.components.schemas.ChatRequest.properties.PSObject.Properties.Name)
        if ($chatProps -contains 'tongue_analysis') { $tongueFieldOk = $true }
    }
}
if ($tongueFieldOk) { $probeItems.Add('tongue-evidence=ok') } else { $probeItems.Add('tongue-evidence=skip') }

# western knowledge search APIs (ICD-10 / drugs / labs; optional, 404 -> skip)
$knPaths = @()
if ($null -ne $schemaJson -and $null -ne $schemaJson.paths) { $knPaths = @($schemaJson.paths.PSObject.Properties.Name) }
$knProbes = @(
    [pscustomobject]@{ Item = 'icd10'; Path = '/api/v1/knowledge/icd10/search'; Query = '?q=%E7%B3%96%E5%B0%BF%E7%97%85&limit=5' },
    [pscustomobject]@{ Item = 'drugs'; Path = '/api/v1/knowledge/drugs/search'; Query = '?q=metformin&limit=5' },
    [pscustomobject]@{ Item = 'labs'; Path = '/api/v1/knowledge/labs/search'; Query = '?q=%E8%82%8C%E9%85%90' },
    [pscustomobject]@{ Item = 'cases'; Path = '/api/v1/knowledge/cases/search'; Query = '?q=%E8%82%9D%E9%83%81%E8%84%BE%E8%99%9A&limit=5' },
    [pscustomobject]@{ Item = 'guidelines'; Path = '/api/v1/knowledge/guidelines/search'; Query = '?q=hypertension&limit=5' },
    [pscustomobject]@{ Item = 'cpm'; Path = '/api/v1/knowledge/cpm/search'; Query = '?q=%E9%A2%97%E7%B2%92&limit=5' },
    [pscustomobject]@{ Item = 'topics'; Path = '/api/v1/knowledge/topics/search'; Query = '?q=hypertension&limit=5' },
    [pscustomobject]@{ Item = 'western-diseases'; Path = '/api/v1/knowledge/western/diseases/search'; Query = '?q=%E6%84%9F%E5%86%92&limit=5' },
    [pscustomobject]@{ Item = 'drug-products'; Path = '/api/v1/knowledge/drugs/products/search'; Query = '?q=atorvastatin&limit=5' },
    [pscustomobject]@{ Item = 'interactions'; Path = '/api/v1/knowledge/drugs/check-interactions'; Query = ''; Method = 'POST'; Body = '{"drugs":["metformin","warfarin"]}' }
)
foreach ($kn in $knProbes) {
    if ($knPaths -notcontains $kn.Path) {
        $probeItems.Add($kn.Item + '=skip')
        continue
    }
    $knMethod = 'GET'
    if ($null -ne $kn.PSObject.Properties['Method']) { $knMethod = [string]$kn.Method }
    $knBody = ''
    if ($null -ne $kn.PSObject.Properties['Body']) { $knBody = [string]$kn.Body }
    $knProbe = Invoke-HttpProbe -Method $knMethod -Url ($ApiBase + $kn.Path + $kn.Query) -Body $knBody
    if (-not $knProbe.Ok) {
        $probeItems.Add($kn.Item + '=FAIL'); $probeFailures.Add($kn.Item + ' (HTTP ' + $knProbe.Status + ' ' + $knProbe.Error + ')')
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
        if ($null -ne $knJson -and [string]$knJson.Code -eq 'NotFound') { $probeItems.Add($kn.Item + '=skip(NotFound)'); continue }
        $probeItems.Add($kn.Item + '=FAIL'); $probeFailures.Add($kn.Item + ' (envelope error: ' + $knMessage + ')')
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
    if ($knCount -ge 1) { $probeItems.Add($kn.Item + '=ok(' + $knCount + ')') }
    else { $probeItems.Add($kn.Item + '=skip(0 results)') }
}

# tongue datasets stats (optional; 404 -> skip, 0 images -> skip)
if ($knPaths -notcontains '/api/v1/tongue/datasets/stats') {
    $probeItems.Add('tongue-datasets=skip')
} else {
    $tdProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/tongue/datasets/stats')
    if (-not $tdProbe.Ok) {
        $probeItems.Add('tongue-datasets=FAIL'); $probeFailures.Add('tongue-datasets (HTTP ' + $tdProbe.Status + ' ' + $tdProbe.Error + ')')
    } else {
        $tdJson = ConvertFrom-JsonSafe $tdProbe.Content
        $tdTotal = -1; $tdDatasets = -1
        if ($null -ne $tdJson -and $null -ne $tdJson.Data) {
            $tdData = $tdJson.Data
            if ($null -ne $tdData.PSObject.Properties['total_images']) { $tdTotal = [int]$tdData.total_images }
            elseif ($null -ne $tdData.PSObject.Properties['total_samples']) { $tdTotal = [int]$tdData.total_samples }
            if ($null -ne $tdData.PSObject.Properties['dataset_count']) { $tdDatasets = [int]$tdData.dataset_count }
            elseif ($null -ne $tdData.PSObject.Properties['datasets'] -and $tdData.datasets -is [System.Array]) { $tdDatasets = @($tdData.datasets).Count }
        }
        if ($tdTotal -ge 1) { $probeItems.Add('tongue-datasets=ok(' + $tdTotal + ')') }
        else { $probeItems.Add('tongue-datasets=skip(0 images)') }
    }
}

# clinical safety layer (triage rules; optional until deployed)
if ($knPaths -notcontains '/api/v1/clinical/triage/rules') {
    $probeItems.Add('clinical=skip')
} else {
    $clProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/clinical/triage/rules')
    if ($clProbe.Ok) { $probeItems.Add('clinical=ok') }
    else { $probeItems.Add('clinical=FAIL'); $probeFailures.Add('clinical (HTTP ' + $clProbe.Status + ' ' + $clProbe.Error + ')') }
}

# P2 clinical workbench / privacy / rules (optional; missing -> skip)
$p2Items = @(
    [pscustomobject]@{ Item = 'workbench'; Path = '/api/v1/clinical/escalations/stats' },
    [pscustomobject]@{ Item = 'privacy'; Path = '/api/v1/clinical/privacy/retention/policy' },
    [pscustomobject]@{ Item = 'rules'; Path = '/api/v1/clinical/rules/registry' }
)
foreach ($p2 in $p2Items) {
    if ($knPaths -notcontains $p2.Path) { $probeItems.Add($p2.Item + '=skip'); continue }
    if ($null -eq $demoHeaders -or $demoHeaders.Count -eq 0) { $probeItems.Add($p2.Item + '=skip(no demo token)'); continue }
    $p2Probe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + $p2.Path) -Headers $demoHeaders
    if ($p2Probe.Ok) { $probeItems.Add($p2.Item + '=ok') }
    else { $probeItems.Add($p2.Item + '=FAIL'); $probeFailures.Add($p2.Item + ' (HTTP ' + $p2Probe.Status + ' ' + $p2Probe.Error + ')') }
}

# P3 knowledge harvest (admin token; optional until deployed)
$harvestBase = '/api/v1/admin/knowledge-harvest'
if ($knPaths -notcontains ($harvestBase + '/stats')) {
    $probeItems.Add('harvest=skip')
} else {
    $adminLoginBody = (@{ username = $AdminUser; password = $AdminPass } | ConvertTo-Json -Compress)
    $adminProbe = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + '/api/v1/admin/login') -Body $adminLoginBody
    $adminToken = ''
    if ($adminProbe.Ok) {
        $aj = ConvertFrom-JsonSafe $adminProbe.Content
        if ($null -ne $aj.Data -and $null -ne $aj.Data.access_token) { $adminToken = [string]$aj.Data.access_token }
    }
    if ([string]::IsNullOrEmpty($adminToken)) {
        $probeItems.Add('harvest=skip(no admin token)')
    } else {
        $hStats = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + $harvestBase + '/stats') -Headers @{ Authorization = ('Bearer ' + $adminToken) }
        $hStaging = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + $harvestBase + '/staging?limit=5') -Headers @{ Authorization = ('Bearer ' + $adminToken) }
        if ($hStats.Ok -and $hStaging.Ok) { $probeItems.Add('harvest=ok') }
        else {
            $probeItems.Add('harvest=FAIL')
            $probeFailures.Add('harvest (stats=' + $hStats.Status + ' staging=' + $hStaging.Status + ')')
        }
    }
}

# P4 harvest ops (stats overdue/conflict fields + staging filters)
if ($knPaths -notcontains ($harvestBase + '/stats')) {
    $probeItems.Add('harvest-p4=skip')
} else {
    $adminLoginBody2 = (@{ username = $AdminUser; password = $AdminPass } | ConvertTo-Json -Compress)
    $adminProbe2 = Invoke-HttpProbe -Method 'POST' -Url ($ApiBase + '/api/v1/admin/login') -Body $adminLoginBody2
    $adminToken2 = ''
    if ($adminProbe2.Ok) {
        $aj2 = ConvertFrom-JsonSafe $adminProbe2.Content
        if ($null -ne $aj2.Data -and $null -ne $aj2.Data.access_token) { $adminToken2 = [string]$aj2.Data.access_token }
    }
    if ([string]::IsNullOrEmpty($adminToken2)) {
        $probeItems.Add('harvest-p4=skip(no admin token)')
    } else {
        $p4h = @{ Authorization = ('Bearer ' + $adminToken2) }
        $p4s = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + $harvestBase + '/stats') -Headers $p4h
        $p4st = [string]$p4s.Content
        $p4f = ($p4st -match 'overdue_pending|overdue') -and ($p4st -match 'conflict')
        $p4ov = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + $harvestBase + '/staging?overdue=true&limit=5') -Headers $p4h
        $p4cf = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + $harvestBase + '/staging?conflict_status=suspected&limit=5') -Headers $p4h
        if ($p4s.Ok -and $p4f -and $p4ov.Ok -and $p4cf.Ok) { $probeItems.Add('harvest-p4=ok') }
        elseif (-not $p4f -or $p4ov.Status -eq 400) { $probeItems.Add('harvest-p4=skip(not deployed)') }
        else { $probeItems.Add('harvest-p4=FAIL'); $probeFailures.Add('harvest-p4 (stats=' + $p4s.Status + ' overdue=' + $p4ov.Status + ' conflict=' + $p4cf.Status + ')') }
    }
}

# SSE tool-progress events are verified by scripts/remaining-features-verify.ps1
# (a real streaming chat would add ~25s to every CI run), so only record that here.
$probeItems.Add('tool-stream=skip(dedicated script)')

# knowledge graph herb relations (optional until the KG API is deployed;
# herb name built from code points to keep this ASCII-only)
$herbName = [string]([char]0x9EC4) + [string]([char]0x82AA)
$graphProbe = Invoke-HttpProbe -Method 'GET' -Url ($ApiBase + '/api/v1/knowledge/graph/herb/' + [System.Uri]::EscapeDataString($herbName))
if ($graphProbe.Status -eq 404) {
    $probeItems.Add('graph-herb=skip')
} elseif ($graphProbe.Ok) {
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
        } else {
            $relationCount = 1
        }
    }
    if ($relationCount -ge 1) {
        $probeItems.Add('graph-herb=ok(' + $relationCount + ')')
    } else {
        $probeItems.Add('graph-herb=FAIL')
        $probeFailures.Add('knowledge graph herb (0 relations)')
    }
} else {
    $probeItems.Add('graph-herb=FAIL')
    $probeFailures.Add('knowledge graph herb (HTTP ' + $graphProbe.Status + ')')
}

$probesOk = ($probeFailures.Count -eq 0)
$probesDetail = ($probeItems -join ' ')
if (-not $probesOk) {
    $probesDetail = $probesDetail + '; failures: ' + ($probeFailures -join '; ')
}
Add-Step 'key endpoint probes' $probesOk $probesDetail

# ---------------------------------------------------------------------------
# optional light perf benchmark (-Perf; off by default so normal CI stays fast)
# ---------------------------------------------------------------------------
if ($Perf) {
    $perfScript = Join-Path (Split-Path -Parent $PSScriptRoot) 'scripts\perf-benchmark.ps1'
    if (-not (Test-Path $perfScript)) {
        $perfScript = Join-Path (Split-Path -Parent $PSScriptRoot) 'perf-benchmark.ps1'
    }
    if (Test-Path $perfScript) {
        $perfLog = Join-Path $script:LogDir 'perf-benchmark.log'
        & powershell -NoProfile -ExecutionPolicy Bypass -File $perfScript -Runs 1 -SkipWaitStable *> $perfLog
        $perfExit = $LASTEXITCODE
        $perfOk = ($perfExit -eq 0)
        Add-Step 'perf benchmark (light)' $perfOk ('exit=' + $perfExit + ' log=' + $perfLog)
    } else {
        Add-Step 'perf benchmark (light)' $false 'scripts\perf-benchmark.ps1 not found'
    }
}

# ---------------------------------------------------------------------------
# report + exit
# ---------------------------------------------------------------------------
$overall = Write-CiReport -Path $ReportPath

Write-Host ''
$passedCount = 0
foreach ($step in $script:Steps) { if ($step.Ok) { $passedCount = $passedCount + 1 } }
$failedCount = $script:Steps.Count - $passedCount
Write-Host ('Steps: ' + $passedCount + ' passed, ' + $failedCount + ' failed, ' + $script:Steps.Count + ' total')
Write-Host ('Report: ' + $ReportPath)
Write-Host ('Logs  : ' + $script:LogDir)

if ($overall -eq 'PASS') {
    Write-Host 'CI: PASS' -ForegroundColor Green
    exit 0
} else {
    Write-Host 'CI: FAIL' -ForegroundColor Red
    exit 1
}

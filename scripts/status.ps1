#Requires -Version 5.1
<#
.SYNOPSIS
    Show the Zhongyi stack status: compose services, container health and HTTP probes.

.DESCRIPTION
    Runs docker compose -f docker-compose.full.yml ps from the repository root
    (the sibling folder zhongyi-agentic of this scripts folder), prints the
    status/health of every zhongyi-* container, then probes
    http://localhost:7640/health and http://localhost:7641/ with
    Invoke-WebRequest. This script only reports; it never changes anything.

.EXAMPLE
    .\status.ps1
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

function Write-Step {
    param([string]$Message)
    Write-Host ('[zhongyi] ' + $Message) -ForegroundColor Cyan
}

function Write-Fail {
    param([string]$Message)
    Write-Host ('[zhongyi] ' + $Message) -ForegroundColor Red
}

function Exit-WithError {
    param([string]$Message)
    Write-Host ('[zhongyi] ERROR: ' + $Message) -ForegroundColor Red
    exit 1
}

function Get-RepoRootPath {
    if ([string]::IsNullOrEmpty($PSScriptRoot)) {
        Exit-WithError 'Cannot locate the script folder ($PSScriptRoot is empty). Run this script from its .ps1 file.'
    }
    $candidate = Join-Path -Path $PSScriptRoot -ChildPath '..\zhongyi-agentic'
    try {
        $fullPath = [System.IO.Path]::GetFullPath($candidate)
    } catch {
        Exit-WithError ('Cannot resolve the repository root: ' + $_.Exception.Message)
    }
    if (-not (Test-Path -LiteralPath $fullPath -PathType Container)) {
        Exit-WithError ('Repository root not found: ' + $fullPath + ' (expected the sibling folder zhongyi-agentic).')
    }
    return $fullPath
}

function Assert-ComposeFile {
    param([string]$RepoRoot)
    $composeFile = Join-Path -Path $RepoRoot -ChildPath 'docker-compose.full.yml'
    if (-not (Test-Path -LiteralPath $composeFile -PathType Leaf)) {
        Exit-WithError ('Compose file not found: ' + $composeFile)
    }
}

function Test-DockerCli {
    $command = Get-Command -Name docker -ErrorAction SilentlyContinue
    return ($null -ne $command)
}

function Test-DockerDaemon {
    try {
        $null = & docker info --format '{{.ServerVersion}}' 2>$null
        return ($LASTEXITCODE -eq 0)
    } catch {
        return $false
    }
}

function Get-ContainerHealthRows {
    param([string[]]$ContainerNames)
    $inspectFormat = '{{.Name}}|{{.State.Status}}|{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}'
    $rows = @()
    foreach ($containerName in $ContainerNames) {
        $line = ''
        try {
            $raw = & docker inspect --format $inspectFormat $containerName 2>$null
            if ($null -ne $raw) {
                $line = ($raw | Out-String).Trim()
            }
        } catch {
            $line = ''
        }
        if ([string]::IsNullOrEmpty($line)) {
            $rows += [pscustomobject]@{ Name = $containerName; Status = 'missing'; Health = '-' }
            continue
        }
        $parts = $line -split '\|'
        $name = $parts[0]
        if ($name.StartsWith('/')) {
            $name = $name.Substring(1)
        }
        $state = 'unknown'
        if ($parts.Length -gt 1) {
            $state = $parts[1]
        }
        $health = 'unknown'
        if ($parts.Length -gt 2) {
            $health = $parts[2]
        }
        $rows += [pscustomobject]@{ Name = $name; Status = $state; Health = $health }
    }
    return $rows
}

function Get-UrlStatusCode {
    param([string]$Url)
    $command = Get-Command -Name Invoke-WebRequest -ErrorAction SilentlyContinue
    if ($null -eq $command) {
        return -1
    }
    $requestParams = @{ Uri = $Url; TimeoutSec = 5; ErrorAction = 'Stop' }
    if ($command.Parameters.ContainsKey('UseBasicParsing')) {
        $requestParams['UseBasicParsing'] = $true
    }
    try {
        $response = Invoke-WebRequest @requestParams
        return [int]($response.StatusCode)
    } catch {
        $exception = $_.Exception
        if ($null -ne $exception) {
            $response = $exception.Response
            if ($null -ne $response) {
                try {
                    return [int]($response.StatusCode)
                } catch {
                    return -1
                }
            }
        }
        return -1
    }
}

$repoRoot = Get-RepoRootPath
Assert-ComposeFile -RepoRoot $repoRoot
Write-Step ('Repository: ' + $repoRoot)
Write-Step 'Ports: frontend 7641 | API 7640 | PostgreSQL 7642 | Neo4j 7643/7644 | Qdrant 7645/7646 | Redis 7647'
Write-Host ''

if (-not (Test-DockerCli)) {
    Write-Fail 'The docker command was not found; cannot inspect the stack.'
    exit 1
}

$dockerReady = Test-DockerDaemon
if ($dockerReady) {
    Write-Host '[zhongyi] === docker compose ps ===' -ForegroundColor Cyan
    Push-Location -LiteralPath $repoRoot
    $psExitCode = 0
    try {
        & docker compose -f docker-compose.full.yml ps
        $psExitCode = $LASTEXITCODE
    } catch {
        Write-Fail ('docker compose ps failed: ' + $_.Exception.Message)
        $psExitCode = -1
    } finally {
        Pop-Location
    }
    if ($psExitCode -ne 0) {
        Write-Fail 'docker compose ps returned a non-zero exit code.'
    }

    Write-Host ''
    Write-Host '[zhongyi] === container health ===' -ForegroundColor Cyan
    $expected = @(
        'zhongyi-postgres',
        'zhongyi-neo4j',
        'zhongyi-qdrant',
        'zhongyi-redis',
        'zhongyi-backend',
        'zhongyi-frontend'
    )
    $healthRows = Get-ContainerHealthRows -ContainerNames $expected
    $tableText = $healthRows | Format-Table -AutoSize | Out-String -Width 200
    Write-Host $tableText
} else {
    Write-Fail 'Docker daemon is not running; skipping docker compose ps and container health.'
    Write-Fail 'Start it with .\start.ps1 (it can start Docker Desktop automatically).'
}

Write-Host ''
Write-Host '[zhongyi] === HTTP probes ===' -ForegroundColor Cyan
$apiCode = Get-UrlStatusCode -Url 'http://localhost:7640/health'
$frontCode = Get-UrlStatusCode -Url 'http://localhost:7641/'

if ($apiCode -ge 200 -and $apiCode -lt 400) {
    Write-Host ('[zhongyi] API health   http://localhost:7640/health  -> HTTP ' + $apiCode) -ForegroundColor Green
} elseif ($apiCode -eq -1) {
    Write-Host '[zhongyi] API health   http://localhost:7640/health  -> unreachable' -ForegroundColor Red
} else {
    Write-Host ('[zhongyi] API health   http://localhost:7640/health  -> HTTP ' + $apiCode) -ForegroundColor Yellow
}

if ($frontCode -ge 200 -and $frontCode -lt 400) {
    Write-Host ('[zhongyi] Frontend     http://localhost:7641/          -> HTTP ' + $frontCode) -ForegroundColor Green
} elseif ($frontCode -eq -1) {
    Write-Host '[zhongyi] Frontend     http://localhost:7641/          -> unreachable' -ForegroundColor Red
} else {
    Write-Host ('[zhongyi] Frontend     http://localhost:7641/          -> HTTP ' + $frontCode) -ForegroundColor Yellow
}

Write-Host ''
$apiReady = ($apiCode -ge 200 -and $apiCode -lt 400)
$frontReady = ($frontCode -ge 200 -and $frontCode -lt 400)
if ($dockerReady -and $apiReady -and $frontReady) {
    Write-Host '[zhongyi] Overall: READY (frontend http://localhost:7641, API docs http://localhost:7640/docs)' -ForegroundColor Green
} else {
    Write-Host '[zhongyi] Overall: NOT READY (see the details above; after start.ps1 allow a few minutes for pulls/builds)' -ForegroundColor Red
}
exit 0

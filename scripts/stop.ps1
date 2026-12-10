#Requires -Version 5.1
<#
.SYNOPSIS
    Stop the Zhongyi stack (containers only by default).

.DESCRIPTION
    Runs docker compose -f docker-compose.full.yml stop from the repository
    root (the sibling folder zhongyi-agentic of this scripts folder).

    With -Down the containers and the compose network are removed:
        docker compose -f docker-compose.full.yml down
    Data volumes are kept (-v is not used), so database data survives.
    The Docker daemon is not stopped.

.PARAMETER Down
    Also remove the containers and the zhongyi-network (volumes are kept).

.EXAMPLE
    .\stop.ps1

.EXAMPLE
    .\stop.ps1 -Down
#>
[CmdletBinding()]
param(
    [switch]$Down
)

$ErrorActionPreference = 'Stop'

function Write-Step {
    param([string]$Message)
    Write-Host ('[zhongyi] ' + $Message) -ForegroundColor Cyan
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

$repoRoot = Get-RepoRootPath
Assert-ComposeFile -RepoRoot $repoRoot
Write-Step ('Repository: ' + $repoRoot)

if (-not (Test-DockerCli)) {
    Exit-WithError 'The docker command was not found. Install Docker Desktop (with Compose) or add docker.exe to PATH.'
}

if (-not (Test-DockerDaemon)) {
    Write-Step 'Docker daemon is not running; the zhongyi containers are already stopped.'
    exit 0
}

if ($Down) {
    $composeArgs = @('compose', '-f', 'docker-compose.full.yml', 'down')
} else {
    $composeArgs = @('compose', '-f', 'docker-compose.full.yml', 'stop')
}
Write-Step ('Running: docker ' + ($composeArgs -join ' '))

Push-Location -LiteralPath $repoRoot
$composeExitCode = 0
try {
    & docker @composeArgs
    $composeExitCode = $LASTEXITCODE
} catch {
    Write-Host ('[zhongyi] ERROR: ' + $_.Exception.Message) -ForegroundColor Red
    $composeExitCode = -1
} finally {
    Pop-Location
}

if ($composeExitCode -ne 0) {
    if ($composeExitCode -gt 0) {
        Write-Host ('[zhongyi] ERROR: docker compose failed with exit code ' + $composeExitCode + '.') -ForegroundColor Red
    }
    Write-Host '[zhongyi] Run .\status.ps1 to inspect the current container state.' -ForegroundColor Red
    exit 1
}

Write-Host ''
if ($Down) {
    Write-Step 'Containers and network zhongyi-network removed.'
    Write-Step 'Named data volumes kept (docker compose down without -v):'
    Write-Step '  zhongyi-postgres-data, zhongyi-neo4j-data, zhongyi-neo4j-plugins,'
    Write-Step '  zhongyi-qdrant-data, zhongyi-redis-data'
} else {
    Write-Step 'Containers stopped; data volumes and network are kept.'
}
Write-Step 'Start again with .\start.ps1'
exit 0

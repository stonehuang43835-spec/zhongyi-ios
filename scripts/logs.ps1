#Requires -Version 5.1
<#
.SYNOPSIS
    Show logs of one service of the Zhongyi stack.

.DESCRIPTION
    Runs docker compose -f docker-compose.full.yml logs --tail <Tail> <Service>
    from the repository root (the sibling folder zhongyi-agentic of this
    scripts folder).

.PARAMETER Service
    Service name: backend (default), frontend, postgres, neo4j, qdrant,
    redis, or all.

.PARAMETER Tail
    Number of trailing lines per service log (default 200).

.EXAMPLE
    .\logs.ps1

.EXAMPLE
    .\logs.ps1 -Service frontend -Tail 50

.EXAMPLE
    .\logs.ps1 -Service all -Tail 500
#>
[CmdletBinding()]
param(
    [string]$Service = 'backend',
    [int]$Tail = 200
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

$validServices = @('backend', 'frontend', 'postgres', 'neo4j', 'qdrant', 'redis', 'all')
if ($validServices -notcontains $Service) {
    Exit-WithError ('Unknown service "' + $Service + '". Valid values: ' + ($validServices -join ', '))
}
if ($Tail -lt 1) {
    Exit-WithError '-Tail must be 1 or greater.'
}

$repoRoot = Get-RepoRootPath
Assert-ComposeFile -RepoRoot $repoRoot
Write-Step ('Repository: ' + $repoRoot)

if (-not (Test-DockerCli)) {
    Exit-WithError 'The docker command was not found. Install Docker Desktop (with Compose) or add docker.exe to PATH.'
}

if (-not (Test-DockerDaemon)) {
    Exit-WithError 'Docker daemon is not running. Start the stack first with .\start.ps1.'
}

$tailArg = [string]$Tail
$composeArgs = @('compose', '-f', 'docker-compose.full.yml', 'logs', '--tail', $tailArg)
if ($Service -ne 'all') {
    $composeArgs += $Service
}
Write-Step ('Running: docker ' + ($composeArgs -join ' ') + '  (last ' + $Tail + ' lines)')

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
    Write-Host ('[zhongyi] ERROR: docker compose logs failed with exit code ' + $composeExitCode + '.') -ForegroundColor Red
    exit 1
}
exit 0

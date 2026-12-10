#Requires -Version 5.1
<#
.SYNOPSIS
    Start the Zhongyi multi-agent TCM consultation stack with Docker Compose.

.DESCRIPTION
    Makes sure the Docker daemon is available (starts Docker Desktop and waits
    up to -TimeoutSeconds, default 300), then runs from the repository root
    (the sibling folder zhongyi-agentic of this scripts folder):

        docker compose -f docker-compose.full.yml up -d

    Add -Build to rebuild the backend and frontend images (up -d --build).

    Port map: frontend 7641, API 7640, PostgreSQL 7642, Neo4j 7643/7644,
    Qdrant 7645/7646, Redis 7647. Container names are zhongyi-*.

.PARAMETER Build
    Rebuild the backend and frontend images before starting.

.PARAMETER DockerDesktopPath
    Full path to Docker Desktop.exe. The default is the standard install path.

.PARAMETER TimeoutSeconds
    Maximum number of seconds to wait for the Docker daemon (default 300).

.EXAMPLE
    .\start.ps1

.EXAMPLE
    .\start.ps1 -Build
#>
[CmdletBinding()]
param(
    [switch]$Build,
    [string]$DockerDesktopPath = 'C:\Program Files\Docker\Docker\Docker Desktop.exe',
    [int]$TimeoutSeconds = 300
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

function Start-DockerDesktopApp {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        $fallbacks = @(
            'C:\Program Files\Docker\Docker\Docker Desktop.exe',
            (Join-Path -Path $env:ProgramFiles -ChildPath 'Docker\Docker\Docker Desktop.exe')
        )
        foreach ($fallback in $fallbacks) {
            if (Test-Path -LiteralPath $fallback -PathType Leaf) {
                $Path = $fallback
                break
            }
        }
    }
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw ('Docker Desktop executable not found: ' + $Path + '. Start Docker Desktop manually and rerun this script.')
    }
    Write-Step ('Starting Docker Desktop: ' + $Path)
    Start-Process -FilePath $Path | Out-Null
}

function Wait-DockerDaemon {
    param([int]$Timeout)
    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    $nextNotice = 15
    while ($watch.Elapsed.TotalSeconds -lt $Timeout) {
        if (Test-DockerDaemon) {
            $seconds = [int]$watch.Elapsed.TotalSeconds
            Write-Step ('Docker daemon is ready after ' + $seconds + ' seconds.')
            return $true
        }
        $elapsed = [int]$watch.Elapsed.TotalSeconds
        if ($elapsed -ge $nextNotice) {
            Write-Step ('Waiting for the Docker daemon (' + $elapsed + 's / ' + $Timeout + 's)...')
            $nextNotice = $nextNotice + 15
        }
        Start-Sleep -Seconds 3
    }
    return (Test-DockerDaemon)
}

if ($TimeoutSeconds -lt 1) {
    Exit-WithError '-TimeoutSeconds must be 1 or greater.'
}

$repoRoot = Get-RepoRootPath
Assert-ComposeFile -RepoRoot $repoRoot
Write-Step ('Repository: ' + $repoRoot)

if (-not (Test-DockerCli)) {
    Exit-WithError 'The docker command was not found. Install Docker Desktop (with Compose) or add docker.exe to PATH.'
}

if (-not (Test-DockerDaemon)) {
    Write-Step 'Docker daemon is not running.'
    try {
        Start-DockerDesktopApp -Path $DockerDesktopPath
    } catch {
        Exit-WithError $_.Exception.Message
    }
    Write-Step ('Waiting up to ' + $TimeoutSeconds + ' seconds for the Docker daemon. Docker Desktop may show a startup window...')
    if (-not (Wait-DockerDaemon -Timeout $TimeoutSeconds)) {
        Exit-WithError ('Docker daemon was not ready within ' + $TimeoutSeconds + ' seconds. Check Docker Desktop, then rerun this script.')
    }
}

$serverVersion = ''
try {
    $rawVersion = & docker info --format '{{.ServerVersion}}' 2>$null
    if ($null -ne $rawVersion) {
        $serverVersion = ($rawVersion | Out-String).Trim()
    }
} catch {
    $serverVersion = ''
}
if ([string]::IsNullOrEmpty($serverVersion)) {
    Write-Step 'Docker daemon is ready.'
} else {
    Write-Step ('Docker daemon is ready (server ' + $serverVersion + ').')
}

$composeArgs = @('compose', '-f', 'docker-compose.full.yml', 'up', '-d')
if ($Build) {
    $composeArgs += '--build'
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
        Write-Host ('[zhongyi] ERROR: docker compose up failed with exit code ' + $composeExitCode + '.') -ForegroundColor Red
    }
    Write-Host '[zhongyi] Inspect .\logs.ps1 -Service backend or run .\status.ps1 for details.' -ForegroundColor Red
    Write-Host '[zhongyi] If image pulls fail, check network / proxy / registry settings and retry.' -ForegroundColor Red
    exit 1
}

Write-Host ''
Write-Step 'Stack start requested (detached mode).'
Write-Step 'First start pulls images and builds backend/frontend; it may take several minutes.'
Write-Step 'Frontend UI:      http://localhost:7641'
Write-Step 'API docs:         http://localhost:7640/docs'
Write-Step 'API health:       http://localhost:7640/health'
Write-Step 'Neo4j browser:    http://localhost:7643'
Write-Step 'Qdrant UI:        http://localhost:7645/dashboard'
Write-Host ''
Write-Step 'Check readiness: .\status.ps1'
Write-Step 'View logs:       .\logs.ps1 -Service backend'
Write-Step 'Stop stack:      .\stop.ps1'
exit 0

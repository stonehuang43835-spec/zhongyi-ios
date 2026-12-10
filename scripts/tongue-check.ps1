#Requires -Version 5.1
<#
.SYNOPSIS
    Analyze a local tongue photo through the running Zhongyi tongue-analysis API.

.DESCRIPTION
    Encodes a local image as base64 data URL, POSTs it to
    http://localhost:7640/api/v1/tongue/analyze and prints the structured result.
    Backend must be running (scripts\start.ps1) and the vision model configured
    in backend/.env (VISION_SERVICE / VISION_MODEL / OPENAI_API_KEY / OPENAI_BASE_URL).

.PARAMETER ImagePath
    Path to the tongue photo (jpg/png/webp/gif).

.PARAMETER Extra
    Optional free-text context, e.g. "怕冷、无汗、二便正常".

.PARAMETER ApiBase
    API base URL. Default http://localhost:7640

.EXAMPLE
    .\tongue-check.ps1 -ImagePath D:\photo\tongue.jpg -Extra "怕冷、无汗"
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$ImagePath,
    [string]$Extra = '',
    [string]$ApiBase = 'http://localhost:7640'
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

if (-not (Test-Path -LiteralPath $ImagePath -PathType Leaf)) {
    Write-Host ('[zhongyi] ERROR: image not found: ' + $ImagePath) -ForegroundColor Red
    exit 1
}
$item = Get-Item -LiteralPath $ImagePath
if ($item.Length -gt 6MB) {
    Write-Host ('[zhongyi] ERROR: image is larger than 6MB, please compress it first.') -ForegroundColor Red
    exit 1
}
$ext = [System.IO.Path]::GetExtension($item.Name).ToLowerInvariant()
$mime = switch ($ext) {
    '.jpg'  { 'image/jpeg' }
    '.jpeg' { 'image/jpeg' }
    '.png'  { 'image/png' }
    '.webp' { 'image/webp' }
    '.gif'  { 'image/gif' }
    default { '' }
}
if (-not $mime) {
    Write-Host ('[zhongyi] ERROR: unsupported image type: ' + $ext) -ForegroundColor Red
    exit 1
}

$bytes = [System.IO.File]::ReadAllBytes($item.FullName)
$dataUrl = 'data:' + $mime + ';base64,' + [Convert]::ToBase64String($bytes)
$payload = @{ image_url = $dataUrl }
if ($Extra) { $payload.additional_info = $Extra }

$json = $payload | ConvertTo-Json -Depth 4 -Compress
$tmp = [System.IO.Path]::GetTempFileName()
$utf8 = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText($tmp, $json, $utf8)

try {
    Write-Host ('[zhongyi] Analyzing: ' + $item.FullName + ' (' + [Math]::Round($item.Length / 1KB, 1) + ' KB)')
    $raw = curl.exe -sS --max-time 300 -H 'Content-Type: application/json' --data-binary "@$tmp" ($ApiBase + '/api/v1/tongue/analyze')
    $text = ($raw -join '')
    try { $resp = $text | ConvertFrom-Json } catch { throw ('API returned non-JSON: ' + $text.Substring(0, [Math]::Min(300, $text.Length))) }
    if ($resp.detail) { throw $resp.detail }
    Write-Host ''
    Write-Host ('Tongue color:    ' + $resp.tongue_color)
    Write-Host ('Tongue shape:    ' + $resp.tongue_shape)
    Write-Host ('Coating color:   ' + $resp.coating_color)
    Write-Host ('Coating texture: ' + $resp.coating_texture)
    Write-Host ''
    Write-Host 'Analysis:'
    Write-Host $resp.analysis
    if ($resp.syndrome_hints -and $resp.syndrome_hints.Count -gt 0) {
        Write-Host ''
        Write-Host 'Syndrome hints:'
        foreach ($h in $resp.syndrome_hints) { Write-Host (' - ' + $h) }
    }
    exit 0
} catch {
    Write-Host ('[zhongyi] ERROR: ' + $_.Exception.Message) -ForegroundColor Red
    exit 1
} finally {
    Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
}

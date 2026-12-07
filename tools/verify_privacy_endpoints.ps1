# 验证临床隐私端点（部署后运行）
# 用法：powershell -File tools\verify_privacy_endpoints.ps1
#       powershell -File tools\verify_privacy_endpoints.ps1 -SkipDelete
param(
    [string]$BaseUrl = 'https://tend.ldityun.com',
    [string]$Phone = '19900000001',
    [string]$Password = 'Ldky2026iOS',
    [switch]$SkipDelete
)

$ErrorActionPreference = 'Stop'
$login = Invoke-RestMethod -Uri "$BaseUrl/api/v1/users/login" -Method Post -ContentType 'application/json' `
    -Body (@{ phone = $Phone; password = $Password } | ConvertTo-Json) -TimeoutSec 30
$token = $login.data.access_token
if (-not $token) { throw '登录失败，未拿到 token' }
$headers = @{ Authorization = "Bearer $token" }

function Probe([string]$name, [scriptblock]$action) {
    try {
        $result = & $action
        Write-Host "[PASS] $name -> $result"
        return $true
    } catch {
        $status = 0
        try { $status = [int]$_.Exception.Response.StatusCode } catch { }
        Write-Host "[FAIL] $name -> HTTP $status $($_.Exception.Message)"
        return $false
    }
}

$ok = $true
$ok = (Probe 'GET /clinical/privacy/export' {
    (Invoke-RestMethod -Uri "$BaseUrl/api/v1/clinical/privacy/export" -Headers $headers -TimeoutSec 30).Code
}) -and $ok

$ok = (Probe 'GET /clinical/privacy/retention/policy' {
    (Invoke-RestMethod -Uri "$BaseUrl/api/v1/clinical/privacy/retention/policy" -Headers $headers -TimeoutSec 30).Code
}) -and $ok

# 错误确认文本应返回 400
try {
    Invoke-RestMethod -Uri "$BaseUrl/api/v1/clinical/privacy/delete" -Method Post -Headers $headers `
        -ContentType 'application/json' -Body (@{ confirm_text = '删除' } | ConvertTo-Json) -TimeoutSec 30 | Out-Null
    Write-Host '[FAIL] 错误 confirm_text 未返回 400'
    $ok = $false
} catch {
    $status = 0
    try { $status = [int]$_.Exception.Response.StatusCode } catch { }
    if ($status -eq 400) { Write-Host '[PASS] 错误 confirm_text -> 400' }
    else { Write-Host "[FAIL] 错误 confirm_text -> HTTP $status"; $ok = $false }
}

if (-not $SkipDelete) {
    $ok = (Probe 'POST /clinical/privacy/delete（确认删除）' {
        (Invoke-RestMethod -Uri "$BaseUrl/api/v1/clinical/privacy/delete" -Method Post -Headers $headers `
            -ContentType 'application/json' -Body (@{ confirm_text = '确认删除' } | ConvertTo-Json) -TimeoutSec 60).Code
    }) -and $ok
}

if ($ok) { Write-Host 'PRIVACY_ENDPOINTS PASS' } else { Write-Host 'PRIVACY_ENDPOINTS FAIL'; exit 1 }

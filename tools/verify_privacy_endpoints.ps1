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

# PowerShell 5.1 默认按 ISO-8859-1 发送字符串 body，中文会变乱码；必须显式 UTF-8 字节
function PostJson([string]$uri, [hashtable]$payload, [int]$timeoutSec) {
    $json = $payload | ConvertTo-Json
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($json)
    return Invoke-RestMethod -Uri $uri -Method Post -Headers $headers `
        -ContentType 'application/json; charset=utf-8' -Body $bytes -TimeoutSec $timeoutSec
}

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
    PostJson "$BaseUrl/api/v1/clinical/privacy/delete" @{ confirm_text = '删除' } 30 | Out-Null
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
        (PostJson "$BaseUrl/api/v1/clinical/privacy/delete" @{ confirm_text = '确认删除' } 60).Code
    }) -and $ok
}

$ok = (Probe 'POST /clinical/privacy/account-delete-request' {
    (PostJson "$BaseUrl/api/v1/clinical/privacy/account-delete-request" @{ reason = 'verify script' } 30).Code
}) -and $ok

if ($ok) { Write-Host 'PRIVACY_ENDPOINTS PASS' } else { Write-Host 'PRIVACY_ENDPOINTS FAIL'; exit 1 }

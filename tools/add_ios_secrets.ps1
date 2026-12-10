# 把 iOS 发布所需的 4 个 Secret 逐个放进剪贴板，配合浏览器粘贴到 GitHub。
# 本脚本不会把私钥内容打印到屏幕，也不会写入仓库；只读你指定的 .p8 文件。
#
# 用法（PowerShell）：
#   .\tools\add_ios_secrets.ps1
# 然后按提示：打开浏览器页面 → Ctrl+V 粘贴 → 回车继续。

$ErrorActionPreference = 'Stop'
$keyPath = 'D:\weixinchat\xwechat_files\dgstonehuang_9c28\temp\RWTemp\2026-12\aba639b94ce5b4d0f57fb1a0f77426f0\AuthKey_4Y997WU92X.p8'
if (-not (Test-Path $keyPath)) {
    $keyPath = Read-Host '请输入 AuthKey_4Y997WU92X.p8 的完整路径'
}
if (-not (Test-Path $keyPath)) { throw "找不到密钥文件：$keyPath" }

$secrets = @(
    @{ Name = 'APPSTORE_KEY_ID'; Value = '4Y997WU92X'; Hint = 'API Key ID' },
    @{ Name = 'APPSTORE_ISSUER_ID'; Value = '9820db82-7263-475c-84fd-3727c9c91960'; Hint = 'Issuer ID' },
    @{ Name = 'APPSTORE_PRIVATE_KEY_B64'; Value = [Convert]::ToBase64String([IO.File]::ReadAllBytes($keyPath)); Hint = '.p8 的 base64' },
    @{ Name = 'APPLE_TEAM_ID'; Value = 'P56X82JB4U'; Hint = 'Team ID' }
)

$url = 'https://github.com/stonehuang43835-spec/zhongyi-ios/settings/secrets/actions/new'
Write-Host ''
Write-Host '打开页面（已登录 GitHub）：' -ForegroundColor Cyan
Write-Host "  $url"
Start-Process $url
Write-Host ''

foreach ($s in $secrets) {
    Set-Clipboard -Value $s.Value
    Write-Host "──── $($s.Name) ────" -ForegroundColor Yellow
    Write-Host "值已复制到剪贴板（$($s.Hint)）。"
    Write-Host '请在页面里：Name 填上面这个名称，Secret 处 Ctrl+V，点 Add secret。'
    Read-Host '加好后按回车继续'
    Write-Host ''
}

Write-Host '4 个 Secret 都加完后，回到对话告诉我，我会打 tag 触发 TestFlight 上传。' -ForegroundColor Green

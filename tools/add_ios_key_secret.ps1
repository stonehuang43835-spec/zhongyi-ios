# 把 App Store Connect API Key（.p8）的 base64 放进剪贴板，用于修复 APPSTORE_PRIVATE_KEY_B64。
$ErrorActionPreference = 'Stop'
$key = 'D:\weixinchat\xwechat_files\dgstonehuang_9c28\temp\RWTemp\2026-12\aba639b94ce5b4d0f57fb1a0f77426f0\AuthKey_4Y997WU92X.p8'
if (-not (Test-Path $key)) { $key = Read-Host '请输入 AuthKey_4Y997WU92X.p8 的完整路径' }
if (-not (Test-Path $key)) { throw "找不到密钥文件：$key" }
$raw = [IO.File]::ReadAllBytes((Resolve-Path $key))
$head = [Text.Encoding]::ASCII.GetString($raw, 0, [Math]::Min(40, $raw.Length))
$b64 = [Convert]::ToBase64String($raw)
Set-Clipboard -Value $b64
Write-Host "密钥文件：$key"
Write-Host "字节数：$($raw.Length)  base64 长度：$($b64.Length)"
Write-Host "文件头（应为 -----BEGIN PRIVATE KEY-----）：$head"
Write-Host "已复制到剪贴板。到 GitHub → Settings → Secrets → 编辑 APPSTORE_PRIVATE_KEY_B64，清空后 Ctrl+V 粘贴并 Save。" -ForegroundColor Green
Start-Process 'https://github.com/stonehuang43835-spec/zhongyi-ios/settings/secrets/actions'

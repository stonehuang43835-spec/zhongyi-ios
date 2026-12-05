# 把分发证书 p12 的 base64 放进剪贴板，用于 GitHub Secret：APPSTORE_DIST_P12_B64
$ErrorActionPreference = 'Stop'
$p12 = Join-Path $PSScriptRoot '..\_scratch\ci_dist.p12'
if (-not (Test-Path $p12)) { throw "找不到 $p12（请先生成分发证书 p12）" }
$b64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes((Resolve-Path $p12)))
Set-Clipboard -Value $b64
Write-Host "已复制 p12 base64（长度 $($b64.Length)）到剪贴板。" -ForegroundColor Green
Write-Host "打开：https://github.com/stonehuang43835-spec/zhongyi-ios/settings/secrets/actions/new"
Write-Host "Name 填 APPSTORE_DIST_P12_B64，Secret 处 Ctrl+V，然后 Add secret。"
Start-Process 'https://github.com/stonehuang43835-spec/zhongyi-ios/settings/secrets/actions/new'

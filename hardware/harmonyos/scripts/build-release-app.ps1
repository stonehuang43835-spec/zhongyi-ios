param(
    [string]$ProjectRoot = "D:\DSH\zhongyi\hardware\harmonyos\LingdongKangyang",
    [string]$ReleaseKeys = "D:\DSH\zhongyi\hardware\harmonyos\release-keys",
    [string]$Output = "D:\DSH\zhongyi\hardware\harmonyos\lingdong-kangyang-harmonyos-release.app"
)

$ErrorActionPreference = 'Stop'
$DevEco = 'C:\Program Files\Huawei\DevEco Studio'
$SignTool = Join-Path $DevEco 'sdk\default\openharmony\toolchains\lib\hap-sign-tool.jar'
$Java = Join-Path $DevEco 'jbr\bin\java.exe'
$env:DEVECO_SDK_HOME = Join-Path $DevEco 'sdk'
$env:HOS_SDK_HOME = $env:DEVECO_SDK_HOME
$env:JAVA_HOME = Join-Path $DevEco 'jbr'
$env:Path = "$env:JAVA_HOME\bin;$env:Path"

$Hvigor = Join-Path $DevEco 'tools\hvigor\bin\hvigorw.bat'
$KeyStore = Join-Path $ReleaseKeys 'lingdong-release.p12'
$Cert = Join-Path $ReleaseKeys 'lingdong-release.cer'
$Profile = Join-Path $ReleaseKeys 'lingdong-release-profile.p7b'
$StorePass = 'LingdongReleaseKey2026ForAppGallery'
$KeyAlias = 'releaseKey'

Write-Host '1/5 构建 unsigned HAP / APP ...'
Push-Location $ProjectRoot
try {
    & $Hvigor --mode module -p product=default -p module=entry@default assembleHap --no-daemon
    if ($LASTEXITCODE -ne 0) { throw 'assembleHap failed' }
    & $Hvigor --mode project -p product=default assembleApp --no-daemon
    if ($LASTEXITCODE -ne 0) { throw 'assembleApp failed' }
} finally {
    Pop-Location
}

$UnsignedHap = Join-Path $ProjectRoot 'entry\build\default\outputs\default\entry-default-unsigned.hap'
$UnsignedApp = Get-ChildItem (Join-Path $ProjectRoot 'build\outputs\default') -Filter '*unsigned.app' |
    Sort-Object LastWriteTime -Descending | Select-Object -First 1
if (-not (Test-Path $UnsignedHap)) { throw "unsigned HAP not found: $UnsignedHap" }
if (-not $UnsignedApp) { throw 'unsigned APP not found' }

Write-Host '2/5 使用发布证书签名 HAP ...'
$SignedHap = Join-Path $ReleaseKeys 'entry-default-release.hap'
& $Java -jar $SignTool sign-app -mode localSign -keyAlias $KeyAlias -keyPwd $StorePass `
    -appCertFile $Cert -profileFile $Profile -inFile $UnsignedHap -signAlg SHA256withECDSA `
    -keystoreFile $KeyStore -keystorePwd $StorePass -outFile $SignedHap -compatibleVersion 24 -signCode 1
if ($LASTEXITCODE -ne 0) { throw 'sign HAP failed' }

Write-Host '3/5 用发布 HAP 替换 unsigned APP 内 HAP ...'
$AppWithHap = Join-Path $ReleaseKeys 'app-with-release-hap.app'
Add-Type -AssemblyName System.IO.Compression.FileSystem
if (Test-Path $AppWithHap) { Remove-Item $AppWithHap -Force }
$zip = [System.IO.Compression.ZipFile]::OpenRead($UnsignedApp.FullName)
try {
    $out = [System.IO.Compression.ZipFile]::Open($AppWithHap, [System.IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($entry in $zip.Entries) {
            $target = $out.CreateEntry($entry.FullName)
            $input = $entry.Open()
            try {
                if ($entry.FullName.EndsWith('.hap')) {
                    $bytes = [System.IO.File]::ReadAllBytes($SignedHap)
                    $targetStream = $target.Open()
                    try { $targetStream.Write($bytes, 0, $bytes.Length) } finally { $targetStream.Dispose() }
                } else {
                    $targetStream = $target.Open()
                    try { $input.CopyTo($targetStream) } finally { $targetStream.Dispose() }
                }
            } finally { $input.Dispose() }
        }
    } finally { $out.Dispose() }
} finally { $zip.Dispose() }

Write-Host '4/5 签名 APP 包 ...'
& $Java -jar $SignTool sign-app -mode localSign -keyAlias $KeyAlias -keyPwd $StorePass `
    -appCertFile $Cert -profileFile $Profile -inFile $AppWithHap -signAlg SHA256withECDSA `
    -keystoreFile $KeyStore -keystorePwd $StorePass -outFile $Output -inForm zip
if ($LASTEXITCODE -ne 0) { throw 'sign APP failed' }

Write-Host '5/5 校验 APP ...'
& $Java -jar $SignTool verify-app -inFile $Output -outCertChain (Join-Path $ReleaseKeys 'verify-release.cer') `
    -outProfile (Join-Path $ReleaseKeys 'verify-release.p7b') -inForm zip
if ($LASTEXITCODE -ne 0) { throw 'verify APP failed' }

$hash = (Get-FileHash $Output -Algorithm SHA256).Hash
Write-Host "RELEASE_APP=$Output"
Write-Host "SHA256=$hash"

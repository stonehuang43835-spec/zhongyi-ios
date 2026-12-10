$dir='D:\DSH\zhongyi\_scratch\tongue_ds'
$url=(Get-Content 'D:\DSH\zhongyi\_dryad_url.txt' -Raw).Trim()
$out=Join-Path $dir 'TMC-Tongue.zip'
$target=2343406842
$log=Join-Path $dir 'dryad_single.log'
Add-Content $log ((Get-Date -Format 'HH:mm:ss') + " start")
for($i=0;$i -lt 500;$i++){
  $sz=(Get-Item $out -ErrorAction SilentlyContinue).Length
  if($sz -ge $target){ Add-Content $log ((Get-Date -Format 'HH:mm:ss') + " complete size=$sz"); break }
  Add-Content $log ((Get-Date -Format 'HH:mm:ss') + " attempt=$i size=$sz")
  & curl.exe -sSL -C - --retry 5 --retry-all-errors --retry-delay 3 --max-time 1800 -o $out $url 2>&1 | Out-Null
  Start-Sleep -Seconds 3
}
Add-Content $log ((Get-Date -Format 'HH:mm:ss') + " final=" + (Get-Item $out -ErrorAction SilentlyContinue).Length)
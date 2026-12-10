$dir='D:\DSH\zhongyi\_scratch\tongue_retry'
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$out=Join-Path $dir 'TongueBench.zip'
$target=670255944
$ip='188.185.40.132'
$log=Join-Path $dir 'tonguebench_download.log'
for($i=0;$i -lt 400;$i++){
  $sz=(Get-Item $out -ErrorAction SilentlyContinue).Length
  if($sz -ge $target){ Add-Content $log ((Get-Date -Format 'HH:mm:ss') + " complete size=$sz"); break }
  Add-Content $log ((Get-Date -Format 'HH:mm:ss') + " attempt=$i size=$sz")
  curl.exe -sSL -C - --retry 5 --retry-all-errors --retry-delay 3 --max-time 1800 --resolve "zenodo.org:443:$ip" -o $out 'https://zenodo.org/api/records/20701289/files/TongueBench%20Dataset.zip/content' 2>&1 | Out-Null
  Start-Sleep -Seconds 5
}
Add-Content $log ((Get-Date -Format 'HH:mm:ss') + " final=" + (Get-Item $out -ErrorAction SilentlyContinue).Length)
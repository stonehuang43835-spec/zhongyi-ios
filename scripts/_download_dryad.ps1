$dir='D:\DSH\zhongyi\_scratch\tongue_ds'
$url=(Get-Content 'D:\DSH\zhongyi\_dryad_url.txt' -Raw).Trim()
$out=Join-Path $dir 'TMC-Tongue.zip'
$total=2343406842
$parts=8
$base=[int64][math]::Floor($total/$parts)
$log=Join-Path $dir 'dryad_download.log'
Add-Content $log ((Get-Date -Format 'HH:mm:ss') + " start parts=$parts")
$jobs=@()
for($i=0;$i -lt $parts;$i++){
  $s=[int64]($i*$base); $e=if($i -eq $parts-1){$total-1}else{[int64](($i+1)*$base-1)}
  $needed=$e-$s+1
  $o="$out.part$i"
  $jobs += Start-Job -ScriptBlock {
    param($url,$s,$e,$o,$needed,$log,$idx)
    for($k=0;$k -lt 200;$k++){
      $sz=(Get-Item $o -ErrorAction SilentlyContinue).Length
      if($sz -eq $needed){ Add-Content $log ((Get-Date -Format 'HH:mm:ss') + " part$idx done"); return }
      Remove-Item $o -Force -ErrorAction SilentlyContinue
      & curl.exe -sSL --retry 5 --retry-all-errors --retry-delay 2 --max-time 2400 -r "$s-$e" -o $o $url 2>&1 | Out-Null
      Start-Sleep -Seconds 3
    }
    Add-Content $log ((Get-Date -Format 'HH:mm:ss') + " part$idx FAILED")
  } -ArgumentList $url,$s,$e,$o,$needed,$log,$i
}
$jobs | Wait-Job | Out-Null
$jobs | Remove-Job
$len=0
for($i=0;$i -lt $parts;$i++){ if(Test-Path "$out.part$i"){ $len += (Get-Item "$out.part$i").Length } }
Add-Content $log ((Get-Date -Format 'HH:mm:ss') + " parts_total=$len expected=$total")
if($len -eq $total){
  $fs=[System.IO.File]::Create($out)
  for($i=0;$i -lt $parts;$i++){ $b=[System.IO.File]::ReadAllBytes("$out.part$i"); $fs.Write($b,0,$b.Length); Remove-Item "$out.part$i" -Force }
  $fs.Close()
  Add-Content $log ((Get-Date -Format 'HH:mm:ss') + " merged size=" + (Get-Item $out).Length)
}else{ Add-Content $log 'INCOMPLETE' }
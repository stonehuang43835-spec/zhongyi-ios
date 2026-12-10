param([string]$Url,[string]$Out,[int]$Parts=8)
$total = 0
for($i=0;$i -lt 5;$i++){
  $h = & curl.exe -sSIL --max-time 60 $Url 2>&1
  $len = ($h | Select-String -Pattern '^Content-Length:' | Select-Object -Last 1).ToString()
  if($len -match '(\d+)'){ $total=[int64]$Matches[1]; break }
  Start-Sleep -Seconds 2
}
if($total -le 0){ Write-Output "FAIL: no content-length for $Url"; exit 1 }
Write-Output "total=$total parts=$Parts"
$base=[int64][math]::Floor($total/$Parts)
$dir = Split-Path $Out -Parent
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$jobs=@()
for($i=0;$i -lt $Parts;$i++){
  $s=[int64]($i*$base); $e=if($i -eq $Parts-1){$total-1}else{[int64](($i+1)*$base-1)}
  $part = "$Out.part$i"
  $script = 'param($u,$s,$e,$o) & curl.exe -sSL --retry 20 --retry-delay 2 --max-time 1800 -r "$s-$e" -o $o $u'
  $jobs += Start-Job -ScriptBlock ([scriptblock]::Create($script)) -ArgumentList $Url,$s,$e,$part
}
$jobs | Wait-Job | Out-Null
$jobs | Remove-Job
$len=0
for($i=0;$i -lt $Parts;$i++){ if(Test-Path "$Out.part$i"){ $len += (Get-Item "$Out.part$i").Length } }
Write-Output "parts_total=$len expected=$total"
if($len -ne $total){ Write-Output 'INCOMPLETE'; exit 2 }
$fs=[System.IO.File]::Create($Out)
for($i=0;$i -lt $Parts;$i++){ $b=[System.IO.File]::ReadAllBytes("$Out.part$i"); $fs.Write($b,0,$b.Length); Remove-Item "$Out.part$i" -Force }
$fs.Close()
Write-Output "DONE $Out size=$((Get-Item $Out).Length)"
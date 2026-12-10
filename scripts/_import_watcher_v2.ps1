$base='D:\DSH\zhongyi\_scratch\tongue_retry'
$log=Join-Path $base 'import_watcher.log'
$tb=Join-Path $base 'TongueBench.zip'
$dry='D:\DSH\zhongyi\_scratch\tongue_ds\TMC-Tongue.zip'
$tb_target=670255944
$dry_target=2343406842
function Log($m){ Add-Content $log ((Get-Date -Format 'HH:mm:ss') + " " + $m) }
Log "watcher v2 start"
for($round=0;$round -lt 600;$round++){
  $tbSz=(Get-Item $tb -ErrorAction SilentlyContinue).Length
  $drySz=(Get-Item $dry -ErrorAction SilentlyContinue).Length
  Log "poll tb=$tbSz dry=$drySz"
  if($tbSz -ge $tb_target -and -not (Test-Path (Join-Path $base 'tb_imported.txt'))){
    $zipOk = & python -c "import zipfile; z=zipfile.ZipFile(r'$tb'); print('OK' if z.testzip() is None else 'BAD')" 2>&1
    Log "tb zip check: $zipOk"
    if($zipOk -match 'OK'){
      & docker cp $tb zhongyi-backend:/tmp/TongueBench.zip 2>&1 | Out-Null
      $r = & docker exec -w /app -e PYTHONPATH=/app zhongyi-backend /app/.venv/bin/python /app/scripts/import_tongue_datasets.py --source local --dataset tonguebench --zip /tmp/TongueBench.zip --cache-dir /tmp/tongue_ds_cache --output-dir /app/uploads/tongue_datasets 2>&1
      Log ("tb import: " + (($r | Select-Object -Last 4) -join ' | '))
      Set-Content (Join-Path $base 'tb_imported.txt') 'done'
    }
  }
  if($drySz -ge $dry_target -and -not (Test-Path (Join-Path $base 'dry_imported.txt'))){
    $zipOk = & python -c "import zipfile; z=zipfile.ZipFile(r'$dry'); print('OK' if z.testzip() is None else 'BAD')" 2>&1
    Log "dry zip check: $zipOk"
    if($zipOk -match 'OK'){
      & docker cp $dry zhongyi-backend:/tmp/TMC-Tongue.zip 2>&1 | Out-Null
      $r = & docker exec -w /app -e PYTHONPATH=/app zhongyi-backend /app/.venv/bin/python /app/scripts/import_tongue_datasets.py --source local --dataset tmc-tongue --zip /tmp/TMC-Tongue.zip --cache-dir /tmp/tongue_ds_cache --output-dir /app/uploads/tongue_datasets 2>&1
      Log ("dry import: " + (($r | Select-Object -Last 4) -join ' | '))
      Set-Content (Join-Path $base 'dry_imported.txt') 'done'
    }
  }
  if((Test-Path (Join-Path $base 'tb_imported.txt')) -and (Test-Path (Join-Path $base 'dry_imported.txt'))){
    Log "both imported; running evaluation"
    $ev = & docker exec -w /app -e PYTHONPATH=/app zhongyi-backend /app/.venv/bin/python /app/scripts/evaluate_tongue_models.py 2>&1
    Log ("eval: " + (($ev | Select-Object -Last 2) -join ' | '))
    & docker cp zhongyi-backend:/app/app/src/agent/tongue_models/benchmark.json D:\DSH\zhongyi\zhongyi-agentic\backend\app\src\agent\tongue_models\benchmark.json 2>&1 | Out-Null
    & powershell -NoProfile -ExecutionPolicy Bypass -File D:\DSH\zhongyi\scripts\data-inventory.ps1 2>&1 | Out-Null
    & powershell -NoProfile -ExecutionPolicy Bypass -File D:\DSH\zhongyi\scripts\tongue-datasets-verify.ps1 2>&1 | Out-Null
    Log "post-download refresh done"
    Set-Content (Join-Path $base 'ALL_DONE.txt') 'done'
    break
  }
  Start-Sleep -Seconds 300
}
Log "watcher v2 end"
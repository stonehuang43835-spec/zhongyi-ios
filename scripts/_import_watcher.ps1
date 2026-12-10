$log='D:\DSH\zhongyi\_scratch\tongue_retry\import_watcher.log'
$tb='D:\DSH\zhongyi\_scratch\tongue_retry\TongueBench.zip'
$dry='D:\DSH\zhongyi\_scratch\tongue_ds\TMC-Tongue.zip'
$tb_target=670255944
$dry_target=2343406842
New-Item -ItemType Directory -Force -Path 'D:\DSH\zhongyi\_scratch\tongue_retry' | Out-Null
Add-Content $log ((Get-Date -Format 'HH:mm:ss') + " watcher start")
for($round=0;$round -lt 400;$round++){
  if((Test-Path 'D:\DSH\zhongyi\_scratch\tongue_retry\IMPORT_DONE.txt')){ Add-Content $log ((Get-Date -Format 'HH:mm:ss') + " marker exists, exit"); break }
  $tbSz=(Get-Item $tb -ErrorAction SilentlyContinue).Length
  $drySz=(Get-Item $dry -ErrorAction SilentlyContinue).Length
  Add-Content $log ((Get-Date -Format 'HH:mm:ss') + " poll tb=$tbSz dry=$drySz")
  if($tbSz -ge $tb_target -and -not (Test-Path 'D:\DSH\zhongyi\_scratch\tongue_retry\tb_imported.txt')){
    $zipOk = & python -c "import zipfile,sys; z=zipfile.ZipFile(r'$tb'); print('OK' if z.testzip() is None else 'BAD')" 2>&1
    Add-Content $log ((Get-Date -Format 'HH:mm:ss') + " tb zip check: $zipOk")
    if($zipOk -match 'OK'){
      & docker cp $tb zhongyi-backend:/tmp/TongueBench.zip 2>&1 | Out-Null
      $r = & docker exec -w /app -e PYTHONPATH=/app zhongyi-backend /app/.venv/bin/python /app/scripts/import_tongue_datasets.py --source local --dataset tonguebench --zip /tmp/TongueBench.zip --cache-dir /tmp/tongue_ds_cache --output-dir /app/uploads/tongue_datasets 2>&1
      Add-Content $log ((Get-Date -Format 'HH:mm:ss') + " tb import: " + (($r | Select-Object -Last 3) -join ' | '))
      Set-Content 'D:\DSH\zhongyi\_scratch\tongue_retry\tb_imported.txt' 'done'
    }
  }
  if($drySz -ge $dry_target -and -not (Test-Path 'D:\DSH\zhongyi\_scratch\tongue_retry\dry_imported.txt')){
    $zipOk = & python -c "import zipfile,sys; z=zipfile.ZipFile(r'$dry'); print('OK' if z.testzip() is None else 'BAD')" 2>&1
    Add-Content $log ((Get-Date -Format 'HH:mm:ss') + " dry zip check: $zipOk")
    if($zipOk -match 'OK'){
      & docker cp $dry zhongyi-backend:/tmp/TMC-Tongue.zip 2>&1 | Out-Null
      $r = & docker exec -w /app -e PYTHONPATH=/app zhongyi-backend /app/.venv/bin/python /app/scripts/import_tongue_datasets.py --source local --dataset tmc-tongue --zip /tmp/TMC-Tongue.zip --cache-dir /tmp/tongue_ds_cache --output-dir /app/uploads/tongue_datasets 2>&1
      Add-Content $log ((Get-Date -Format 'HH:mm:ss') + " dry import: " + (($r | Select-Object -Last 3) -join ' | '))
      Set-Content 'D:\DSH\zhongyi\_scratch\tongue_retry\dry_imported.txt' 'done'
    }
  }
  if((Test-Path 'D:\DSH\zhongyi\_scratch\tongue_retry\tb_imported.txt') -and (Test-Path 'D:\DSH\zhongyi\_scratch\tongue_retry\dry_imported.txt')){ Add-Content $log ((Get-Date -Format 'HH:mm:ss') + " both imported"); break }
  Start-Sleep -Seconds 300
}
Add-Content $log ((Get-Date -Format 'HH:mm:ss') + " watcher end")
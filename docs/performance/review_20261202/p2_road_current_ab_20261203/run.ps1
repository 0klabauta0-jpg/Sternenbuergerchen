$ErrorActionPreference='Stop'
$repo='C:\dev\SternenBuergerchen-worktrees\review-p2-terrain-20261203'
$prep=Join-Path $env:TEMP 'sb_p2_road_current_ab_preparation_20261203'
$manifest=Get-Content -Raw (Join-Path $prep 'manifest.json') | ConvertFrom-Json
Set-Location $repo
if ((git rev-parse HEAD).Trim() -ne $manifest.candidate) { throw 'unexpected candidate head' }
$paths=@('scripts/terrain/frontier_road_deck.gd','scripts/terrain/terrain_map_3d_view.gd')
$exe=(Get-Command godot_console).Source
$all=@()
try {
 foreach($i in 0..5) {
  $mode=$manifest.order[$i]
  $foreign=@(Get-Process godot* -ErrorAction SilentlyContinue)
  if ($foreign.Count -ne 0) { throw "foreign Godot present before sample $($i+1); no process stopped" }
  foreach($p in $paths) {
   $source=Join-Path $prep "$mode/$p"
   $expected=$manifest.files.$mode.$p
   if ((Get-FileHash -Algorithm SHA256 $source).Hash.ToLowerInvariant() -ne $expected) { throw 'bad source pin' }
   [System.IO.File]::WriteAllBytes((Join-Path $repo $p),[System.IO.File]::ReadAllBytes($source))
   if ((Get-FileHash -Algorithm SHA256 (Join-Path $repo $p)).Hash.ToLowerInvariant() -ne $expected) { throw 'bad working source' }
  }
  foreach($entry in $manifest.shared_inputs.PSObject.Properties) {
   if ((Get-FileHash -Algorithm SHA256 (Join-Path $repo $entry.Name)).Hash.ToLowerInvariant() -ne $entry.Value) { throw 'bad shared input' }
  }
  $env:APPDATA=Join-Path $env:TEMP ("sb_p2_road_current_ab_{0}_{1}_20261203" -f ($i+1),$mode)
  if (Test-Path $env:APPDATA) { throw 'sample profile already exists' }
  $env:SB_REVIEW2_USER_DIR=Join-Path $env:APPDATA 'Godot\app_userdata\Sternenbuergerchen'
  $env:SB_GELAENDE_LANDSCHAFT='1'
  New-Item -ItemType Directory -Force -Path $env:SB_REVIEW2_USER_DIR | Out-Null
  $stdout=Join-Path $env:APPDATA 'stdout.log'; $stderr=Join-Path $env:APPDATA 'stderr.log'
  $p=Start-Process -FilePath $exe -ArgumentList @('--headless','--path',$repo,'--script','res://scripts/tests/review_p2_arrival_measure.gd','--','--modus=ankunft','--wdh=1') -WindowStyle Hidden -PassThru -RedirectStandardOutput $stdout -RedirectStandardError $stderr
  $observations=@(); $seenForeign=$false
  do {
   Start-Sleep -Seconds 2
   $snapshot=@(Get-CimInstance Win32_Process -Filter "Name LIKE 'Godot%'" | Select-Object ProcessId,ParentProcessId,Name)
   $valid=@($p.Id); $changed=$true
   while($changed) { $changed=$false; foreach($item in $snapshot) { if($valid -contains [int]$item.ParentProcessId -and $valid -notcontains [int]$item.ProcessId) { $valid += [int]$item.ProcessId; $changed=$true } } }
   foreach($item in $snapshot) { if($valid -notcontains [int]$item.ProcessId) { $seenForeign=$true } }
   $observations += @{time=(Get-Date).ToUniversalTime().ToString('o'); processes=$snapshot; own=$valid}
   $p.Refresh()
  } while (-not $p.HasExited)
  $p.WaitForExit(); $exit=$p.ExitCode
  $row=@{index=$i+1; mode=$mode; exit=$exit; pid=$p.Id; foreign=$seenForeign; observations=$observations; stdout=$stdout; stderr=$stderr}
  $all += $row
  $all | ConvertTo-Json -Depth 8 | Set-Content -Encoding utf8 (Join-Path $prep 'measurements.json')
  Write-Output "sample=$($i+1) mode=$mode exit=$exit foreign=$seenForeign"
  if ($exit -ne 0 -or $seenForeign) { throw 'failed or contaminated sample; stopping series after own process ended' }
 }
} finally {
 foreach($p in $paths) { [System.IO.File]::WriteAllBytes((Join-Path $repo $p),[System.IO.File]::ReadAllBytes((Join-Path $prep "B/$p"))) }
}

$ErrorActionPreference = 'Stop'
$testDir = Join-Path $env:TEMP ("sb_task222_wrapper_" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $testDir | Out-Null
$fake = Join-Path $testDir 'fake_godot.cmd'
$wrapper = Join-Path $PSScriptRoot 'run_task_222_performance_gate.ps1'
function Invoke-Case([string[]]$Lines) {
    $scriptText = "@echo off`r`n" + (($Lines | ForEach-Object { "echo $_" }) -join "`r`n") + "`r`nexit /b 0`r`n"
    [System.IO.File]::WriteAllText($fake, $scriptText, [System.Text.Encoding]::ASCII)
    $output = & powershell -NoProfile -File $wrapper -GodotExecutable $fake 2>&1
    return @{ code = $LASTEXITCODE; output = ($output -join "`n") }
}
$good = Invoke-Case @('=== RESULTS: 3 passed, 0 failed ===', 'ALL TESTS PASSED')
if ($good.code -ne 0) { throw 'valid success was rejected' }
foreach ($errorLine in @('ERROR: sample engine failure', 'SCRIPT ERROR: sample script failure', 'WARNING: ObjectDB instances leaked at exit')) {
    $result = Invoke-Case @($errorLine, '=== RESULTS: 3 passed, 0 failed ===', 'ALL TESTS PASSED')
    if ($result.code -eq 0) { throw "wrapper ignored: $errorLine" }
}
$missing = Invoke-Case @('process exited without verifier result')
if ($missing.code -eq 0) { throw 'wrapper accepted missing success marker' }
$empty = Invoke-Case @('=== RESULTS: 0 passed, 0 failed ===', 'ALL TESTS PASSED')
if ($empty.code -eq 0) { throw 'wrapper accepted zero assertions' }
[System.IO.File]::WriteAllText($fake, "@echo off`r`necho ERROR: stderr engine failure 1>&2`r`necho === RESULTS: 3 passed, 0 failed ===`r`necho ALL TESTS PASSED`r`nexit /b 0`r`n", [System.Text.Encoding]::ASCII)
$ErrorActionPreference = 'Continue'
$stderrResult = & powershell -NoProfile -File $wrapper -GodotExecutable $fake 2>&1
$ErrorActionPreference = 'Stop'
if ($LASTEXITCODE -eq 0 -or ($stderrResult -join "`n") -notmatch 'engine_errors=1') { throw 'stderr engine error was not classified' }
Write-Output 'TASK_222_WRAPPER_TEST PASS'
Write-Output "Test files: $testDir"

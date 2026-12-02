$ErrorActionPreference = 'Stop'
$Root = Join-Path $env:TEMP ("sb_preset_test_" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force -Path $Root | Out-Null
$generator = Join-Path $PSScriptRoot '..\tools\generate_windows_export_preset.ps1'
$target = Join-Path $Root 'export_presets.cfg'
try {
    if (-not (Test-Path -LiteralPath $generator -PathType Leaf)) { throw 'preset generator is missing' }
    & $generator -TargetPath $target
    if (-not (Test-Path -LiteralPath $target -PathType Leaf)) { throw 'preset was not created' }
    $text = Get-Content -Raw -LiteralPath $target
    if ($text -notmatch 'name="Windows Desktop"' -or $text -notmatch 'platform="Windows Desktop"' -or $text -notmatch 'binary_format/architecture="x86_64"') { throw 'required preset settings missing' }
    $original = [System.IO.File]::ReadAllBytes($target)
    $rejected = $false
    try { & $generator -TargetPath $target } catch { $rejected = $true }
    if (-not $rejected) { throw 'existing preset was not protected' }
    if (-not [Linq.Enumerable]::SequenceEqual([byte[]]$original, [byte[]][System.IO.File]::ReadAllBytes($target))) { throw 'existing preset was modified' }
    Write-Output 'WINDOWS_PRESET_GENERATOR PASS'
} finally { Write-Output "Test files: $Root" }

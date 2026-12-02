param([string]$TargetPath = '')
$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($TargetPath)) {
    $TargetPath = Join-Path (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path 'export_presets.cfg'
}
$template = Join-Path $PSScriptRoot 'windows_export_preset.template.cfg'
$bytes = [System.IO.File]::ReadAllBytes($template)
$absoluteTarget = [System.IO.Path]::GetFullPath($TargetPath)
$stream = [System.IO.File]::Open($absoluteTarget, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None)
try { $stream.Write($bytes, 0, $bytes.Length); $stream.Flush() } finally { $stream.Dispose() }
Write-Output "Windows export preset created: $absoluteTarget"

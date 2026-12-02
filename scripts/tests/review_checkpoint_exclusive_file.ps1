param([string]$Target, [string]$Ready, [string]$Release)
$ErrorActionPreference = 'Stop'
$stream = [System.IO.File]::Open($Target, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::Read)
try {
    [System.IO.File]::WriteAllText($Ready, 'ready')
    $deadline = [DateTime]::UtcNow.AddSeconds(30)
    while (-not [System.IO.File]::Exists($Release) -and [DateTime]::UtcNow -lt $deadline) { Start-Sleep -Milliseconds 50 }
    if (-not [System.IO.File]::Exists($Release)) { exit 2 }
} finally { $stream.Dispose() }

param(
	[string]$GodotExecutable = "godot_console.exe",
	[string]$VerifierScript = "scripts/tests/task_222_performance_regression_gate_and_manual_profile_checklist.gd"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
$godotCommand = Get-Command $GodotExecutable -ErrorAction SilentlyContinue
if ($null -eq $godotCommand) {
	Write-Error "Godot executable '$GodotExecutable' was not found in PATH."
	exit 1
}

$previousErrorPreference = $ErrorActionPreference
try {
	# PowerShell 5 treats native stderr as NativeCommandError; do not abort before
	# collecting and classifying the complete verifier output.
	$ErrorActionPreference = 'Continue'
	$rawOutput = & $godotCommand.Source --headless --path $projectRoot --script $VerifierScript 2>&1
	$exitCode = $LASTEXITCODE
} finally {
	$ErrorActionPreference = $previousErrorPreference
}
$lines = @($rawOutput | ForEach-Object { $_.ToString() })
$lines | ForEach-Object { Write-Output $_ }

$blockedPatterns = @(
	"ObjectDB instances leaked",
	"RID allocations.*leaked",
	"Resources still in use at exit",
	"Resource.*still in use at exit",
	"Leaked instance"
)

$blockedHits = New-Object System.Collections.Generic.List[string]
foreach ($line in $lines) {
	if ($line -match "^PASS: Warning gate blocks") {
		continue
	}
	foreach ($pattern in $blockedPatterns) {
		if ($line -match $pattern) {
			$blockedHits.Add($line)
			break
		}
	}
}

$failLines = @($lines | Where-Object { $_ -match "(^|\s)FAIL(:|$)" })
$engineErrors = @($lines | Where-Object { $_ -match '^\s*(SCRIPT ERROR|ERROR):' })
$hasResults = @($lines | Where-Object { $_ -match '^=== RESULTS: [1-9]\d* passed, 0 failed ===$' }).Count -gt 0
$hasSuccessMarker = @($lines | Where-Object { $_ -eq 'ALL TESTS PASSED' }).Count -gt 0
Write-Output "TASK_222 process_exit=$exitCode assertion_failures=$($failLines.Count) engine_errors=$($engineErrors.Count) leak_warnings=$($blockedHits.Count) success_marker=$hasSuccessMarker results=$hasResults"
if ($exitCode -ne 0 -or $blockedHits.Count -gt 0 -or $failLines.Count -gt 0 -or $engineErrors.Count -gt 0 -or -not $hasResults -or -not $hasSuccessMarker) {
	if ($blockedHits.Count -gt 0) {
		Write-Output "TASK_222 performance gate blocked leak warnings:"
		$blockedHits | Select-Object -Unique | ForEach-Object { Write-Output $_ }
	}
	if ($exitCode -ne 0) {
		Write-Output "TASK_222 verifier exited with code $exitCode."
	}
	if ($engineErrors.Count -gt 0) { Write-Output "TASK_222 engine errors:"; $engineErrors | Select-Object -Unique | ForEach-Object { Write-Output $_ } }
	if (-not $hasResults -or -not $hasSuccessMarker) { Write-Output "TASK_222 verifier success result missing." }
	exit 1
}

Write-Output "TASK_222 performance gate passed without blocked RID/ObjectDB leak patterns."
exit 0

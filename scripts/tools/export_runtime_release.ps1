param(
	[string]$Preset = "",
	[string]$ContractPath = "",
	[switch]$SkipExport,
	[switch]$KeepPatchedPreset
)

$ErrorActionPreference = "Stop"

function Resolve-RepoRoot {
	$scriptDirectory = Split-Path -Parent $PSCommandPath
	return (Resolve-Path (Join-Path $scriptDirectory "..\..")).Path
}

function Read-JsonFile {
	param([string]$Path)
	if (-not (Test-Path -LiteralPath $Path)) {
		throw "Missing JSON file: $Path"
	}
	return Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json
}

function Resolve-FullPathFromRoot {
	param([string]$Root, [string]$PathValue)
	if ([System.IO.Path]::IsPathRooted($PathValue)) {
		return [System.IO.Path]::GetFullPath($PathValue)
	}
	return [System.IO.Path]::GetFullPath((Join-Path $Root $PathValue))
}

function Set-OrReplaceLine {
	param(
		[string]$Content,
		[string]$Key,
		[string]$Value
	)
	$escapedKey = [regex]::Escape($Key)
	$line = "$Key=`"$Value`""
	if ($Content -match "(?m)^$escapedKey=") {
		return [regex]::Replace($Content, "(?m)^$escapedKey=.*$", [System.Text.RegularExpressions.MatchEvaluator]{ param($match) $line })
	}
	return $Content.TrimEnd() + [Environment]::NewLine + $line + [Environment]::NewLine
}

function Get-GitValue {
	param(
		[string]$RepoRoot,
		[string[]]$Arguments
	)
	$previousLocation = Get-Location
	try {
		Set-Location $RepoRoot
		$value = [string](& git @Arguments 2>$null)
		if ($null -eq $value) { return "" }
		return $value.Trim()
	} finally {
		Set-Location $previousLocation
	}
}

function Test-GitTrackedWorktreeClean {
	param([string]$RepoRoot)
	$previousLocation = Get-Location
	try {
		Set-Location $RepoRoot
		& git diff --quiet
		$unstagedClean = ($LASTEXITCODE -eq 0)
		& git diff --cached --quiet
		$stagedClean = ($LASTEXITCODE -eq 0)
		return $unstagedClean -and $stagedClean
	} finally {
		Set-Location $previousLocation
	}
}

function Write-ReleaseBuildProvenance {
	param(
		[string]$RepoRoot,
		[object]$Contract
	)
	$exePath = Resolve-FullPathFromRoot -Root $RepoRoot -PathValue ([string]$Contract.runtime_export_path)
	$releaseDirectory = Split-Path -Parent $exePath
	$baseName = [System.IO.Path]::GetFileNameWithoutExtension($exePath)
	$pckPath = Join-Path $releaseDirectory "$baseName.pck"
	if (-not (Test-Path -LiteralPath $exePath -PathType Leaf)) {
		throw "Runtime export completed without EXE: $exePath"
	}
	if (-not (Test-Path -LiteralPath $pckPath -PathType Leaf)) {
		throw "Runtime export completed without PCK: $pckPath"
	}
	$provenanceFileName = [string]$Contract.runtime_provenance_file
	if ([string]::IsNullOrWhiteSpace($provenanceFileName)) {
		$provenanceFileName = "release_build_provenance.json"
	}
	$provenancePath = Join-Path $releaseDirectory $provenanceFileName
	$pckItem = Get-Item -LiteralPath $pckPath
	$provenance = [ordered]@{
		schema = "sternenbuergerchen.release_build_provenance.v1"
		task_id = "TASK_1073"
		exported_at_utc = [DateTime]::UtcNow.ToString("o")
		branch = Get-GitValue -RepoRoot $RepoRoot -Arguments @("branch", "--show-current")
		git_commit = Get-GitValue -RepoRoot $RepoRoot -Arguments @("rev-parse", "HEAD")
		runtime_export_path = [string]$Contract.runtime_export_path
		exe_name = [System.IO.Path]::GetFileName($exePath)
		pck_name = [System.IO.Path]::GetFileName($pckPath)
		pck_size_bytes = [int64]$pckItem.Length
		pck_sha256 = [string](Get-FileHash -LiteralPath $pckPath -Algorithm SHA256).Hash.ToLowerInvariant()
		tracked_worktree_clean = $true
		read_only_consumer_required = $true
	}
	$provenance | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $provenancePath -Encoding UTF8
	Write-Host "Release provenance: $provenancePath"
}

$repoRoot = Resolve-RepoRoot
if ([string]::IsNullOrWhiteSpace($ContractPath)) {
	$ContractPath = Join-Path $repoRoot "data\export_runtime_package_contract.json"
}
$contract = Read-JsonFile -Path $ContractPath

if ([string]::IsNullOrWhiteSpace($Preset)) {
	$Preset = [string]$contract.preset_name
}
if ([string]::IsNullOrWhiteSpace($Preset)) {
	throw "No export preset name configured."
}

$exportPresetPath = Join-Path $repoRoot ([string]$contract.export_preset_path)
if (-not (Test-Path -LiteralPath $exportPresetPath)) {
	throw "Missing local export preset: $exportPresetPath"
}

$excludePatterns = @($contract.exclude_filter_patterns | ForEach-Object { [string]$_ })
if ($excludePatterns.Count -eq 0) {
	throw "Export runtime package contract contains no exclude_filter_patterns."
}
$excludeFilter = ($excludePatterns -join ",")

if (-not $SkipExport -and -not (Test-GitTrackedWorktreeClean -RepoRoot $repoRoot)) {
	throw "Refusing runtime export with tracked Git changes. Commit or stash the tracked worktree first."
}

$originalContent = Get-Content -LiteralPath $exportPresetPath -Raw
$patchedContent = Set-OrReplaceLine -Content $originalContent -Key "exclude_filter" -Value $excludeFilter
$requiredIncludes = @($contract.include_filter_patterns | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
if ($requiredIncludes.Count -gt 0) {
	$patchedContent = [regex]::Replace($patchedContent, '(?m)^include_filter="([^"\r\n]*)"', [System.Text.RegularExpressions.MatchEvaluator]{
		param($match)
		$includes = (@($match.Groups[1].Value -split ',') + $requiredIncludes) |
			Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | Select-Object -Unique
		return 'include_filter="' + ($includes -join ',') + '"'
	})
}
$godotExportPath = ([string]$contract.runtime_export_path).Replace('\', '/')
$patchedContent = Set-OrReplaceLine -Content $patchedContent -Key "export_path" -Value $godotExportPath

if ($patchedContent -eq $originalContent) {
	Write-Host "Export preset already matches runtime package contract."
} else {
	$backupPath = "$exportPresetPath.runtime_backup"
	[System.IO.File]::WriteAllText($backupPath, $originalContent, [System.Text.UTF8Encoding]::new($false))
	[System.IO.File]::WriteAllText($exportPresetPath, $patchedContent, [System.Text.UTF8Encoding]::new($false))
	Write-Host "Patched local export preset for runtime export."
}

if ($SkipExport) {
	Write-Host "SkipExport set; validated and patched export preset only."
	if (-not $KeepPatchedPreset -and (Test-Path -LiteralPath "$exportPresetPath.runtime_backup")) {
		Move-Item -LiteralPath "$exportPresetPath.runtime_backup" -Destination $exportPresetPath -Force
		Write-Host "Restored local export preset after SkipExport."
	}
	exit 0
}

$pushedLocation = $false
try {
	Push-Location $repoRoot
	$pushedLocation = $true
	$stdoutPath = [System.IO.Path]::GetTempFileName()
	$stderrPath = [System.IO.Path]::GetTempFileName()
	try {
		$escapedPreset = $Preset.Replace('"', '\"')
		$godotArguments = "--headless --path . --export-release `"$escapedPreset`""
		$process = Start-Process -FilePath "godot_console.exe" -ArgumentList $godotArguments -NoNewWindow -Wait -PassThru -RedirectStandardOutput $stdoutPath -RedirectStandardError $stderrPath
		if (Test-Path -LiteralPath $stdoutPath) {
			Get-Content -LiteralPath $stdoutPath | ForEach-Object { Write-Output $_ }
		}
		if (Test-Path -LiteralPath $stderrPath) {
			Get-Content -LiteralPath $stderrPath | ForEach-Object { Write-Output $_ }
		}
		$exitCode = $process.ExitCode
	} finally {
		Remove-Item -LiteralPath $stdoutPath -Force -ErrorAction SilentlyContinue
		Remove-Item -LiteralPath $stderrPath -Force -ErrorAction SilentlyContinue
	}
	Pop-Location
	$pushedLocation = $false
	if ($exitCode -ne 0) {
		throw "Godot export failed with exit code $exitCode"
	}
} finally {
	if ($pushedLocation) {
		try { Pop-Location } catch {}
	}
	if (-not $KeepPatchedPreset -and (Test-Path -LiteralPath "$exportPresetPath.runtime_backup")) {
		Move-Item -LiteralPath "$exportPresetPath.runtime_backup" -Destination $exportPresetPath -Force
		Write-Host "Restored local export preset."
	}
}

Write-ReleaseBuildProvenance -RepoRoot $repoRoot -Contract $contract

$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$runId = 'review_export_path_' + [guid]::NewGuid().ToString('N')
$relativeDir = Join-Path 'tmp' $runId
$testDir = Join-Path $repo $relativeDir
New-Item -ItemType Directory -Force -Path $testDir | Out-Null
$presetRelative = Join-Path $relativeDir 'preset.cfg'
$presetPath = Join-Path $repo $presetRelative
$contractPath = Join-Path $testDir 'contract.json'
$source = "[preset.0]`nname=`"Windows Desktop`"`nexport_path=`"original.exe`"`nexclude_filter=`"old`"`n"
$tokens = $null
$parseErrors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $repo 'scripts/tools/export_runtime_release.ps1'), [ref]$tokens, [ref]$parseErrors)
if ($parseErrors.Count -ne 0) { throw 'Exportscript konnte nicht geparst werden' }
$resolver = $ast.Find({ param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Resolve-FullPathFromRoot' }, $true)
if ($null -eq $resolver) { throw 'Pfadauflösung fehlt' }
Invoke-Expression $resolver.Extent.Text
$cases = @(
    @{ name='absolute'; value=(Join-Path $testDir 'space dir\build $& marker.exe') },
    @{ name='relative'; value='../output dir/build $& marker.exe' }
)
foreach ($case in $cases) {
    $resolved = Resolve-FullPathFromRoot -Root $repo -PathValue $case.value
    $expectedFull = if ([IO.Path]::IsPathRooted($case.value)) { [IO.Path]::GetFullPath($case.value) } else { [IO.Path]::GetFullPath((Join-Path $repo $case.value)) }
    if ($resolved -cne $expectedFull) { throw "Falscher Provenienzpfad: $($case.name)" }
    [IO.File]::WriteAllText($presetPath, $source, [Text.UTF8Encoding]::new($false))
    @{ preset_name='Windows Desktop'; export_preset_path=$presetRelative; runtime_export_path=$case.value; exclude_filter_patterns=@('docs/**') } | ConvertTo-Json | Set-Content -LiteralPath $contractPath -Encoding utf8
    & pwsh -NoProfile -File (Join-Path $repo 'scripts/tools/export_runtime_release.ps1') -ContractPath $contractPath -SkipExport -KeepPatchedPreset
    if ($LASTEXITCODE -ne 0) { throw "Export-Preset-Aufruf fehlgeschlagen: $($case.name)" }
    $actual = [IO.File]::ReadAllText($presetPath)
    $expected = 'export_path="' + $case.value.Replace('\','/') + '"'
    if (-not $actual.Contains($expected)) { throw "Falscher Ausgabepfad: $($case.name)" }
    [IO.File]::WriteAllText($presetPath, $source, [Text.UTF8Encoding]::new($false))
    & pwsh -NoProfile -File (Join-Path $repo 'scripts/tools/export_runtime_release.ps1') -ContractPath $contractPath -SkipExport
    if ($LASTEXITCODE -ne 0 -or [IO.File]::ReadAllText($presetPath) -cne $source) { throw "Preset wurde nicht wiederhergestellt: $($case.name)" }
    Write-Output "PASS $($case.name)"
}
Write-Output 'EXPORT_PATH_PASS'

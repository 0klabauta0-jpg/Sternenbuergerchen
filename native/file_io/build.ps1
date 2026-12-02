param([string]$DependencyRoot = "$env:LOCALAPPDATA/SternenBuergerchen/native-navigation-build", [int]$Jobs = 4)
$ErrorActionPreference = 'Stop'
$cpp = Join-Path $DependencyRoot 'godot-cpp'
$python = Join-Path $DependencyRoot 'venv/Scripts/python.exe'
$bindingCommit = 'e83fd0904c13356ed1d4c3d09f8bb9132bdc6b77'
if (!(Test-Path -LiteralPath $cpp) -or !(Test-Path -LiteralPath $python)) { throw 'Set up the pinned dependencies with native/navigation/build.ps1 first.' }
if ((git -C $cpp rev-parse HEAD) -ne $bindingCommit) { throw 'Unexpected godot-cpp revision.' }
if ((& $python -c 'import SCons; print(SCons.__version__)') -ne '4.11.1') { throw 'Expected SCons 4.11.1.' }
$oldCpp = $env:GODOT_CPP_DIR
try {
    $env:GODOT_CPP_DIR = $cpp
    Push-Location $PSScriptRoot
    & $python -m SCons platform=windows target=template_release arch=x86_64 precision=single optimize=speed "-j$Jobs"
    if ($LASTEXITCODE -ne 0) { throw 'Native file IO build failed.' }
} finally {
    Pop-Location
    $env:GODOT_CPP_DIR = $oldCpp
}

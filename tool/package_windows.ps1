# Zips the release build with the Visual C++ runtime beside the EXE.
# Usage: powershell -File tool/package_windows.ps1 [-Build <dir>] [-Out <dir>]
param([string]$Build = "build\windows\x64\runner\Release", [string]$Out = "dist")
$ErrorActionPreference = "Stop"
$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
$vs = & $vswhere -latest -products * -property installationPath
$crt = Get-ChildItem "$vs\VC\Redist\MSVC\*\x64\Microsoft.VC*.CRT" -Directory | Sort-Object FullName | Select-Object -Last 1
if (-not $crt) { throw "Visual C++ redistributable files not found" }
$stage = Join-Path $Out "TwinCalc-windows-x64"
if (Test-Path $stage) { Remove-Item -Recurse -Force $stage }
New-Item -ItemType Directory -Force $stage | Out-Null
Copy-Item "$Build\*" $stage -Recurse
Copy-Item (Join-Path $PSScriptRoot "..\LICENSE") "$stage\LICENSE.txt"
foreach ($f in "msvcp140.dll", "vcruntime140.dll", "vcruntime140_1.dll") { Copy-Item (Join-Path $crt.FullName $f) $stage }
$zip = "$stage.zip"
if (Test-Path $zip) { Remove-Item $zip }
Compress-Archive -Path $stage -DestinationPath $zip
Get-Item $zip | Select-Object FullName, Length

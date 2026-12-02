param([Parameter(Mandatory=$true)][string]$WixDirectory)
$ErrorActionPreference = 'Stop'
$project = Split-Path $PSScriptRoot -Parent
$release = Join-Path $project 'build/windows/x64/runner/Release'
if (!(Test-Path (Join-Path $release 'capture/mitmdump.exe'))) { throw 'Build the Windows release first.' }
$out = Join-Path $project 'build/installer'
New-Item -ItemType Directory -Force $out | Out-Null
& (Join-Path $WixDirectory 'heat.exe') dir $release -nologo -ag -scom -sreg -sfrag -srd -cg ReleaseFiles -dr INSTALLFOLDER -var var.ReleaseDir -out "$out/files.wxs"
if ($LASTEXITCODE) { throw 'Could not enumerate the release files.' }
& (Join-Path $WixDirectory 'candle.exe') -nologo -arch x64 "-dReleaseDir=$release" -out "$out\" "$out/files.wxs" "$PSScriptRoot/installer.wxs"
if ($LASTEXITCODE) { throw 'Installer compilation failed.' }
& (Join-Path $WixDirectory 'light.exe') -nologo -sval -out "$out/Req-Vex-x64.msi" "$out/files.wixobj" "$out/installer.wixobj"
if ($LASTEXITCODE) { throw 'Installer linking failed.' }

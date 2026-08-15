#Requires -Version 5.1
<#
.SYNOPSIS
  Builds LabKOT Counter (Windows release) and packages LabKOT Counter Setup.exe.

.NOTES
  Run on a Windows build PC with Flutter desktop, Visual Studio C++ workload,
  and Inno Setup 6. Customers never run this script.
#>
$ErrorActionPreference = 'Stop'

$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root

function Get-PubspecVersion {
    $text = Get-Content -LiteralPath (Join-Path $Root 'pubspec.yaml') -Raw
    if ($text -match '(?m)^version:\s*([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)') {
        return $Matches[1]
    }
    throw 'Could not parse version from pubspec.yaml'
}

$Version = Get-PubspecVersion
Write-Host "== LabKOT Counter Windows build $Version =="

Write-Host '== validate =='
dart run tool/validate_release.dart
if ($LASTEXITCODE -ne 0) { throw 'validate_release.dart failed' }

Write-Host '== flutter build windows (Counter entry) =='
flutter build windows --release -t lib/main_billing.dart
if ($LASTEXITCODE -ne 0) { throw 'flutter build windows failed' }

$ReleaseDir = Join-Path $Root 'build\windows\x64\runner\Release'
$Exe = Join-Path $ReleaseDir 'labkot.exe'
if (-not (Test-Path -LiteralPath $Exe)) {
    throw "Missing $Exe - Flutter Windows build did not produce labkot.exe"
}

$Iss = Join-Path $Root 'installer\windows\labkot_counter.iss'
$IsccCandidates = @(
    "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe",
    "${env:ProgramFiles}\Inno Setup 6\ISCC.exe"
)
$Iscc = $IsccCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $Iscc) {
    throw 'Inno Setup 6 ISCC.exe not found. Install from https://jrsoftware.org/isinfo.php'
}

$Dist = Join-Path $Root 'dist\windows'
New-Item -ItemType Directory -Force -Path $Dist | Out-Null

Write-Host '== Inno Setup =='
& $Iscc "/DMyAppVersion=$Version" $Iss
if ($LASTEXITCODE -ne 0) { throw 'ISCC failed' }

$Versioned = Join-Path $Dist "LabKOT-Counter-Setup-$Version.exe"
$Friendly = Join-Path $Dist 'LabKOT Counter Setup.exe'
if (-not (Test-Path -LiteralPath $Versioned)) {
    throw "Installer not found at $Versioned"
}
Copy-Item -LiteralPath $Versioned -Destination $Friendly -Force

Write-Host "Done."
Write-Host "  $Versioned"
Write-Host "  $Friendly"
Write-Host "Give restaurant owners: LabKOT Counter Setup.exe"
Write-Host "They do not need Flutter, Git, or a terminal."

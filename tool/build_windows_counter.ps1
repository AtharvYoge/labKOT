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

function Get-PubspecVersionParts {
    $text = Get-Content -LiteralPath (Join-Path $Root 'pubspec.yaml') -Raw
    if ($text -match '(?m)^version:\s*([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)') {
        return @($Matches[1], $Matches[2])
    }
    throw 'Could not parse version from pubspec.yaml'
}

$VersionParts = Get-PubspecVersionParts
$Version = $VersionParts[0]
$BuildNumber = $VersionParts[1]
Write-Host "== LabKOT Counter Windows build $Version+$BuildNumber =="

Write-Host '== validate =='
dart run tool/validate_release.dart
if ($LASTEXITCODE -ne 0) { throw 'validate_release.dart failed' }

Write-Host '== flutter build windows (Counter entry) =='
# Version dart-defines keep AppReleaseInfo (and the in-app updater's
# installed-version comparison) in sync with pubspec.yaml.
flutter build windows --release -t lib/main_billing.dart --dart-define=LABKOT_VERSION_NAME=$Version --dart-define=LABKOT_VERSION_CODE=$BuildNumber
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

# Update manifest for the in-app updater. Published next to the versioned
# installer on GitHub Releases; the Counter app compares "version", then
# downloads "installer" and verifies "sha256" before running it.
$Hash = (Get-FileHash -LiteralPath $Versioned -Algorithm SHA256).Hash.ToLowerInvariant()
$Size = (Get-Item -LiteralPath $Versioned).Length
$PublishedAt = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
$ManifestLines = @(
    '{',
    '  "product": "labkot-counter",',
    ('  "version": "{0}",' -f $Version),
    ('  "installer": "LabKOT-Counter-Setup-{0}.exe",' -f $Version),
    ('  "sha256": "{0}",' -f $Hash),
    ('  "sizeBytes": {0},' -f $Size),
    ('  "publishedAt": "{0}"' -f $PublishedAt),
    '}'
)
$ManifestPath = Join-Path $Dist 'latest.json'
Set-Content -LiteralPath $ManifestPath -Value $ManifestLines -Encoding Ascii

Write-Host "Done."
Write-Host "  $Versioned"
Write-Host "  $Friendly"
Write-Host "  $ManifestPath (sha256=$Hash)"
Write-Host "Give restaurant owners: LabKOT Counter Setup.exe"
Write-Host "They do not need Flutter, Git, or a terminal."
Write-Host "Installed Counters self-update from published releases."

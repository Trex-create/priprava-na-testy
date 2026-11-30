# Sestaví PC verzi (.exe) a zabalí ji do dist\PripravaNaTesty-Windows.zip.
# Vyžaduje Visual Studio (Build Tools) s úlohou „Desktop development with C++“.
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot -Parent)

if (-not (Test-Path windows)) { & "$PSScriptRoot\setup.ps1" }
flutter build windows --release
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$out = 'build\windows\x64\runner\Release'
New-Item -ItemType Directory -Force dist | Out-Null
$zip = 'dist\PripravaNaTesty-Windows.zip'
if (Test-Path $zip) { Remove-Item $zip }
Compress-Archive -Path "$out\*" -DestinationPath $zip
Write-Host "EXE: $out\priprava_na_testy.exe" -ForegroundColor Green
Write-Host "Balíček ke stažení: $zip" -ForegroundColor Green

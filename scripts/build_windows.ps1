# Sestaví PC verzi (.exe) a z ní jeden instalační soubor dist\PripravaNaTesty-Setup.exe
# (Inno Setup 6). Navíc vytvoří i přenosný ZIP dist\PripravaNaTesty-Windows.zip.
# Vyžaduje Visual Studio (Build Tools) s úlohou „Desktop development with C++“
# a Inno Setup 6 (winget install JRSoftware.InnoSetup).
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

# --- instalátor ---
$iscc = @(
  "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe",
  "$env:ProgramFiles\Inno Setup 6\ISCC.exe",
  "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe"
) | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $iscc) { $iscc = (Get-Command ISCC.exe -ErrorAction SilentlyContinue).Source }
if (-not $iscc) { throw 'Inno Setup 6 nenalezen – nainstaluj: winget install JRSoftware.InnoSetup' }
$version = if ($env:APP_VERSION) { $env:APP_VERSION.TrimStart('v') } else { '1.0.0' }
& $iscc /Q "/DAppVersion=$version" 'windows\installer\PripravaNaTesty.iss'
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "EXE: $out\priprava_na_testy.exe" -ForegroundColor Green
Write-Host "Instalátor: dist\PripravaNaTesty-Setup.exe" -ForegroundColor Green
Write-Host "Přenosná verze: $zip" -ForegroundColor Green

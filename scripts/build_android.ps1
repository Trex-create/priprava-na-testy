# Sestaví APK pro Android 12+ do dist\PripravaNaTesty.apk.
# Vyžaduje Android SDK (Android Studio nebo cmdline-tools) a JDK 17.
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot -Parent)

if (-not (Test-Path android\app\build.gradle.kts) -and -not (Test-Path android\app\build.gradle)) { & "$PSScriptRoot\setup.ps1" }
flutter build apk --release
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

New-Item -ItemType Directory -Force dist | Out-Null
Copy-Item build\app\outputs\flutter-apk\app-release.apk dist\PripravaNaTesty.apk -Force
Write-Host 'APK: dist\PripravaNaTesty.apk  (instalace: adb install -r dist\PripravaNaTesty.apk)' -ForegroundColor Green

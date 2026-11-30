# Jednorázová příprava projektu: vygeneruje chybějící platformní soubory
# (android/, windows/) a nastaví minimální Android 12 (API 31).
# Spouštěj z kořene projektu:  powershell -ExecutionPolicy Bypass -File scripts\setup.ps1
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot -Parent)

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
    Write-Host 'Flutter není v PATH. Nainstaluj ho podle README (sekce Instalace nástrojů).' -ForegroundColor Red
    exit 1
}

flutter --version
# Existující soubory (lib/, AndroidManifest.xml, MainActivity.kt) se nepřepíšou.
flutter create --platforms=android,windows --org cz.prijimacky --project-name priprava_na_testy .
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

# vygenerovaný ukázkový test odkazuje na neexistující MyApp
if (Test-Path test\widget_test.dart) { Remove-Item test\widget_test.dart }

# Android 12+ (API 31)
foreach ($g in 'android\app\build.gradle.kts', 'android\app\build.gradle') {
    if (Test-Path $g) {
        $t = Get-Content $g -Raw
        $t = $t -replace 'minSdk\s*=\s*flutter\.minSdkVersion', 'minSdk = 31'
        $t = $t -replace 'minSdkVersion\s+flutter\.minSdkVersion', 'minSdkVersion 31'
        Set-Content $g $t -Encoding utf8
        Write-Host "minSdk nastaveno na 31 v $g"
    }
}

flutter pub get
Write-Host 'Hotovo. Další krok: scripts\build_windows.ps1 nebo scripts\build_android.ps1' -ForegroundColor Green

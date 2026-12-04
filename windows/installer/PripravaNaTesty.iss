; Instalátor PC verze (Inno Setup 6) – jeden soubor PripravaNaTesty-Setup.exe.
; Sestavení: scripts\build_windows.ps1 (nejdřív flutter build windows --release).
; Instaluje se jen pro aktuálního uživatele, bez práv správce; zástupce v nabídce
; Start a volitelně na ploše; odinstalace přes Nastavení → Aplikace.
; Výsledky a nastavení (AppData\Roaming\cz.prijimacky) odinstalace nemaže.

#define AppName "Příprava na testy"
#ifndef AppVersion
  #define AppVersion "1.0.0"
#endif
#define AppExe "priprava_na_testy.exe"
#define Src "..\..\build\windows\x64\runner\Release"

[Setup]
AppId={{6F3B2C1E-8D4A-4B7F-9E2C-5A1D3F7B9C42}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher=Příprava na testy
AppPublisherURL=https://github.com/Trex-create/priprava-na-testy
AppSupportURL=https://github.com/Trex-create/priprava-na-testy/releases/latest
DefaultDirName={autopf}\Priprava na testy
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
OutputDir=..\..\dist
OutputBaseFilename=PripravaNaTesty-Setup
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#AppExe}
UninstallDisplayName={#AppName}
Compression=lzma2/ultra64
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
CloseApplications=yes

[Languages]
Name: "cs"; MessagesFile: "compiler:Languages\Czech.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "{#Src}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#AppName}"; Filename: "{app}\{#AppExe}"
Name: "{group}\Odinstalovat {#AppName}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#AppExe}"; Description: "{cm:LaunchProgram,{#AppName}}"; Flags: nowait postinstall skipifsilent

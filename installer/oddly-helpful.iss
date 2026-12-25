; Oddly Helpful installer (Inno Setup 6)
; Build from repo root, normally via .github/workflows/release.yml:
;   ISCC.exe /DAppVersion=0.1.0 /DAppVersionNumeric=0.1.0.0 ^
;     /DAppSource=<absolute path to game\build\windows> installer\oddly-helpful.iss
; Defines have safe defaults so a bare compile in the Inno IDE also works.

#ifndef AppVersion
  #define AppVersion "0.1.0-dev"
#endif
#ifndef AppVersionNumeric
  #define AppVersionNumeric "0.1.0.0"
#endif
#ifndef AppSource
  #define AppSource "..\game\build\windows"
#endif

#define MyAppName "Oddly Helpful"
#define MyAppPublisher "Oddly Helpful Project"
#define MyAppExeName "OddlyHelpful.exe"

[Setup]
AppId={{8F3A2C41-7B5E-4E2A-9D6F-0DD17E57A001}
AppName={#MyAppName}
AppVersion={#AppVersion}
VersionInfoVersion={#AppVersionNumeric}
AppPublisher={#MyAppPublisher}
AppPublisherURL=https://github.com/CoderGnarw/oddly-helpful
AppSupportURL=https://github.com/CoderGnarw/oddly-helpful/issues
DefaultDirName={autopf}\OddlyHelpful
DefaultGroupName={#MyAppName}
LicenseFile=..\LICENSE
SetupIconFile=oddly-helpful.ico
UninstallDisplayIcon={app}\{#MyAppExeName}
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
; The installer itself needs admin to write Program Files. The game never does.
PrivilegesRequired=admin
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
OutputDir=output
OutputBaseFilename=OddlyHelpful-Setup-v{#AppVersion}
; Saves live in the user AppData folder (Godot user://) and are never
; touched by uninstall, so reinstalls and updates keep your street intact.

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "{#AppSource}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\{#MyAppName}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{autoprograms}\{#MyAppName}\Uninstall {#MyAppName}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "Launch {#MyAppName}"; Flags: nowait postinstall skipifsilent

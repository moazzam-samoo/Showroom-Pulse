; ============================================================
;  Showroom Pulse Admin (License Manager) - Inno Setup Script
;  Version: 1.0.0
;  Developed by: Coding District
;  Developers: Moazam Samoo & Tameer Ahmed Khyber
;
;  Developer tool, never given to showrooms: client licenses, Cloud
;  plans and prices, trial requests, payments to check.
;
;  The keys are NOT in this installer. The app reads them from
;  %USERPROFILE%\.showroom_pulse\ on the PC it runs on:
;    license_signing.key    (signs licenses)
;    firebase-admin.json    (Firebase service account)
;  Copy that folder by hand (USB), never by email or chat.
;
;  Build first:  cd tools\license_manager
;                flutter build windows --release
; ============================================================

#define AppName      "Showroom Pulse Admin"
#define AppVersion   "1.0.0"
#define AppPublisher "Coding District"
#define AppExeName   "showroom_pulse_admin.exe"
#define AppURL       "https://showroompulse.web.app/"
#define BuildDir     SourcePath + "..\tools\license_manager\build\windows\x64\runner\Release"

; ============================================================
[Setup]
; Its own AppId, so it never replaces or uninstalls the showroom app.
AppId={{AC69C394-1B8B-4D4E-8DC2-08FE3F886093}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} v{#AppVersion}
AppPublisher={#AppPublisher}
AppPublisherURL={#AppURL}
AppSupportURL={#AppURL}

DefaultDirName={autopf}\ShowroomPulseAdmin
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes

OutputDir=C:\InnoSetup\Output
OutputBaseFilename=ShowroomPulseAdmin_Setup_v{#AppVersion}

Compression=lzma2/ultra
SolidCompression=yes

WizardStyle=modern
SetupIconFile={#SourcePath}..\tools\license_manager\windows\runner\resources\app_icon.ico
ShowLanguageDialog=no

VersionInfoVersion={#AppVersion}.0
VersionInfoCompany={#AppPublisher}
VersionInfoDescription=Showroom Pulse Admin Installer
VersionInfoCopyright=Copyright (C) 2026 Coding District
VersionInfoProductName={#AppName}
VersionInfoProductVersion={#AppVersion}
AppCopyright=Copyright (C) 2026 Coding District

PrivilegesRequired=admin
PrivilegesRequiredOverridesAllowed=dialog

MinVersion=10.0
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible

CloseApplications=force
RestartApplications=no

UninstallDisplayName={#AppName}
UninstallDisplayIcon={app}\{#AppExeName}

; ============================================================
[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

; ============================================================
[Tasks]
Name: "desktopicon"; Description: "Create Desktop Shortcut"; GroupDescription: "Additional Shortcuts:"; Flags: checkedonce

; ============================================================
[Files]
Source: "{#SourcePath}vc_redist.x64.exe"; DestDir: "{tmp}"; Flags: deleteafterinstall
Source: "{#SourcePath}..\tools\license_manager\windows\runner\resources\app_icon.ico"; DestDir: "{app}"; Flags: ignoreversion

Source: "{#BuildDir}\{#AppExeName}"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#BuildDir}\*.dll";         DestDir: "{app}"; Flags: ignoreversion
Source: "{#BuildDir}\data\*";        DestDir: "{app}\data"; Flags: ignoreversion recursesubdirs createallsubdirs

; ============================================================
[Icons]
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExeName}"; Tasks: desktopicon; IconFilename: "{app}\app_icon.ico"
Name: "{autoprograms}\{#AppName}\{#AppName}"; Filename: "{app}\{#AppExeName}"; IconFilename: "{app}\app_icon.ico"
Name: "{autoprograms}\{#AppName}\Uninstall"; Filename: "{uninstallexe}"

; ============================================================
[Run]
Filename: "{tmp}\vc_redist.x64.exe"; Parameters: "/install /quiet /norestart"; StatusMsg: "Installing Visual C++ Runtime..."; Check: not VCRedistInstalled; Flags: waituntilterminated
Filename: "{app}\{#AppExeName}"; Description: "Launch Showroom Pulse Admin"; Flags: nowait postinstall skipifsilent

; ============================================================
[UninstallDelete]
Type: dirifempty; Name: "{app}"

; ============================================================
[Code]
function VCRedistInstalled: Boolean;
begin
  Result := RegKeyExists(HKLM, 'SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64');
end;

// The keys never ship with the installer: say so when this PC has none.
procedure CurStepChanged(CurStep: TSetupStep);
var
  Folder: string;
begin
  if (CurStep = ssPostInstall) and not WizardSilent then
  begin
    Folder := ExpandConstant('{%USERPROFILE}\.showroom_pulse');
    if not (FileExists(Folder + '\license_signing.key') and
            FileExists(Folder + '\firebase-admin.json')) then
      MsgBox('Showroom Pulse Admin needs its keys on this PC:' + #13#10 + #13#10 +
        Folder + '\license_signing.key' + #13#10 +
        Folder + '\firebase-admin.json' + #13#10 + #13#10 +
        'Copy the .showroom_pulse folder from the developer PC by USB ' +
        '(never by email or chat), then open the app.',
        mbInformation, MB_OK);
  end;
end;

// Uninstall leaves %USERPROFILE%\.showroom_pulse (the keys) alone.

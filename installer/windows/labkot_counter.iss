#ifndef MyAppVersion
  #define MyAppVersion "1.0.0"
#endif

#define MyAppName "LabKOT Counter"
#define MyAppPublisher "LabKOT"
#define MyAppExeName "labkot.exe"

[Setup]
AppId={{8F3A2C1D-6B47-4E90-A1D5-9C4B7E2F8A31}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppVerName={#MyAppName} {#MyAppVersion}
AppPublisher={#MyAppPublisher}
AppMutex=Local\LabKOTCounterSingleton
DefaultDirName={autopf}\LabKOT\Counter
DefaultGroupName=LabKOT
DisableProgramGroupPage=yes
OutputDir=..\..\dist\windows
OutputBaseFilename=LabKOT-Counter-Setup-{#MyAppVersion}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
PrivilegesRequired=admin
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
UninstallDisplayIcon={app}\{#MyAppExeName}
CloseApplications=yes
RestartApplications=no
; Restaurant SQLite lives in %LOCALAPPDATA%\LabKOT\Counter — never listed here.
SetupLogging=yes

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "Create a &Desktop shortcut"; GroupDescription: "Additional icons:"; Flags: checkedonce
Name: "autostart"; Description: "Start LabKOT Counter when Windows starts"; GroupDescription: "Startup:"; Flags: unchecked

[Files]
Source: "..\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "firewall.ps1"; DestDir: "{app}\installer"; Flags: ignoreversion

[Icons]
Name: "{group}\LabKOT Counter"; Filename: "{app}\{#MyAppExeName}"
Name: "{autodesktop}\LabKOT Counter"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Registry]
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: string; ValueName: "LabKOT Counter"; ValueData: """{app}\{#MyAppExeName}"""; Flags: uninsdeletevalue; Tasks: autostart

[Run]
Filename: "powershell.exe"; Parameters: "-NoProfile -ExecutionPolicy Bypass -File ""{app}\installer\firewall.ps1"" -Action install -Program ""{app}\{#MyAppExeName}"""; StatusMsg: "Configuring Windows Firewall for LAN Waiter/Kitchen..."; Flags: runhidden waituntilterminated
Filename: "{app}\{#MyAppExeName}"; Description: "Launch LabKOT Counter"; Flags: nowait postinstall skipifsilent

[UninstallRun]
Filename: "powershell.exe"; Parameters: "-NoProfile -ExecutionPolicy Bypass -File ""{app}\installer\firewall.ps1"" -Action uninstall -Program ""{app}\{#MyAppExeName}"""; Flags: runhidden waituntilterminated; RunOnceId: "RemoveLabKotFw"

[Code]
procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  DataDir: String;
begin
  if CurUninstallStep = usUninstall then
  begin
    DataDir := ExpandConstant('{localappdata}\LabKOT\Counter');
    { Default is No — restaurant database and logs are preserved. }
    if MsgBox('LabKOT Counter is uninstalling.'#13#13 +
              'Also delete the restaurant database and logs in:'#13 +
              DataDir + #13#13 +
              'Choose No to keep orders, menu, and configuration (recommended).',
              mbConfirmation, MB_YESNO or MB_DEFBUTTON2) = IDYES then
    begin
      DelTree(DataDir, True, True, True);
    end;
  end;
end;

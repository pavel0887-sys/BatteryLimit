#ifndef SourceRoot
  #define SourceRoot "..\src"
#endif
#ifndef ModuleRoot
  #define ModuleRoot "..\third_party\DellBIOSProvider"
#endif
#ifndef OutputRoot
  #define OutputRoot "..\dist"
#endif
#define MyAppVersion "1.0"
#define MyAppPublisher "Battery Limit"
#define MyAppId "0C691422-2DE0-4039-AD6D-448CD2403431"

[Setup]
AppId={#MyAppId}
AppName={cm:BL_AppName}
AppVersion={#MyAppVersion}
AppVerName={cm:BL_AppName} {#MyAppVersion}
AppPublisher={#MyAppPublisher}
AppComments={cm:BL_AppComments}
DefaultDirName={autopf}\BatteryLimit
DefaultGroupName={cm:BL_AppName}
DisableDirPage=yes
DisableProgramGroupPage=yes
AllowNoIcons=yes
OutputDir={#OutputRoot}
OutputBaseFilename=BatteryLimit-Setup-{#MyAppVersion}
SetupIconFile={#SourceRoot}\BatteryLimit.ico
UninstallDisplayIcon={app}\BatteryLimit.ico
UninstallDisplayName={cm:BL_AppName}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
PrivilegesRequired=admin
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
ShowLanguageDialog=yes
UsePreviousLanguage=no
UsePreviousGroup=no
UsePreviousTasks=no
VersionInfoVersion=1.0.0.0
VersionInfoCompany={#MyAppPublisher}
VersionInfoDescription=Battery Limit Setup
VersionInfoProductName=Battery Limit
VersionInfoProductVersion=1.0.0.0

[Languages]
Name: "russian"; MessagesFile: "compiler:Languages\Russian.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[CustomMessages]
english.BL_AppName=Battery Charge Limit
english.BL_AppComments=Battery charge limit utility for Dell, ASUS, Huawei, and Lenovo ThinkPad laptops. ASUS, Huawei, and Lenovo use experimental vendor modes.
english.BL_UninstallShortcut=Uninstall
russian.BL_AppName=Ограничение зарядки батареи
russian.BL_AppComments=Утилита ограничения заряда батареи для Dell, ASUS, Huawei и Lenovo ThinkPad. ASUS, Huawei и Lenovo — экспериментальные вендорские режимы.
russian.BL_UninstallShortcut=Удалить программу

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: checkedonce

[Files]
Source: "{#SourceRoot}\BatteryLimit.ps1"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#SourceRoot}\BatteryLimit.strings.psd1"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#SourceRoot}\BatteryLimit.ico"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#ModuleRoot}\*"; DestDir: "{autopf}\WindowsPowerShell\Modules\DellBIOSProvider"; Flags: ignoreversion recursesubdirs createallsubdirs uninsneveruninstall skipifsourcedoesntexist; Check: NeedDellProvider

[InstallDelete]
Type: files; Name: "{app}\donate-qr.png"

[Icons]
Name: "{group}\{cm:BL_AppName}"; Filename: "{win}\System32\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoLogo -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File ""{app}\BatteryLimit.ps1"""; WorkingDir: "{app}"; IconFilename: "{app}\BatteryLimit.ico"; Comment: "{cm:BL_AppName}"
Name: "{group}\{cm:BL_UninstallShortcut}"; Filename: "{uninstallexe}"; IconFilename: "{app}\BatteryLimit.ico"
Name: "{autodesktop}\{cm:BL_AppName}"; Filename: "{win}\System32\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoLogo -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File ""{app}\BatteryLimit.ps1"""; WorkingDir: "{app}"; IconFilename: "{app}\BatteryLimit.ico"; Comment: "{cm:BL_AppName}"; Tasks: desktopicon

[Code]
function NeedDellProvider(): Boolean;
begin
  Result := not FileExists(ExpandConstant('{autopf}\WindowsPowerShell\Modules\DellBIOSProvider\DellBIOSProvider.psd1'));
end;

procedure RemoveShortcutFolder(FolderPath: String);
begin
  DeleteFile(FolderPath + '\Ограничение зарядки батареи.lnk');
  DeleteFile(FolderPath + '\Удалить программу.lnk');
  DeleteFile(FolderPath + '\Battery Charge Limit.lnk');
  DeleteFile(FolderPath + '\Uninstall.lnk');
  RemoveDir(FolderPath);
end;

procedure RemoveLegacyShortcuts;
var
  DesktopPath: String;
begin
  RemoveShortcutFolder(ExpandConstant('{commonprograms}\Ограничение зарядки батареи'));
  RemoveShortcutFolder(ExpandConstant('{commonprograms}\Battery Charge Limit'));

  DesktopPath := ExpandConstant('{commondesktop}\Ограничение зарядки батареи.lnk');
  DeleteFile(DesktopPath);
  DesktopPath := ExpandConstant('{commondesktop}\Battery Charge Limit.lnk');
  DeleteFile(DesktopPath);
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  LanguageFile: String;
  LanguageCode: String;
begin
  if CurStep = ssInstall then
  begin
    RemoveLegacyShortcuts;
  end;

  if CurStep = ssPostInstall then
  begin
    if ActiveLanguage = 'russian' then
      LanguageCode := 'ru'
    else
      LanguageCode := 'en';

    LanguageFile := ExpandConstant('{userappdata}\BatteryLimit\language.txt');
    if not FileExists(LanguageFile) then
    begin
      ForceDirectories(ExpandConstant('{userappdata}\BatteryLimit'));
      SaveStringToFile(LanguageFile, LanguageCode, False);
      Log('Created language file: ' + LanguageFile + ' (' + LanguageCode + ')');
    end;
  end;
end;

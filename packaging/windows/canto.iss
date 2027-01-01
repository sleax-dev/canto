; The setup program for Windows (Inno Setup 6). For one user, so it never asks for an administrator.
; iscc /DVersion=0.2.0 /DSource=<folder made by package.ps1> packaging\windows\canto.iss

[Setup]
AppId={{6B1E6C2F-5B0B-4E0B-9C55-3B6F6C1D7A42}
AppName=Canto
AppVersion={#Version}
AppVerName=Canto {#Version}
AppPublisher=Sleax
AppPublisherURL=https://github.com/sleax-dev/canto
AppSupportURL=https://github.com/sleax-dev/canto/issues
VersionInfoVersion={#Version}
DefaultDirName={autopf}\Canto
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
; Qt 6 and WebView2 need Windows 10 1809
MinVersion=10.0.17763
DisableProgramGroupPage=yes
DisableWelcomePage=no
DisableDirPage=auto
WizardStyle=modern dynamic
WizardImageFile={#Source}\..\setup\side-*.png
WizardSmallImageFile={#Source}\..\setup\small-*.png
SetupIconFile=canto.ico
UninstallDisplayIcon={app}\canto.exe
UninstallDisplayName=Canto
OutputDir={#Source}\..
OutputBaseFilename=Canto-Setup-x86_64
Compression=lzma2/max
SolidCompression=yes
; Canto is asked to quit below; whatever still holds a file is closed here
CloseApplications=force
RestartApplications=no
ShowLanguageDialog=auto

[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"
Name: "tr"; MessagesFile: "compiler:Languages\Turkish.isl"

[CustomMessages]
en.AutoStart=Open Canto when the computer starts
tr.AutoStart=Bilgisayar açılınca Canto'yu aç
en.WebView=Installing Microsoft WebView2, which plays Apple Music…
tr.WebView=Apple Music'i çalan Microsoft WebView2 kuruluyor…
en.Closing=Closing Canto…
tr.Closing=Canto kapatılıyor…
en.RemoveData=Also delete your Canto library, settings and sign-in from this computer?%n%nYour music files and your Apple Music library stay as they are.
tr.RemoveData=Canto'nun bu bilgisayardaki kitaplığı, ayarları ve oturumu da silinsin mi?%n%nMüzik dosyaların ve Apple Music kitaplığın olduğu gibi kalır.

[Tasks]
Name: "desktop"; Description: "{cm:CreateDesktopIcon}"
Name: "autostart"; Description: "{cm:AutoStart}"; Flags: unchecked

[InstallDelete]
; Files an earlier version needed and this one does not
Type: filesandordirs; Name: "{app}\qml"
Type: filesandordirs; Name: "{app}\plugins"

[Files]
Source: "{#Source}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "{#Source}\..\setup\MicrosoftEdgeWebview2Setup.exe"; DestDir: "{tmp}"; Flags: deleteafterinstall; Check: NeedsWebView

[Icons]
Name: "{autoprograms}\Canto"; Filename: "{app}\canto.exe"; AppUserModelID: "Sleax.Canto"
Name: "{autodesktop}\Canto"; Filename: "{app}\canto.exe"; AppUserModelID: "Sleax.Canto"; Tasks: desktop

[Registry]
; The same entry as "Open Canto at login" in the settings of Canto
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: string; ValueName: "Canto"; ValueData: """{app}\canto.exe"""; Tasks: autostart; Check: not WizardSilent

[Run]
Filename: "{tmp}\MicrosoftEdgeWebview2Setup.exe"; Parameters: "/silent /install"; StatusMsg: "{cm:WebView}"; Check: NeedsWebView
Filename: "{app}\canto.exe"; Description: "{cm:LaunchProgram,Canto}"; Flags: nowait postinstall skipifsilent
; After an update from inside Canto
Filename: "{app}\canto.exe"; Flags: nowait; Check: OpenAgain

[Code]
const
  WebViewKey = 'Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}';

function HasVersion(Root: Integer; Key: String): Boolean;
var
  Found: String;
begin
  Result := RegQueryStringValue(Root, Key, 'pv', Found) and (Found <> '') and (Found <> '0.0.0.0');
end;

function NeedsWebView: Boolean;
begin
  Result := not (HasVersion(HKLM, 'SOFTWARE\WOW6432Node\' + WebViewKey) or HasVersion(HKCU, 'Software\' + WebViewKey));
end;

function OpenAgain: Boolean;
begin
  Result := ExpandConstant('{param:OPEN|0}') = '1';
end;

{ Canto saves and leaves when it is asked to. An update is started by a Canto that is already leaving. }
procedure CloseCanto;
var
  Code, Waited: Integer;
begin
  if not CheckForMutexes('CantoIsRunning') then Exit;
  if FileExists(ExpandConstant('{app}\canto.exe')) then
    Exec(ExpandConstant('{app}\canto.exe'), '--quit', '', SW_HIDE, ewWaitUntilTerminated, Code);
  Waited := 0;
  while CheckForMutexes('CantoIsRunning') and (Waited < 8000) do begin
    Sleep(100);
    Waited := Waited + 100;
  end;
  if CheckForMutexes('CantoIsRunning') then
    Exec(ExpandConstant('{sys}\taskkill.exe'), '/F /IM canto.exe', '', SW_HIDE, ewWaitUntilTerminated, Code);
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  WizardForm.StatusLabel.Caption := CustomMessage('Closing');
  CloseCanto;
  Result := '';
end;

procedure CurUninstallStepChanged(Step: TUninstallStep);
begin
  if Step = usUninstall then CloseCanto;
  if Step <> usPostUninstall then Exit;
  RegDeleteValue(HKCU, 'Software\Microsoft\Windows\CurrentVersion\Run', 'Canto');
  if UninstallSilent or (MsgBox(CustomMessage('RemoveData'), mbConfirmation, MB_YESNO or MB_DEFBUTTON2) <> IDYES) then Exit;
  DelTree(ExpandConstant('{userappdata}\sleax\canto'), True, True, True);
  DelTree(ExpandConstant('{localappdata}\sleax\canto'), True, True, True);
  RemoveDir(ExpandConstant('{userappdata}\sleax'));
  RemoveDir(ExpandConstant('{localappdata}\sleax'));
end;

; Online installer: a small setup.exe that downloads the app, MariaDB (only if the PC has none),
; WinSW and the VC++ runtime, then registers the backend (and database) as Windows services.
; Build with packaging\build-online.ps1, which passes the version, payload URL and checksum.

#define MyAppName "eCuisine Mess"
#define MyAppExeName "ecuisine_mess.exe"
#define MyDataDir "{commonappdata}\eCuisine Mess"

#ifndef MyAppVersion
  #error Build with packaging\build-online.ps1
#endif

#define MariaDbName "mariadb-11.4.5-winx64"
#define MariaDbUrl "https://archive.mariadb.org/mariadb-11.4.5/winx64-packages/mariadb-11.4.5-winx64.zip"
#define MariaDbSha "b7c11d38657f16b837e68199d73670510aadb78f42dfa5d5fdea31a7aab342e3"
#define WinSwUrl "https://github.com/winsw/winsw/releases/download/v2.12.0/WinSW-x64.exe"
#define WinSwSha "010df61f3bc0bd81f5b1948884e15a48dff616b3287c859a5fc17ad34fd33fcc"
; Always the current release from Microsoft, so there is no fixed checksum.
#define VcUrl "https://aka.ms/vs/17/release/vc_redist.x64.exe"

[Setup]
; Same AppId as the offline full installer, so either one upgrades the other.
AppId={{9F58C8D2-4731-4FE9-9A08-C1B0367E7AA1}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher=eCuisine
AppPublisherURL=https://ecuisine.ae
DefaultDirName={autopf}\{#MyAppName}
DisableProgramGroupPage=yes
PrivilegesRequired=admin
ArchitecturesAllowed=x64
ArchitecturesInstallIn64BitMode=x64
MinVersion=10.0.17763
CloseApplications=yes
CloseApplicationsFilter=ecuisine_mess.exe,mess-api.exe
RestartApplications=no
ExtraDiskSpaceRequired=1073741824
OutputDir=dist\online
OutputBaseFilename=ecuisine_mess_online_setup_{#MyAppVersion}
SetupIconFile=..\ecuisine_mess\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#MyAppExeName}
WizardStyle=modern

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "tools\detect-mariadb.ps1"; Flags: dontcopy

[Icons]
Name: "{autoprograms}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:LaunchProgram,{#MyAppName}}"; Flags: nowait postinstall skipifsilent runasoriginaluser

; The downloaded files are unknown to Inno, so remove their folders explicitly.
[UninstallDelete]
Type: filesandordirs; Name: "{app}\data"
Type: filesandordirs; Name: "{app}\server"
Type: filesandordirs; Name: "{app}\mariadb"
Type: filesandordirs; Name: "{app}\tools"
Type: filesandordirs; Name: "{app}\sql"
Type: files; Name: "{app}\*.dll"
Type: files; Name: "{app}\{#MyAppExeName}"
Type: dirifempty; Name: "{app}"

[Code]
var
  ChoicePage: TInputOptionWizardPage;
  LoginPage: TInputQueryWizardPage;
  DownloadPage: TDownloadWizardPage;
  MariaFound, MariaRunning, IsUpgrade, HasOwnData, RemoveData: Boolean;
  MariaService, MariaBinDir, MariaPort: String;

function DataDir: String;
begin
  Result := ExpandConstant('{#MyDataDir}');
end;

procedure DetectMariaDb;
var
  Ini: String;
  ResultCode: Integer;
begin
  ExtractTemporaryFile('detect-mariadb.ps1');
  Ini := ExpandConstant('{tmp}\mariadb.ini');
  Exec('powershell.exe', '-NoProfile -ExecutionPolicy Bypass -File "' + ExpandConstant('{tmp}\detect-mariadb.ps1') +
    '" -OutFile "' + Ini + '"', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  MariaFound := GetIniString('mariadb', 'found', '0', Ini) = '1';
  MariaRunning := GetIniString('mariadb', 'running', '0', Ini) = '1';
  MariaService := GetIniString('mariadb', 'service', '', Ini);
  MariaBinDir := GetIniString('mariadb', 'bindir', '', Ini);
  MariaPort := GetIniString('mariadb', 'port', '3306', Ini);
end;

procedure InitializeWizard;
begin
  IsUpgrade := FileExists(DataDir + '\config.env');
  HasOwnData := DirExists(DataDir + '\mariadb-data\ecuisine_mess');
  DetectMariaDb;

  ChoicePage := CreateInputOptionPage(wpSelectTasks, 'Database', 'MariaDB is already installed on this PC',
    'Which database server should eCuisine Mess use?', True, False);
  ChoicePage.Add('Use the installed MariaDB (needs its administrator password)');
  ChoicePage.Add('Install a separate private copy for eCuisine Mess');
  ChoicePage.SelectedValueIndex := 0;

  LoginPage := CreateInputQueryPage(ChoicePage.ID, 'Database', 'MariaDB administrator sign-in',
    'Used once to create the eCuisine Mess database. It is not saved.');
  LoginPage.Add('User name:', False);
  LoginPage.Add('Password:', True);
  LoginPage.Values[0] := 'root';

  DownloadPage := CreateDownloadPage('Downloading', 'Setup is downloading the required files.', nil);
end;

function UseExisting: Boolean;
begin
  if HasOwnData then
    Result := False
  else if IsUpgrade then
    Result := MariaFound
  else
    Result := MariaFound and (ChoicePage.SelectedValueIndex = 0);
end;

function ShouldSkipPage(PageID: Integer): Boolean;
begin
  Result := False;
  if PageID = ChoicePage.ID then
    Result := IsUpgrade or HasOwnData or not MariaFound;
  if PageID = LoginPage.ID then
    Result := IsUpgrade or not UseExisting;
end;

function NextButtonClick(CurPageID: Integer): Boolean;
begin
  Result := True;
  if (CurPageID = ChoicePage.ID) and UseExisting and not MariaRunning then
  begin
    MsgBox('The MariaDB service "' + MariaService + '" is stopped. Start it and run setup again, or choose a private copy.', mbError, MB_OK);
    Result := False;
  end;
  if (CurPageID = LoginPage.ID) and (Trim(LoginPage.Values[0]) = '') then
  begin
    MsgBox('Enter the administrator user name.', mbError, MB_OK);
    Result := False;
  end;
  if CurPageID <> wpReady then
    Exit;

  { An earlier install used a server we can no longer see: never start over with an empty database. }
  if IsUpgrade and not HasOwnData and not (MariaFound and MariaRunning) then
  begin
    MsgBox('eCuisine Mess was set up on this PC before, but its database server is not running or was not found. Start MariaDB and run setup again.', mbError, MB_OK);
    Result := False;
    Exit;
  end;

  DownloadPage.Clear;
  DownloadPage.Add('{#PayloadUrl}', 'payload.zip', '{#PayloadSha}');
  DownloadPage.Add('{#WinSwUrl}', 'winsw.exe', '{#WinSwSha}');
  DownloadPage.Add('{#VcUrl}', 'vc_redist.x64.exe', '');
  if not UseExisting and not FileExists(ExpandConstant('{app}\mariadb\bin\mariadbd.exe')) then
    DownloadPage.Add('{#MariaDbUrl}', 'mariadb.zip', '{#MariaDbSha}');
  DownloadPage.Show;
  try
    try
      DownloadPage.Download;
    except
      if not DownloadPage.AbortedByUser then
        SuppressibleMsgBox('Download failed: ' + AddPeriod(GetExceptionMessage) + #13#10 + 'Check the internet connection and try again.', mbCriticalError, MB_OK, IDOK);
      Result := False;
    end;
  finally
    DownloadPage.Hide;
  end;
end;

function Unzip(Zip, Target, Extra: String): Boolean;
var
  ResultCode: Integer;
begin
  Result := ForceDirectories(Target) and
    Exec(ExpandConstant('{sys}\tar.exe'), '-xf "' + Zip + '" -C "' + Target + '" ' + Extra, '', SW_HIDE, ewWaitUntilTerminated, ResultCode) and
    (ResultCode = 0);
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  ResultCode: Integer;
  App, Maria: String;
begin
  Result := '';
  { net stop waits until the service has really stopped, so its files can be replaced. }
  Exec('net.exe', 'stop EcuisineMessApi', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Exec('net.exe', 'stop EcuisineMessDb', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);

  App := ExpandConstant('{app}');
  if not Unzip(ExpandConstant('{tmp}\payload.zip'), App, '') then
  begin
    Result := 'Could not unpack the application files.';
    Exit;
  end;

  Maria := ExpandConstant('{tmp}\mariadb.zip');
  if FileExists(Maria) then
    if not Unzip(Maria, App + '\mariadb', '--strip-components=1 {#MariaDbName}/bin {#MariaDbName}/lib {#MariaDbName}/share') then
    begin
      Result := 'Could not unpack MariaDB.';
      Exit;
    end;

  if not FileCopy(ExpandConstant('{tmp}\winsw.exe'), App + '\server\EcuisineMessApi.exe', False) then
    Result := 'Could not copy the service wrapper.';
  if (Result = '') and not UseExisting then
    if not FileCopy(ExpandConstant('{tmp}\winsw.exe'), App + '\mariadb\EcuisineMessDb.exe', False) then
      Result := 'Could not copy the database service wrapper.';

  ForceDirectories(DataDir + '\sql');
  if (Result = '') and not (FileCopy(App + '\sql\schema.sql', DataDir + '\sql\schema.sql', False) and
    FileCopy(App + '\sql\seed.sql', DataDir + '\sql\seed.sql', False)) then
    Result := 'Could not copy the database scripts.';
end;

procedure InstallServices;
var
  ResultCode: Integer;
  Args, AdminFile: String;
  Login: TArrayOfString;
begin
  if not Exec(ExpandConstant('{tmp}\vc_redist.x64.exe'), '/install /quiet /norestart', '', SW_HIDE, ewWaitUntilTerminated, ResultCode) then
    Log('Could not run the VC++ redistributable')
  else
    Log('VC++ redistributable exit code ' + IntToStr(ResultCode));

  Args := '-NoProfile -ExecutionPolicy Bypass -File "' + ExpandConstant('{app}\tools\install-services.ps1') +
    '" -AppDir "' + ExpandConstant('{app}') + '" -DataDir "' + DataDir + '"';
  AdminFile := '';
  if UseExisting then
  begin
    Args := Args + ' -DbMode Existing -ExistingBinDir "' + MariaBinDir + '" -ExistingService "' + MariaService + '" -ExistingPort ' + MariaPort;
    if not IsUpgrade then
    begin
      AdminFile := ExpandConstant('{tmp}\dbadmin.txt');
      SetArrayLength(Login, 2);
      Login[0] := Trim(LoginPage.Values[0]);
      Login[1] := LoginPage.Values[1];
      SaveStringsToUTF8File(AdminFile, Login, False);
      Args := Args + ' -AdminFile "' + AdminFile + '"';
    end;
  end
  else
    Args := Args + ' -AutoPort';

  if not Exec('powershell.exe', Args, '', SW_HIDE, ewWaitUntilTerminated, ResultCode) then
    MsgBox('Could not run the service setup script: ' + SysErrorMessage(ResultCode), mbError, MB_OK)
  else if ResultCode <> 0 then
    MsgBox('The mess services did not start (exit code ' + IntToStr(ResultCode) + ').' + #13#10 +
      'Details: ' + DataDir + '\logs\install.log', mbError, MB_OK);
  if AdminFile <> '' then
    DeleteFile(AdminFile);
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then
    InstallServices;
end;

function InitializeUninstall: Boolean;
begin
  Result := True;
  RemoveData := MsgBox('Also delete the mess settings, member photos and the private database, if one was installed?',
    mbConfirmation, MB_YESNO or MB_DEFBUTTON2) = IDYES;
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  ResultCode: Integer;
  Args: String;
begin
  if CurUninstallStep <> usUninstall then
    Exit;
  Args := '-NoProfile -ExecutionPolicy Bypass -File "' + ExpandConstant('{app}\tools\uninstall-services.ps1') +
    '" -AppDir "' + ExpandConstant('{app}') + '" -DataDir "' + DataDir + '"';
  if RemoveData then
    Args := Args + ' -RemoveData';
  Exec('powershell.exe', Args, '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
end;

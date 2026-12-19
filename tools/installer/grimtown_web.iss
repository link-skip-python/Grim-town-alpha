; The small Grimtown Setup: fetches the game from the private repo grimtown-download while it installs.
; Build it with build_web.py, which scrambles the key (download_key.txt, ignored by git) and passes it in.
; The key is a GitHub token that can only READ that one repo; see build_web.py for why it must stay that way.
#define Version "1.0.0"
#define Repo "link-skip-python/grimtown-download"
[Setup]
AppId={{6E0B3C52-9A57-4E0F-8F0B-6B1C2D7A41D3}
AppName=Grimtown
AppVersion={#Version}
AppVerName=Grimtown {#Version}
VersionInfoVersion={#Version}
DefaultDirName={autopf}\Grimtown
DisableProgramGroupPage=yes
DisableDirPage=no
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
LicenseFile=before.txt
SetupIconFile=grimtown.ico
UninstallDisplayIcon={app}\grimtown.ico
OutputDir={#Out}
OutputBaseFilename={#Name}
WizardStyle=modern
Compression=lzma2/max
SolidCompression=yes
ArchiveExtraction=enhanced/nopassword
[Messages]
WizardLicense=Adults only
LicenseLabel=Please read this before you install Grimtown.
LicenseLabel3=
LicenseAccepted=I am 18 or older and I &accept
LicenseNotAccepted=I do &not accept
[Tasks]
Name: desktop; Description: "Put a shortcut on the desktop"
Name: tunnel; Description: "Also get Cloudflare's cloudflared, to HOST games for friends on other networks (not needed to join them)"; Flags: unchecked; Check: HasWinget
[Files]
Source: "{tmp}\grimtown.7z"; DestDir: "{app}"; ExternalSize: {#Size}; Flags: external extractarchive recursesubdirs ignoreversion
Source: "grimtown.ico"; DestDir: "{app}"; Flags: ignoreversion
[Icons]
Name: "{autoprograms}\Grimtown"; Filename: "{app}\Grimtown.exe"; WorkingDir: "{app}"; IconFilename: "{app}\grimtown.ico"
Name: "{autodesktop}\Grimtown"; Filename: "{app}\Grimtown.exe"; WorkingDir: "{app}"; IconFilename: "{app}\grimtown.ico"; Tasks: desktop
[Run]
Filename: "{localappdata}\Microsoft\WindowsApps\winget.exe"; Parameters: "install --id Cloudflare.cloudflared -e --accept-source-agreements --accept-package-agreements"; StatusMsg: "Getting cloudflared from Cloudflare..."; Tasks: tunnel
Filename: "{app}\Grimtown.exe"; Description: "Play Grimtown now"; WorkingDir: "{app}"; Flags: nowait postinstall skipifsilent
[Code]
var
  Page: TDownloadWizardPage;

function HasWinget: Boolean;
begin
  Result := FileExists(ExpandConstant('{localappdata}\Microsoft\WindowsApps\winget.exe'));
end;

procedure InitializeWizard;
begin
  Page := CreateDownloadPage('Downloading Grimtown', 'About 740 MB. This can take a while.', nil);
end;

{ Undoes what build_web.py did. }
function Unscrambled: String;
var
  I: Integer;
  Block, Cipher: String;
begin
  Result := '';
  Cipher := '{#Cipher}';
  for I := 0 to Length(Cipher) div 2 - 1 do
  begin
    if I mod 32 = 0 then
      Block := GetSHA256OfString('{#Salt}' + IntToStr(I div 32) + '{#Sha}');
    Result := Result + Chr(StrToInt('$' + Copy(Cipher, I * 2 + 1, 2)) xor StrToInt('$' + Copy(Block, (I mod 32) * 2 + 1, 2)));
  end;
end;

{ GitHub answers the key with a short-lived address for the file. The key goes to GitHub only, never to that address. }
function FileAddress: String;
var
  Web: Variant;
begin
  Web := CreateOleObject('WinHttp.WinHttpRequest.5.1');
  Web.Option(6) := False;
  Web.Open('GET', 'https://api.github.com/repos/{#Repo}/releases/assets/{#Asset}', False);
  Web.SetRequestHeader('Authorization', 'Bearer ' + Unscrambled);
  Web.SetRequestHeader('Accept', 'application/octet-stream');
  Web.SetRequestHeader('User-Agent', 'Grimtown-Setup');
  Web.Send('');
  if Web.Status <> 302 then
    RaiseException('GitHub did not hand over the game (answer ' + IntToStr(Web.Status) + '). Ask for a newer installer.');
  Result := Web.GetResponseHeader('Location');
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  Result := '';
  Page.Clear;
  Page.Show;
  try
    try
      Page.Add(FileAddress, 'grimtown.7z', '{#Sha}');
      Page.Download;
    except
      if Page.AbortedByUser then
        Result := 'The download was stopped.'
      else
        Result := 'Grimtown could not be downloaded. Check your internet connection and try again.' + #13#10#13#10 + GetExceptionMessage;
    end;
  finally
    Page.Hide;
  end;
end;

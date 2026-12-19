; Grimtown Setup: one .exe that installs the game for the current user, with shortcuts and an uninstaller.
;   ISCC /DSource=<folder with Grimtown.exe> /DOut=<folder> /DName=<file name> grimtown.iss
; Never from a folder with music/ or Discord's secret in it: those are left out here as well.
#define Version "1.0.0"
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
Compression=lzma2/fast
LZMAUseSeparateProcess=yes
LZMANumBlockThreads=4
SolidCompression=no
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
Source: "{#Source}\*"; DestDir: "{app}"; Excludes: "\music,*secret*,*.zip,*.tmp"; Flags: ignoreversion recursesubdirs
Source: "grimtown.ico"; DestDir: "{app}"; Flags: ignoreversion
[Icons]
Name: "{autoprograms}\Grimtown"; Filename: "{app}\Grimtown.exe"; WorkingDir: "{app}"; IconFilename: "{app}\grimtown.ico"
Name: "{autodesktop}\Grimtown"; Filename: "{app}\Grimtown.exe"; WorkingDir: "{app}"; IconFilename: "{app}\grimtown.ico"; Tasks: desktop
[Run]
Filename: "{localappdata}\Microsoft\WindowsApps\winget.exe"; Parameters: "install --id Cloudflare.cloudflared -e --accept-source-agreements --accept-package-agreements"; StatusMsg: "Getting cloudflared from Cloudflare..."; Tasks: tunnel
Filename: "{app}\Grimtown.exe"; Description: "Play Grimtown now"; WorkingDir: "{app}"; Flags: nowait postinstall skipifsilent
[Code]
function HasWinget: Boolean;
begin
  Result := FileExists(ExpandConstant('{localappdata}\Microsoft\WindowsApps\winget.exe'));
end;

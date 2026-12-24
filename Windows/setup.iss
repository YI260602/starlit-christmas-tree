#define AppName "Starlit Christmas Tree"
#define AppVersion "2.0.0-preview"
#ifndef PublishDir
  #error PublishDir must point to the self-contained Windows publish folder
#endif
#ifndef BootstrapperFile
  #error BootstrapperFile must point to the Microsoft-signed WebView2 installer
#endif
[Setup]
AppId={{4F5A1C32-4CD0-49A7-B9D0-5F4F5D2EB3E0}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher=Vega
AppPublisherURL=https://github.com/YI260602/starlit-christmas-tree
DefaultDirName={localappdata}\Programs\StarlitChristmasTree
DefaultGroupName=星雪之树
UninstallDisplayIcon={app}\StarlitChristmasTree.exe
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.17763
Compression=lzma2/ultra64
SolidCompression=yes
WizardStyle=modern
OutputDir={#SourcePath}\..\dist\windows
OutputBaseFilename=StarlitChristmasTree-Windows-x64-Setup-preview-unsigned
SetupIconFile={#SourcePath}\tree.ico
LicenseFile={#SourcePath}\..\LICENSE.md
DisableProgramGroupPage=yes
CloseApplications=yes
RestartApplications=no

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "创建桌面快捷方式 / Create desktop shortcut"; Flags: unchecked

[Files]
Source: "{#PublishDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "{#BootstrapperFile}"; DestName: "MicrosoftEdgeWebview2Setup.exe"; Flags: dontcopy

[Icons]
Name: "{userprograms}\星雪之树"; Filename: "{app}\StarlitChristmasTree.exe"
Name: "{userdesktop}\星雪之树"; Filename: "{app}\StarlitChristmasTree.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\StarlitChristmasTree.exe"; Description: "打开星雪之树 / Launch Starlit Christmas Tree"; Flags: nowait postinstall skipifsilent

[Code]
const
  RuntimeKey = 'SOFTWARE\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}';

function ValidRuntimeVersion(const Version: String): Boolean;
begin
  Result := (Version <> '') and (Version <> '0.0.0.0');
end;

function HasWebView2Runtime(): Boolean;
var Version: String;
begin
  Result := (RegQueryStringValue(HKLM32, RuntimeKey, 'pv', Version) and ValidRuntimeVersion(Version)) or
            (RegQueryStringValue(HKCU, RuntimeKey, 'pv', Version) and ValidRuntimeVersion(Version));
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var Status: Integer;
begin
  Result := '';
  if HasWebView2Runtime() then exit;
  if WizardSilent then begin
    Result := 'Microsoft Edge WebView2 Runtime must be installed first.';
    exit;
  end;
  if MsgBox('运行星雪之树需要 Microsoft Edge WebView2 Runtime（微软免费组件）。现在从微软安装吗？' + #13#10 +
    'This free Microsoft runtime is required. Install it now from Microsoft?', mbConfirmation, MB_YESNO) <> IDYES then begin
    Result := '请先从微软官方网站安装 WebView2 Runtime，再继续安装。 / Install the WebView2 Runtime first.';
    exit;
  end;
  ExtractTemporaryFile('MicrosoftEdgeWebview2Setup.exe');
  if not Exec(ExpandConstant('{tmp}\MicrosoftEdgeWebview2Setup.exe'), '/silent /install', '', SW_HIDE, ewWaitUntilTerminated, Status) then begin
    Result := '无法启动 Microsoft WebView2 安装程序。 / Could not launch the Microsoft WebView2 installer.';
    exit;
  end;
  if not HasWebView2Runtime() then
    Result := 'WebView2 Runtime 安装没有成功。请检查网络连接，安装微软官方 Runtime 后再试。 / WebView2 Runtime setup failed; install it from Microsoft and try again.';
end;

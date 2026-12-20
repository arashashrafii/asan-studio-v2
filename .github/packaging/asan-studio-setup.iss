; Asan Studio Windows installer (Inno Setup 6).
;
; Compile (from the repository root, on the GitHub windows-latest runner):
;   ISCC.exe /DSourceDir=<abs path to build/windows/x64/runner/Release> ^
;            /DOutputDir=<abs path to release-artifacts>               ^
;            /DMyAppVersion=<version>                                  ^
;            .github\packaging\asan-studio-setup.iss
;
; SourceDir is the Flutter Windows release folder: it must contain
; asan_studio.exe with asan_hugo.dll beside it (the FFI loader opens the DLL
; relative to the executable), flutter_windows.dll, and the data\ folder.
; Everything in SourceDir is installed verbatim under {app}.

#ifndef SourceDir
  #error SourceDir must be passed: ISCC /DSourceDir=...
#endif
#ifndef OutputDir
  #error OutputDir must be passed: ISCC /DOutputDir=...
#endif
#ifndef MyAppVersion
  #define MyAppVersion "0.0.0"
#endif

#define MyAppName "Asan Studio"
#define MyAppExeName "asan_studio.exe"

[Setup]
AppId={{9E7C2B4A-5D31-4E8F-9A27-3C6B1D84F205}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher=Asan Studio
; Per-user install (no elevation): lands in
; %LOCALAPPDATA%\Programs\Asan Studio with Start-menu shortcuts and a
; standard per-user uninstaller (Apps & features / Uninstall entry).
PrivilegesRequired=lowest
DefaultDirName={localappdata}\Programs\Asan Studio
DefaultGroupName=Asan Studio
DisableProgramGroupPage=yes
DisableDirPage=auto
OutputDir={#OutputDir}
OutputBaseFilename=Asan-Studio-Setup-{#MyAppVersion}-x64
SetupIconFile=..\..\apps\admin_flutter\windows\runner\resources\app_icon.ico
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
UninstallDisplayIcon={app}\{#MyAppExeName}
CloseApplications=force

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\Asan Studio"; Filename: "{app}\{#MyAppExeName}"
Name: "{autodesktop}\Asan Studio"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:LaunchProgram,{#MyAppName}}"; Flags: nowait postinstall skipifsilent

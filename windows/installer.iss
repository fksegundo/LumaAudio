#ifndef AppVersion
  #define AppVersion "2.0.0"
#endif

[Setup]
AppId={{B7A3F6E2-91C4-4A28-9E12-4A9E52F0C81D}
AppName=LumaAudio
AppVersion={#AppVersion}
AppPublisher=LumaAudio
AppPublisherURL=https://fksegundo.github.io/LumaAudio/
AppSupportURL=https://github.com/fksegundo/LumaAudio/issues
DefaultDirName={autopf}\LumaAudio
DefaultGroupName=LumaAudio
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
DisableProgramGroupPage=yes
OutputDir=..\windows-assets
OutputBaseFilename=LumaAudio-v{#AppVersion}-windows-x64-setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
SetupIconFile=runner\resources\app_icon.ico
UninstallDisplayIcon={app}\luma_audio.exe

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"
Name: "brazilianportuguese"; MessagesFile: "compiler:Languages\BrazilianPortuguese.isl"
Name: "spanish"; MessagesFile: "compiler:Languages\Spanish.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\LumaAudio"; Filename: "{app}\luma_audio.exe"
Name: "{autodesktop}\LumaAudio"; Filename: "{app}\luma_audio.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\luma_audio.exe"; Description: "{cm:LaunchProgram,LumaAudio}"; Flags: nowait postinstall skipifsilent

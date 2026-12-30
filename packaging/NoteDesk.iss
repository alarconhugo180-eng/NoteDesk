[Setup]
AppId=NoteDesk.Windows.A3CB4D1D
AppName=NoteDesk
AppVersion=0.3.2
VersionInfoVersion=0.3.2.0
DefaultDirName={localappdata}\Programs\NoteDesk
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=lowest
DisableProgramGroupPage=yes
WizardStyle=modern
UninstallDisplayIcon={app}\note_desk.exe
SetupIconFile=..\windows\runner\resources\app_icon.ico
OutputDir=..
OutputBaseFilename=NoteDesk-Setup
Compression=lzma2
SolidCompression=yes

[Tasks]
Name: "desktop"; Description: "Create a desktop shortcut for NoteDesk"; GroupDescription: "Shortcuts:"

[Files]
Source: "..\LICENSE"; DestDir: "{app}"; DestName: "LICENSE.txt"; Flags: ignoreversion
Source: "..\build\windows\x64\runner\Release\note_desk.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\build\windows\x64\runner\Release\flutter_windows.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\build\windows\x64\runner\Release\data\*"; DestDir: "{app}\data"; Flags: recursesubdirs ignoreversion

[Icons]
Name: "{userprograms}\NoteDesk"; Filename: "{app}\note_desk.exe"
Name: "{userdesktop}\NoteDesk"; Filename: "{app}\note_desk.exe"; Tasks: desktop

[Run]
Filename: "{app}\note_desk.exe"; Description: "Launch NoteDesk after installation"; Flags: postinstall nowait skipifsilent

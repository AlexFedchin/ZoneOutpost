; Zone Outpost installer (Inno Setup 6.7). Built by dev/release/build.ps1:
;   ISCC /DVersion=1.0.0 /DStage=<exported game> /DArt=<artwork> /DOut=<folder> installer.iss
; Installs for the current user only (no admin prompt), so the game can write
; its logs next to itself. Split into pieces under 2 GB for GitHub releases.

#ifndef Version
  #define Version "1.0.0"
#endif

[Setup]
AppId={{6E2B3C1A-5F0D-4C7B-9A11-20B5E0D0A7F3}
AppName=Zone Outpost
AppVersion={#Version}
AppVerName=Zone Outpost {#Version}
AppPublisher=Zone Outpost
VersionInfoVersion={#Version}
DefaultDirName={autopf}\Zone Outpost
DefaultGroupName=Zone Outpost
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
OutputDir={#Out}
OutputBaseFilename=ZoneOutpost-{#Version}-Setup
SetupIconFile={#Icon}
UninstallDisplayIcon={app}\ZoneOutpost.exe
UninstallDisplayName=Zone Outpost
WizardStyle=modern dark
WizardImageFile={#Art}\wizard.bmp
WizardSmallImageFile={#Art}\small.bmp
WizardImageStretch=yes
WizardSizePercent=110
Compression=lzma2/fast
SolidCompression=no
LZMANumBlockThreads=8
DiskSpanning=yes
DiskSliceSize=1990000000
ReserveBytes=0
SetupLogging=yes

[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"
Name: "ru"; MessagesFile: "compiler:Languages\Russian.isl"

[CustomMessages]
en.Game=Zone Outpost
ru.Game=Зона. Аванпост
en.Brain=Stalkers who talk back: a local AI writes their remarks (2.4 GB; a graphics card with 4 GB or more)
ru.Brain=Живые разговоры: сталкерам пишет реплики локальная нейросеть (2,4 ГБ; видеокарта от 4 ГБ)
en.Full=Full installation
ru.Full=Полная установка
en.Lite=Without the AI (written lines only)
ru.Lite=Без нейросети (только готовые реплики)
en.Welcome=Hold the fence. Live till morning.%n%nA first-person survival shooter in an abandoned microdistrict of the Chernobyl Exclusion Zone. By day, scavenge and trade. By night, hold the outpost.%n%nSetup will install Zone Outpost {#Version}. It needs about 2 GB of disk space, or 4.5 GB with the AI.
ru.Welcome=Держи забор. Доживи до утра.%n%nШутер на выживание от первого лица в заброшенном микрорайоне Зоны отчуждения. Днём — вылазки и торговля, ночью — оборона аванпоста.%n%nБудет установлена «Зона. Аванпост» {#Version}. Нужно около 2 ГБ на диске, или 4,5 ГБ с нейросетью.
en.Play=Play Zone Outpost now
ru.Play=Запустить игру
en.Logs=Game logs and reports
ru.Logs=Журналы и отчёты игры

[Messages]
en.WelcomeLabel1=Zone Outpost
ru.WelcomeLabel1=Зона. Аванпост

[Types]
Name: "full"; Description: "{cm:Full}"
Name: "lite"; Description: "{cm:Lite}"

[Components]
Name: "game"; Description: "{cm:Game}"; Types: full lite; Flags: fixed
Name: "brain"; Description: "{cm:Brain}"; Types: full

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "{#Stage}\ZoneOutpost.exe"; DestDir: "{app}"; Components: game; Flags: ignoreversion
Source: "{#Stage}\Play.exe"; DestDir: "{app}"; Components: game; Flags: ignoreversion
Source: "{#Stage}\ZoneOutpost.pck"; DestDir: "{app}"; Components: game; Flags: ignoreversion
Source: "{#Stage}\*.dll"; DestDir: "{app}"; Components: game; Flags: ignoreversion
Source: "{#Stage}\Credits.txt"; DestDir: "{app}"; Components: game; Flags: ignoreversion
Source: "{#Stage}\ReadMe.txt"; DestDir: "{app}"; Components: game; Flags: ignoreversion isreadme
Source: "{#Stage}\llm\*"; DestDir: "{app}\llm"; Components: brain; Flags: ignoreversion recursesubdirs nocompression

[Dirs]
Name: "{app}\logs"

[Icons]
Name: "{group}\Zone Outpost"; Filename: "{app}\Play.exe"; IconFilename: "{app}\ZoneOutpost.exe"
Name: "{group}\{cm:Logs}"; Filename: "{app}\logs"
Name: "{group}\{cm:UninstallProgram,Zone Outpost}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\Zone Outpost"; Filename: "{app}\Play.exe"; IconFilename: "{app}\ZoneOutpost.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\Play.exe"; Description: "{cm:Play}"; Flags: nowait postinstall skipifsilent

[InstallDelete]
; an older version's AI files, if this one is installed without them
Type: filesandordirs; Name: "{app}\llm"; Components: not brain

[UninstallRun]
Filename: "{sys}\taskkill.exe"; Parameters: "/f /im llama-server.exe"; Flags: runhidden; RunOnceId: "StopLLM"

[UninstallDelete]
Type: filesandordirs; Name: "{app}\logs"
Type: filesandordirs; Name: "{app}\llm"

[Code]
procedure InitializeWizard;
begin
  WizardForm.WelcomeLabel2.Caption := CustomMessage('Welcome');
end;

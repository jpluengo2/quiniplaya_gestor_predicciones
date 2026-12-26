; Script de instalador Inno Setup 6 para La Quiniplaya: Gestor de Predicciones v2.0.0
; Compilar con:
;   ISCC.exe windows\installer\la_quiniplaya.iss

#define MyAppName "La Quiniplaya — Gestor de Predicciones"
#define MyAppVersion "2.0.0"
#define MyAppPublisher "La Quiniplaya"
#define MyAppExeName "La_Quiniplaya_Gestor_de_Predicciones.exe"
#define MyReleaseDir "..\..\build\windows\x64\runner\Release"

[Setup]
AppId={{D9A4E1B7-7C32-4F5A-8B29-3E71A9C6F201}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppVerName={#MyAppName} {#MyAppVersion}
AppPublisher={#MyAppPublisher}
DefaultDirName={autopf}\La_Quiniplaya_Gestor_de_Predicciones
DefaultGroupName={#MyAppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
OutputDir=..\..\dist\windows
OutputBaseFilename=La_Quiniplaya_Gestor_de_Predicciones_Setup_v{#MyAppVersion}
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#MyAppExeName}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible

[Languages]
Name: "spanish"; MessagesFile: "compiler:Languages\Spanish.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Dirs]
; Estructura cronológica de las 6 carpetas del repositorio local (v2.0.0)
Name: "{app}\repositorio_quiniplaya"; Permissions: users-modify
Name: "{app}\repositorio_quiniplaya\01_jornadas"; Permissions: users-modify
Name: "{app}\repositorio_quiniplaya\02_predicciones"; Permissions: users-modify
Name: "{app}\repositorio_quiniplaya\03_reducciones"; Permissions: users-modify
Name: "{app}\repositorio_quiniplaya\04_oficial"; Permissions: users-modify
Name: "{app}\repositorio_quiniplaya\05_resultados"; Permissions: users-modify
Name: "{app}\repositorio_quiniplaya\06_auditoria"; Permissions: users-modify

[Files]
Source: "{#MyReleaseDir}\{#MyAppExeName}"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#MyReleaseDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "..\..\README.md"; DestDir: "{app}\docs"; Flags: ignoreversion
Source: "..\..\docs\*"; DestDir: "{app}\docs"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{group}\Repositorio Local (repositorio_quiniplaya)"; Filename: "{app}\repositorio_quiniplaya"
Name: "{group}\Documentación Técnica"; Filename: "{app}\docs"
Name: "{group}\Desinstalar {#MyAppName}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:LaunchProgram,{#StringChange(MyAppName, '&', '&&')}}"; Flags: nowait postinstall skipifsilent

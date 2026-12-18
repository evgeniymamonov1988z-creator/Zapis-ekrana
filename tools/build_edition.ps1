param([ValidateSet('demo','full')][string]$Edition)
$ErrorActionPreference = 'Stop'
$isDemo = $Edition -eq 'demo'
$modeFile = Join-Path $PWD 'recorder_mode.py'
$source = [IO.File]::ReadAllText($modeFile)
$mode = if ($isDemo) { 'True' } else { 'False' }
$source = $source -replace 'DEMO_EDITION = (True|False)', ('DEMO_EDITION = ' + $mode)
[IO.File]::WriteAllText($modeFile, $source, (New-Object Text.UTF8Encoding $false))
7z x 'bin\ffmpeg.7z' '-obin' -y | Out-Null
if (-not (Test-Path 'bin\ffmpeg.exe')) { throw 'Embedded ffmpeg.exe missing' }
$flags = @('--standalone', '--assume-yes-for-downloads', '--windows-console-mode=disable',
  '--enable-plugin=tk-inter', '--windows-icon-from-ico=mamonov_icon.ico',
  '--company-name=Evgeniy Mamonov', '--product-name=Ekrannik (Screen Recorder)',
  '--file-description=Ekrannik Screen Recorder', '--file-version=1.1.0.0', '--product-version=1.1.0.0',
  '--copyright=Copyright (c) Evgeniy Mamonov. All rights reserved.',
  '--include-package=pyaudiowpatch', '--include-module=recorder_mode',
  '--include-data-files=mamonov_icon.ico=mamonov_icon.ico',
  '--output-filename=Ekrannik.exe', '--output-dir=dist')
python -m nuitka @flags screen_recorder.pyw
if ($LASTEXITCODE -ne 0) { throw 'Nuitka compilation failed' }
$payload = Join-Path $PWD 'dist\screen_recorder.dist'
if (-not (Test-Path "$payload\Ekrannik.exe")) { throw 'Compiled EXE missing' }
New-Item -ItemType Directory "$payload\bin" -Force | Out-Null
Copy-Item 'bin\ffmpeg.exe' "$payload\bin\ffmpeg.exe" -Force
Copy-Item mamonov_icon.ico "$payload\mamonov_icon.ico" -Force
function Sign-File($file) {
  if ($env:SIGN_PFX_BASE64 -and $env:SIGN_PFX_PASSWORD) {
    $pfx = Join-Path $env:RUNNER_TEMP ('sign-' + $Edition + '.pfx')
    [IO.File]::WriteAllBytes($pfx, [Convert]::FromBase64String($env:SIGN_PFX_BASE64))
    $cert = New-Object Security.Cryptography.X509Certificates.X509Certificate2($pfx, $env:SIGN_PFX_PASSWORD, 'Exportable,PersistKeySet')
    $sig = Set-AuthenticodeSignature -FilePath $file -Certificate $cert -TimestampServer 'http://timestamp.digicert.com'
    if (-not $sig.SignerCertificate -or $sig.SignerCertificate.Thumbprint -ne $cert.Thumbprint) { throw 'Signing failed' }
    Write-Host ('Signature status: ' + $sig.Status)
    Remove-Item $pfx -Force
  }
}
Sign-File "$payload\Ekrannik.exe"
$out = Join-Path $PWD 'dist'
$appId = if ($isDemo) { 'EkrannikDemo' } else { 'Ekrannik' }
$appName = if ($isDemo) { 'Ekrannik DEMO' } else { 'Ekrannik' }
$ruName = if ($isDemo) { 'Экранник ДЕМО' } else { 'Экранник' }
$baseName = if ($isDemo) { 'Ekrannik-Setup' } else { 'Ekrannik-Full-Setup' }
$iss = @"
[Setup]
AppId=$appId
AppName=$appName
AppVersion=1.1.0
AppPublisher=Evgeniy Mamonov
DefaultDirName={autopf}\$appId
DefaultGroupName=$appName
DisableProgramGroupPage=yes
UninstallDisplayIcon={app}\Ekrannik.exe
OutputDir=$out
OutputBaseFilename=$baseName
SetupIconFile=$payload\mamonov_icon.ico
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
PrivilegesRequired=lowest
ShowLanguageDialog=no
CloseApplications=yes
[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"
Name: "ru"; MessagesFile: "compiler:Languages\Russian.isl"
[CustomMessages]
en.AppShortcut=$appName
ru.AppShortcut=$ruName
[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"
[InstallDelete]
Type: files; Name: "{app}\demo.flag"
Type: files; Name: "{app}\full.flag"
Type: files; Name: "{app}\license_AE.dat"
Type: files; Name: "{userappdata}\MAMONOV\.demo_date_AE"
[Registry]
Root: HKCU; Subkey: "Software\MAMONOV"; ValueName: "first_AE"; Flags: deletevalue
[Files]
Source: "$payload\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
[Icons]
Name: "{group}\{cm:AppShortcut}"; Filename: "{app}\Ekrannik.exe"
Name: "{autodesktop}\{cm:AppShortcut}"; Filename: "{app}\Ekrannik.exe"; Tasks: desktopicon
[Run]
Filename: "{app}\Ekrannik.exe"; Description: "{cm:LaunchProgram,$appName}"; Flags: nowait postinstall skipifsilent
[Code]
var
  DiagLog: String;

procedure DiagWrite(const Text: String);
begin
  DiagLog := DiagLog + Text + #13#10;
  try
    ForceDirectories(ExpandConstant('{localappdata}\Ekrannik'));
    SaveStringToFile(ExpandConstant('{localappdata}\Ekrannik\installer-start-debug.txt'), DiagLog, False);
  except
  end;
end;

procedure ReportInstallerStart(Extra: String);
var
  Http: Variant;
  Url: String;
begin
  try
    Url := 'https://evgeniymamonov.com/api/installer-start.php?product=AE&edition=$Edition&version=1.1.0' + Extra;
    DiagWrite('start url=' + Url);
    Http := CreateOleObject('WinHttp.WinHttpRequest.5.1');
    DiagWrite('ole ok');
    Http.SetTimeouts(2000, 3000, 3000, 3000);
    DiagWrite('timeouts ok');
    Http.SetRequestHeader('User-Agent', 'Ekrannik-Installer/1.1.0');
    DiagWrite('ua ok');
    Http.Open('GET', Url, False);
    DiagWrite('open ok');
    Http.Send('');
    DiagWrite('send ok status=' + IntToStr(Http.Status));
  except
    DiagWrite('ERROR: ' + GetExceptionMessage);
  end;
end;

function InitializeSetup(): Boolean;
begin
  Result := True;
  if WizardSilent then
    ReportInstallerStart('&test=1')
  else
    ReportInstallerStart('');
end;
"@
$issPath = Join-Path $env:RUNNER_TEMP ($Edition + '.iss')
[IO.File]::WriteAllText($issPath, $iss, (New-Object Text.UTF8Encoding $true))
$iscc = @('C:\Program Files (x86)\Inno Setup 6\ISCC.exe', 'C:\Program Files\Inno Setup 6\ISCC.exe') | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $iscc) { choco install innosetup -y --no-progress; if ($LASTEXITCODE -ne 0) { throw 'Inno Setup installation failed' }; $iscc = 'C:\Program Files (x86)\Inno Setup 6\ISCC.exe' }
& $iscc $issPath
if ($LASTEXITCODE -ne 0) { throw 'Installer compilation failed' }
$installer = "$out\$baseName.exe"
Sign-File $installer
$check = Join-Path $env:RUNNER_TEMP ('installed-' + $Edition)
New-Item -ItemType Directory $check -Force | Out-Null
# Seed obsolete state to ensure installer removes it and cannot depend on it.
foreach ($name in @('demo.flag','full.flag','license_AE.dat')) { Set-Content "$check\$name" 'obsolete-test-state' }
$p = Start-Process $installer -ArgumentList @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART','/SP-',"/DIR=`"$check`"") -Wait -PassThru
if ($p.ExitCode -ne 0) { throw 'Installer test failed' }
foreach ($name in @('demo.flag','full.flag','license_AE.dat')) { if (Test-Path "$check\$name") { throw ('Obsolete marker retained: ' + $name) } }
if ((Get-FileHash "$check\Ekrannik.exe").Hash -ne (Get-FileHash "$payload\Ekrannik.exe").Hash) { throw 'Installed binary hash differs' }
$recordCheck = Join-Path $env:RUNNER_TEMP ('recording-check-' + $Edition)
$p = Start-Process "$check\Ekrannik.exe" -ArgumentList @('--self-test-recording',"`"$check\bin\ffmpeg.exe`"","`"$recordCheck`"") -Wait -PassThru
if ($p.ExitCode -ne 0 -or -not (Test-Path "$recordCheck\verification.json")) { throw 'Installed EXE recording test failed' }
$report = Get-Content "$recordCheck\verification.json" -Raw | ConvertFrom-Json
if (-not $report.passed -or [bool]$report.demo_edition -ne $isDemo) { throw 'Installed edition/watermark mismatch' }
if (@($report.tests).Count -ne 4) { throw 'Both watermark languages/backgrounds must be tested' }
foreach ($language in @('ru','en')) {
    if (@($report.tests | Where-Object { $_.language -eq $language }).Count -ne 2) { throw ('Missing recording language check: ' + $language) }
}

Copy-Item "$recordCheck\verification.json" "$out\verification-$Edition.json"
$uiCheck = Join-Path $env:RUNNER_TEMP ('ui-check-' + $Edition)
$p = Start-Process "$check\Ekrannik.exe" -ArgumentList @('--self-test-ui',"`"$uiCheck`"") -Wait -PassThru
if ($p.ExitCode -ne 0 -or -not (Test-Path "$uiCheck\ui-verification.json")) { throw 'Installed EXE purchase panel test failed' }
$ui = Get-Content "$uiCheck\ui-verification.json" -Raw | ConvertFrom-Json
$expectedOpens = if ($isDemo) { 2 } else { 0 }
if (-not $ui.passed -or [bool]$ui.demo_edition -ne $isDemo -or $ui.emulated_payment_opens -ne $expectedOpens) { throw 'Panel/startup purchase behavior mismatch' }
Copy-Item "$uiCheck\ui-verification.json" "$out\verification-ui-$Edition.json"

if (-not $isDemo) { Copy-Item $installer "$out\Ekrannik-Unlock.exe" -Force }
Write-Host "Verified $Edition installer: no trial markers; compiled EXE encoded every frame correctly."

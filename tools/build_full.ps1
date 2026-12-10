param([string]$PayloadDir = 'dist\Ekrannik', [string]$OutputDir = 'dist')
$ErrorActionPreference = 'Stop'
$payload = (Resolve-Path $PayloadDir).Path
if (-not (Test-Path "$payload\Ekrannik.exe")) { throw 'Recorder missing' }
New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null
$out = (Resolve-Path $OutputDir).Path
$work = Join-Path $env:RUNNER_TEMP 'ekrannik-full-package'
New-Item -ItemType Directory -Path $work -Force | Out-Null
Set-Content "$work\full.flag" 'Ekrannik full edition' -Encoding ascii
$iss = @"
[Setup]
AppName=Ekrannik
AppVersion=1.0.0
AppPublisher=Evgeniy Mamonov
DefaultDirName={autopf}\Ekrannik
DefaultGroupName=Ekrannik
DisableProgramGroupPage=yes
UninstallDisplayIcon={app}\Ekrannik.exe
OutputDir=$out
OutputBaseFilename=Ekrannik-Full-Setup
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
en.AppShortcut=Ekrannik
ru.AppShortcut=Экранник
[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"
[InstallDelete]
Type: files; Name: "{app}\demo.flag"
[Files]
Source: "$payload\*"; DestDir: "{app}"; Excludes: "demo.flag,full.flag,license_AE.dat,unins*.exe,unins*.dat"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "$work\full.flag"; DestDir: "{app}"; Flags: ignoreversion
[Icons]
Name: "{group}\{cm:AppShortcut}"; Filename: "{app}\Ekrannik.exe"
Name: "{autodesktop}\{cm:AppShortcut}"; Filename: "{app}\Ekrannik.exe"; Tasks: desktopicon
[Run]
Filename: "{app}\Ekrannik.exe"; Description: "{cm:LaunchProgram,Ekrannik}"; Flags: nowait postinstall skipifsilent
"@
[IO.File]::WriteAllText("$work\full.iss", $iss, (New-Object Text.UTF8Encoding $true))
$iscc = @('C:\Program Files (x86)\Inno Setup 6\ISCC.exe', 'C:\Program Files\Inno Setup 6\ISCC.exe') | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $iscc) { choco install innosetup -y --no-progress; if ($LASTEXITCODE -ne 0) { throw 'Inno Setup installation failed' }; $iscc = 'C:\Program Files (x86)\Inno Setup 6\ISCC.exe' }
& $iscc "$work\full.iss"
if ($LASTEXITCODE -ne 0) { throw 'Full installer compilation failed' }
$installer = "$out\Ekrannik-Full-Setup.exe"
if ($env:SIGN_PFX_BASE64 -and $env:SIGN_PFX_PASSWORD) {
  $pfxPath = "$work\sign.pfx"
  [IO.File]::WriteAllBytes($pfxPath, [Convert]::FromBase64String($env:SIGN_PFX_BASE64))
  $cert = New-Object Security.Cryptography.X509Certificates.X509Certificate2($pfxPath, $env:SIGN_PFX_PASSWORD, 'Exportable,PersistKeySet')
  $sig = Set-AuthenticodeSignature -FilePath $installer -Certificate $cert -TimestampServer 'http://timestamp.digicert.com'
  if (-not $sig.SignerCertificate -or $sig.SignerCertificate.Thumbprint -ne $cert.Thumbprint) { throw 'Full installer signing failed' }
  Write-Host ('Installer signature status: ' + $sig.Status)
  Remove-Item $pfxPath -Force
}
# Old emailed site links now download this complete installer, not the key.
Copy-Item $installer "$out\Ekrannik-Unlock.exe" -Force
$check = "$work\verify-installed"
$p = Start-Process $installer -ArgumentList @('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/SP-', "/DIR=`"$check`"") -Wait -PassThru
if ($p.ExitCode -ne 0) { throw ('Full installer test exit code: ' + $p.ExitCode) }
if (-not (Test-Path "$check\Ekrannik.exe") -or -not (Test-Path "$check\full.flag") -or (Test-Path "$check\demo.flag")) { throw 'Full installer payload verification failed' }
if ((Get-FileHash "$check\Ekrannik.exe").Hash -ne (Get-FileHash "$payload\Ekrannik.exe").Hash) { throw 'Installed recorder differs from payload' }
$demo = "$out\Ekrannik-Setup.exe"
if (Test-Path $demo) {
  $p = Start-Process $demo -ArgumentList @('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/SP-', "/DIR=`"$check`"") -Wait -PassThru
  if ($p.ExitCode -ne 0 -or -not (Test-Path "$check\full.flag")) { throw 'Demo-over-full verification failed' }
}
Write-Host 'Verified full install and demo-over-full; legacy download alias ready.'

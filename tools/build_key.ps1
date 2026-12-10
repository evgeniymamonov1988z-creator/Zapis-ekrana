# Compatibility entry point for the existing Nuitka workflow.
# Ekrannik-Unlock.exe is now a FULL PROGRAM INSTALLER, not an activation key.
# Preserve the filename because it is already used in paid emails and site links.
$ErrorActionPreference = 'Stop'
& (Join-Path $PSScriptRoot 'build_full.ps1')
if (-not (Test-Path 'dist\Ekrannik-Unlock.exe')) { throw 'Full installer legacy alias was not created' }
Write-Host 'Ekrannik-Unlock.exe now contains the full Ekrannik installer; activation key compilation is retired.'

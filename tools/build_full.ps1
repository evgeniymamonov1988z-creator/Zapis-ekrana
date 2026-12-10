# Full is compiled separately; a demo payload cannot be converted with a marker.
$ErrorActionPreference = 'Stop'
& (Join-Path $PSScriptRoot 'build_edition.ps1') -Edition full

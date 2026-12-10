# Compatibility build entry point: old paid filename contains the full installer.
$ErrorActionPreference = 'Stop'
& (Join-Path $PSScriptRoot 'build_edition.ps1') -Edition full

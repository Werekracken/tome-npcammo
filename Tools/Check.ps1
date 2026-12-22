<#
.SYNOPSIS
  Runs every check: Luacheck, the unit tests, and the integration tests.

.DESCRIPTION
  Run this before committing, and after every ToME update. It needs LuaJIT and Luacheck.
  GitHub CI runs the same checks except the integration tests, since ToME isn't available there.
  Those read the installed game and its DLCs, and fail if they aren't found. Set TOME_DIR if ToME
  isn't in the default Steam folder, or use -SkipIntegration if you don't have it.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File ./Tools/Check.ps1
  powershell -ExecutionPolicy Bypass -File ./Tools/Check.ps1 -SkipIntegration
#>
param([switch] $SkipIntegration)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent

function Find-Tool([string] $name, [string] $fallback, [string] $hint) {
    $command = Get-Command $name -ErrorAction SilentlyContinue
    if ($command) { return $command.Source }
    if ($fallback -and (Test-Path $fallback)) { return $fallback }
    throw "$name isn't installed. $hint"
}

function Invoke-Step([string] $name, [scriptblock] $action) {
    Write-Host "== $name" -ForegroundColor Cyan
    & $action
    if ($LASTEXITCODE -ne 0) { throw "$name failed." }
}

# The installer adds LuaJIT to PATH only for programs started afterwards.
$luajit = Find-Tool 'luajit' "$env:LOCALAPPDATA\Programs\LuaJIT\bin\luajit.exe" 'Run: winget install DEVCOM.LuaJIT'
$luacheck = Find-Tool 'luacheck' '' 'Get luacheck.exe from https://github.com/lunarmodules/luacheck/releases and put it on your PATH.'

Push-Location $root
try {
    Invoke-Step 'Luacheck' { & $luacheck . --quiet }
    Invoke-Step 'Unit tests' { & $luajit tests/run.lua unit }
    if ($SkipIntegration) {
        Write-Host 'Luacheck and unit tests passed. The integration tests were NOT run.' -ForegroundColor Yellow
    }
    else {
        Invoke-Step 'Integration tests' { & $luajit tests/run.lua integration }
        Write-Host 'All checks passed.' -ForegroundColor Green
    }
}
finally {
    Pop-Location
}

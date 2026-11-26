# Builds guitar-monitor with MSVC from Visual Studio Build Tools. Output: build\guitar-monitor.exe
# (ASCII only: Windows PowerShell 5.1 misreads BOM-less UTF-8 scripts.)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$vs = & $vswhere -latest -products * -property installationPath
if (-not $vs) { throw 'Visual Studio Build Tools not found.' }
$vcvars = Join-Path $vs 'VC\Auxiliary\Build\vcvars64.bat'
New-Item -ItemType Directory -Force (Join-Path $here 'build') | Out-Null
$cl = 'cl /nologo /O2 /W3 /utf-8 guitar_monitor.c /Fo:build\ /Fe:build\guitar-monitor.exe /link shell32.lib'
cmd /c "`"$vcvars`" >nul 2>&1 && cd /d `"$here`" && $cl"
if ($LASTEXITCODE -ne 0) { throw "Build failed (exit $LASTEXITCODE)" }
Write-Host "Built: $(Join-Path $here 'build\guitar-monitor.exe')"

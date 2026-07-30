[CmdletBinding()]
param(
    [string]$Python = "",
    [string]$RepoRoot = ""
)

$ErrorActionPreference = "Stop"

if (-not $RepoRoot) {
    $RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..\..")).Path
}

$agentEntry = Join-Path $RepoRoot "scanning\script\agent.py"
$sourcePath = Join-Path $RepoRoot "scanning\script"
$opensslRules = Join-Path $RepoRoot "scanning\script\tools\openssl\openssl_api_rules.json"
$distDir = Join-Path $RepoRoot "installer\agent\dist\windows-x64"
$workDir = Join-Path $RepoRoot "installer\agent\dist\build\windows-x64"
$specDir = Join-Path $RepoRoot "installer\agent\dist\spec"

if (-not (Test-Path $agentEntry)) {
    throw "Agent entry point not found: $agentEntry"
}

New-Item -ItemType Directory -Force -Path $distDir, $workDir, $specDir | Out-Null

if (-not $Python) {
    $localPython = Join-Path $RepoRoot ".tools\Python38\python.exe"
    if (Test-Path $localPython) {
        $Python = $localPython
    } else {
        $Python = "py -3.8"
    }
}

$toolHome = Join-Path $RepoRoot ".tools\home"
New-Item -ItemType Directory -Force -Path $toolHome | Out-Null
$env:USERPROFILE = $toolHome
$env:HOME = $toolHome
$env:APPDATA = Join-Path $toolHome "AppData\Roaming"
$env:LOCALAPPDATA = Join-Path $toolHome "AppData\Local"
$env:PYTHONNOUSERSITE = "1"
$env:PYINSTALLER_CONFIG_DIR = Join-Path $toolHome "PyInstaller"
New-Item -ItemType Directory -Force -Path $env:APPDATA, $env:LOCALAPPDATA, $env:PYINSTALLER_CONFIG_DIR | Out-Null

$pythonParts = $Python -split "\s+"
$pythonExe = $pythonParts[0]
$pythonArgs = @()
if ($pythonParts.Count -gt 1) {
    $pythonArgs = $pythonParts[1..($pythonParts.Count - 1)]
}

& $pythonExe @pythonArgs -m PyInstaller `
    --noconfirm `
    --clean `
    --onefile `
    --name spoting-agent `
    --paths $sourcePath `
    --add-data "${opensslRules};tools\openssl" `
    --distpath $distDir `
    --workpath $workDir `
    --specpath $specDir `
    $agentEntry

if ($LASTEXITCODE -ne 0) {
    throw "PyInstaller failed with exit code $LASTEXITCODE."
}

Write-Host "Built Windows agent binary:"
Write-Host (Join-Path $distDir "spoting-agent.exe")

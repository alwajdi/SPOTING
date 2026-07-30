[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$Version,

    [string]$RepoRoot = ""
)

$ErrorActionPreference = "Stop"

if (-not $RepoRoot) {
    $RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..\..")).Path
}

$distRoot = Join-Path $RepoRoot "installer\agent\dist"
$binary = Join-Path $distRoot "windows-x64\spoting-agent.exe"
$windowsInstallerDir = Join-Path $RepoRoot "installer\agent\windows"
$packageRoot = Join-Path $distRoot "packages"
$bundleName = "spoting-agent-windows-x64-$Version"
$bundleDir = Join-Path $packageRoot $bundleName
$zipPath = Join-Path $packageRoot "$bundleName.zip"

if (-not (Test-Path $binary)) {
    throw "Windows agent binary not found: $binary. Run installer\agent\build\build-windows.ps1 first."
}

if (Test-Path $bundleDir) {
    Remove-Item -Recurse -Force $bundleDir
}

New-Item -ItemType Directory -Force -Path $bundleDir | Out-Null

Copy-Item -Force $binary (Join-Path $bundleDir "spoting-agent.exe")
Copy-Item -Force (Join-Path $windowsInstallerDir "install-agent.ps1") $bundleDir
Copy-Item -Force (Join-Path $windowsInstallerDir "uninstall-agent.ps1") $bundleDir
Copy-Item -Force (Join-Path $windowsInstallerDir "status-agent.ps1") $bundleDir
Copy-Item -Force (Join-Path $RepoRoot "installer\agent\config.example.json") $bundleDir
Copy-Item -Force (Join-Path $RepoRoot "installer\agent\README.md") $bundleDir

$pythonInstaller = Join-Path $windowsInstallerDir "python-3.8.10-amd64.exe"
if (Test-Path $pythonInstaller) {
    Copy-Item -Force $pythonInstaller $bundleDir
}

if (Test-Path $zipPath) {
    Remove-Item -Force $zipPath
}

Compress-Archive -Path (Join-Path $bundleDir "*") -DestinationPath $zipPath

Write-Host "Created Windows agent bundle:"
Write-Host $zipPath

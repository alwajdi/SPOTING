[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$Version,

    [string]$RepoRoot = "",
    [string]$Makensis = ""
)

$ErrorActionPreference = "Stop"

if (-not $RepoRoot) {
    $RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..\..")).Path
}

$distRoot = Join-Path $RepoRoot "installer\agent\dist"
$binary = Join-Path $distRoot "windows-x64\spoting-agent.exe"
$windowsInstallerDir = Join-Path $RepoRoot "installer\agent\windows"
$nsiSource = Join-Path $windowsInstallerDir "SPOTING-Agent.nsi"
$packageRoot = Join-Path $distRoot "packages"
$outputName = "SPOTING-Agent-Setup-$Version.exe"
$outputPath = Join-Path $packageRoot $outputName

if (-not (Test-Path $binary)) {
    throw "Windows agent binary not found: $binary. Run installer\agent\build\build-windows.ps1 first."
}

if (-not $Makensis) {
    $localMakensis = Join-Path $RepoRoot ".tools\nsis\nsis-3.10\makensis.exe"
    if (Test-Path $localMakensis) {
        $Makensis = $localMakensis
    } else {
        $Makensis = "makensis"
    }
}

New-Item -ItemType Directory -Force -Path $packageRoot | Out-Null
Copy-Item -Force $binary (Join-Path $windowsInstallerDir "spoting-agent.exe")

try {
    & $Makensis "/DSETUP_OUTPUT=$outputPath" $nsiSource
    if ($LASTEXITCODE -ne 0) {
        throw "makensis failed with exit code $LASTEXITCODE."
    }
} finally {
    Remove-Item -Force (Join-Path $windowsInstallerDir "spoting-agent.exe") -ErrorAction SilentlyContinue
}

Write-Host "Created Windows setup wizard:"
Write-Host $outputPath

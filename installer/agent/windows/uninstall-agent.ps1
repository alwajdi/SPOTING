param(
    [switch]$PurgeData
)

$ErrorActionPreference = "Stop"

$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw "Run this script from an elevated PowerShell session."
}

$serviceName = "spoting-agent"
$installDir = Join-Path $env:ProgramFiles "SPOTING Agent"
$dataDir = Join-Path $env:ProgramData "SPOTING Agent"

$existing = Get-Service -Name $serviceName -ErrorAction SilentlyContinue
if ($existing) {
    Stop-Service -Name $serviceName -ErrorAction SilentlyContinue
    sc.exe delete $serviceName | Out-Null
}

Remove-Item -Recurse -Force $installDir -ErrorAction SilentlyContinue

if ($PurgeData) {
    Remove-Item -Recurse -Force $dataDir -ErrorAction SilentlyContinue
    Write-Host "SPOTING Agent uninstalled and local data purged."
} else {
    Write-Host "SPOTING Agent uninstalled. Config, queue, and logs were preserved."
}

[CmdletBinding()]
param(
    [switch]$PurgeData
)

$ErrorActionPreference = "Stop"

function Invoke-Sc {
    param(
        [Parameter(Mandatory = $true)]
        [string[]]$Arguments,

        [switch]$IgnoreFailure
    )

    & "$env:SystemRoot\System32\sc.exe" @Arguments | Out-Null
    if (-not $IgnoreFailure -and $LASTEXITCODE -ne 0) {
        throw "sc.exe $($Arguments -join ' ') failed with exit code $LASTEXITCODE."
    }
}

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
    Invoke-Sc -Arguments @("delete", $serviceName)
    Start-Sleep -Seconds 2
}

Remove-Item -Recurse -Force $installDir -ErrorAction SilentlyContinue

if ($PurgeData) {
    Remove-Item -Recurse -Force $dataDir -ErrorAction SilentlyContinue
    Write-Host "SPOTING Agent uninstalled and local data purged."
} else {
    Write-Host "SPOTING Agent uninstalled. Config, queue, and logs were preserved."
}

[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"

$serviceName = "spoting-agent"
$dataDir = Join-Path $env:ProgramData "SPOTING Agent"
$configPath = Join-Path $dataDir "config.json"
$queueDir = Join-Path $dataDir "queue"
$logDir = Join-Path $dataDir "logs"

$service = Get-Service -Name $serviceName -ErrorAction SilentlyContinue

if (-not $service) {
    Write-Host "$serviceName service is not installed."
    exit 1
}

$service
Write-Host ""
Write-Host "Config: $configPath"
Write-Host "Queue:  $queueDir"
Write-Host "Logs:   $logDir"
Write-Host "Log:    $(Join-Path $logDir 'spoting-agent.log')"

& "$env:SystemRoot\System32\sc.exe" qc $serviceName
& "$env:SystemRoot\System32\sc.exe" qfailure $serviceName

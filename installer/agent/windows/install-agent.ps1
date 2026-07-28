param(
    [Parameter(Mandatory = $true)]
    [string]$BackendUrl,

    [Parameter(Mandatory = $true)]
    [int]$TapakId,

    [string]$AgentBinary = "$PSScriptRoot\spoting-agent.exe"
)

$ErrorActionPreference = "Stop"

$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw "Run this script from an elevated PowerShell session."
}

$serviceName = "spoting-agent"
$installDir = Join-Path $env:ProgramFiles "SPOTING Agent"
$dataDir = Join-Path $env:ProgramData "SPOTING Agent"
$queueDir = Join-Path $dataDir "queue"
$logDir = Join-Path $dataDir "logs"
$configPath = Join-Path $dataDir "config.json"
$targetBinary = Join-Path $installDir "spoting-agent.exe"

if (-not (Test-Path $AgentBinary)) {
    throw "Agent binary not found: $AgentBinary"
}

New-Item -ItemType Directory -Force -Path $installDir, $dataDir, $queueDir, $logDir | Out-Null
Copy-Item -Force $AgentBinary $targetBinary

$escapedBackendUrl = $BackendUrl.Replace("\", "\\").Replace('"', '\"')
$escapedQueueDir = $queueDir.Replace("\", "\\").Replace('"', '\"')

$configJson = @"
{
  "backend_url": "$escapedBackendUrl",
  "tapak_id": $TapakId,
  "queue_dir": "$escapedQueueDir",
  "poll_interval_seconds": 10,
  "upload_retry_seconds": 30,
  "log_level": "INFO"
}
"@

$configJson | Set-Content -Encoding UTF8 $configPath

$existing = Get-Service -Name $serviceName -ErrorAction SilentlyContinue
if ($existing) {
    Stop-Service -Name $serviceName -ErrorAction SilentlyContinue
    sc.exe delete $serviceName | Out-Null
    Start-Sleep -Seconds 2
}

$binPath = "`"$targetBinary`" --config `"$configPath`""
sc.exe create $serviceName binPath= $binPath start= auto DisplayName= "SPOTING Agent" | Out-Null
sc.exe description $serviceName "SPOTING host scanning agent" | Out-Null
Start-Service -Name $serviceName

Write-Host "SPOTING Agent installed."
Get-Service -Name $serviceName

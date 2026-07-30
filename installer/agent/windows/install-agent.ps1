[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$BackendUrl,

    [Parameter(Mandatory = $true)]
    [ValidateRange(1, [int]::MaxValue)]
    [int]$TapakId,

    [ValidateNotNullOrEmpty()]
    [string]$AgentBinary = "$PSScriptRoot\spoting-agent.exe",

    [ValidateNotNullOrEmpty()]
    [string]$MinimumPythonVersion = "3.8.10",

    [ValidateNotNullOrEmpty()]
    [string]$PythonInstaller = "$PSScriptRoot\python-3.8.10-amd64.exe",

    [switch]$SkipPythonCheck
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

function ConvertTo-JsonStringLiteral {
    param(
        [Parameter(Mandatory = $true)]
        [AllowEmptyString()]
        [string]$Value
    )

    return $Value.Replace("\", "\\").Replace('"', '\"')
}

function Get-PythonVersionFromCommand {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Executable,

        [string[]]$Arguments = @()
    )

    $command = Get-Command $Executable -ErrorAction SilentlyContinue
    if (-not $command) {
        return $null
    }

    try {
        $output = & $Executable @Arguments -c "import sys; print('.'.join(map(str, sys.version_info[:3])))" 2>$null
        if ($LASTEXITCODE -ne 0 -or -not $output) {
            return $null
        }

        return New-Object Version ($output | Select-Object -First 1)
    } catch {
        return $null
    }
}

function Get-PythonVersionFromRegistry {
    $roots = @(
        "HKLM:\Software\Python\PythonCore",
        "HKCU:\Software\Python\PythonCore",
        "HKLM:\Software\Wow6432Node\Python\PythonCore",
        "HKCU:\Software\Wow6432Node\Python\PythonCore"
    )

    $versions = @()

    foreach ($root in $roots) {
        if (-not (Test-Path $root)) {
            continue
        }

        foreach ($key in Get-ChildItem $root -ErrorAction SilentlyContinue) {
            try {
                $versions += New-Object Version $key.PSChildName
            } catch {
            }
        }
    }

    if (-not $versions) {
        return $null
    }

    return ($versions | Sort-Object -Descending | Select-Object -First 1)
}

function Get-BestPythonVersion {
    $versions = @()

    $registryVersion = Get-PythonVersionFromRegistry
    if ($registryVersion) {
        $versions += $registryVersion
    }

    $pyLauncherVersion = Get-PythonVersionFromCommand -Executable "py" -Arguments @("-3")
    if ($pyLauncherVersion) {
        $versions += $pyLauncherVersion
    }

    $pathVersion = Get-PythonVersionFromCommand -Executable "python"
    if ($pathVersion) {
        $versions += $pathVersion
    }

    if (-not $versions) {
        return $null
    }

    return ($versions | Sort-Object -Descending | Select-Object -First 1)
}

function Ensure-Python {
    param(
        [Parameter(Mandatory = $true)]
        [version]$MinimumVersion,

        [Parameter(Mandatory = $true)]
        [string]$InstallerPath
    )

    $installedVersion = Get-BestPythonVersion
    if ($installedVersion -and $installedVersion -ge $MinimumVersion) {
        Write-Host "Python $installedVersion is already installed. Skipping bundled Python installation."
        return
    }

    if ($installedVersion) {
        Write-Host "Python $installedVersion is installed but SPOTING requires Python $MinimumVersion or newer."
    } else {
        Write-Host "Python $MinimumVersion or newer was not found."
    }

    if (-not (Test-Path $InstallerPath)) {
        throw "Bundled Python installer not found: $InstallerPath. Add python-3.8.10-amd64.exe to this installer bundle or install Python $MinimumVersion or newer before running this script."
    }

    Write-Host "Installing bundled Python from $InstallerPath..."
    $process = Start-Process -FilePath $InstallerPath -ArgumentList @(
        "/quiet",
        "InstallAllUsers=1",
        "PrependPath=0",
        "Include_launcher=1",
        "Include_pip=1",
        "Include_test=0",
        "Shortcuts=0"
    ) -Wait -PassThru

    if ($process.ExitCode -ne 0) {
        throw "Bundled Python installer failed with exit code $($process.ExitCode)."
    }

    $installedVersion = Get-BestPythonVersion
    if (-not $installedVersion -or $installedVersion -lt $MinimumVersion) {
        throw "Python installation completed, but Python $MinimumVersion or newer was not detected."
    }

    Write-Host "Python $installedVersion is available."
}

$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw "Run this script from an elevated PowerShell session."
}

try {
    $backendUri = [Uri]$BackendUrl
} catch {
    throw "BackendUrl must be a valid absolute HTTP or HTTPS URL."
}

if (-not $backendUri.IsAbsoluteUri -or (($backendUri.Scheme -ne "http") -and ($backendUri.Scheme -ne "https"))) {
    throw "BackendUrl must be a valid absolute HTTP or HTTPS URL."
}

if (-not $SkipPythonCheck) {
    Ensure-Python -MinimumVersion (New-Object Version $MinimumPythonVersion) -InstallerPath $PythonInstaller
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

$escapedBackendUrl = ConvertTo-JsonStringLiteral -Value $BackendUrl
$escapedQueueDir = ConvertTo-JsonStringLiteral -Value $queueDir
$escapedLogDir = ConvertTo-JsonStringLiteral -Value $logDir

$configJson = @"
{
  "backend_url": "$escapedBackendUrl",
  "tapak_id": $TapakId,
  "queue_dir": "$escapedQueueDir",
  "log_dir": "$escapedLogDir",
  "log_file": "spoting-agent.log",
  "log_max_bytes": 5242880,
  "log_backup_count": 5,
  "poll_interval_seconds": 10,
  "upload_retry_seconds": 30,
  "log_level": "INFO"
}
"@

$configJson | Set-Content -Encoding UTF8 $configPath

$existing = Get-Service -Name $serviceName -ErrorAction SilentlyContinue
if ($existing) {
    Stop-Service -Name $serviceName -ErrorAction SilentlyContinue
    Invoke-Sc -Arguments @("delete", $serviceName)
    Start-Sleep -Seconds 2
}

$binPath = "`"$targetBinary`" --config `"$configPath`""
Invoke-Sc -Arguments @("create", $serviceName, "binPath=", $binPath, "start=", "auto", "DisplayName=", "SPOTING Agent")
Invoke-Sc -Arguments @("description", $serviceName, "SPOTING host scanning agent")
Invoke-Sc -Arguments @("failure", $serviceName, "reset=", "86400", "actions=", "restart/60000/restart/60000/restart/300000")
Start-Service -Name $serviceName

Write-Host "SPOTING Agent installed."
Get-Service -Name $serviceName

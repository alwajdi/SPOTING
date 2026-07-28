$service = Get-Service -Name "spoting-agent" -ErrorAction SilentlyContinue

if (-not $service) {
    Write-Host "spoting-agent service is not installed."
    exit 1
}

$service

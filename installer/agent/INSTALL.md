# SPOTING Agent Install Guide

Use this document to install, check, upgrade, or remove the SPOTING scanning agent on target machines.

## Windows Install Options

Preferred package for normal Windows users:

```text
SPOTING-Agent-Setup-1.0.0.exe
```

Scripted administrator package:

```text
spoting-agent-windows-x64-1.0.0.zip
```

Windows 7 x64 is the lowest supported Windows target. The Windows installer checks for Python `3.8.10` or newer. If an acceptable Python is already installed, it is left untouched. If Python is missing or too old and `python-3.8.10-amd64.exe` is bundled, the installer installs that runtime silently.

## Values Needed Before Installing

Ask the SPOTING server administrator for:

```text
Backend URL: http://SERVER:8000
Tapak ID:    1
```

The backend URL must be reachable from the agent machine.

## Install With The Windows Setup Wizard

1. Copy `SPOTING-Agent-Setup-1.0.0.exe` to the target Windows machine.
2. Run it as Administrator.
3. Enter the backend URL and tapak ID when prompted.
4. Finish the wizard.

The wizard installs and starts a Windows Service named:

```text
spoting-agent
```

Installed paths:

```text
C:\Program Files\SPOTING Agent\spoting-agent.exe
C:\ProgramData\SPOTING Agent\config.json
C:\ProgramData\SPOTING Agent\queue
C:\ProgramData\SPOTING Agent\logs
C:\ProgramData\SPOTING Agent\logs\spoting-agent.log
```

## Install From The Windows Zip Bundle

1. Extract `spoting-agent-windows-x64-1.0.0.zip` on the target Windows machine.
2. Open PowerShell as Administrator in the extracted folder.
3. Run:

```powershell
.\install-agent.ps1 -BackendUrl "http://SERVER:8000" -TapakId 1
```

If Python should not be checked or installed because the frozen binary is all you need:

```powershell
.\install-agent.ps1 -BackendUrl "http://SERVER:8000" -TapakId 1 -SkipPythonCheck
```

## Check Windows Agent Status

From an elevated PowerShell session in the extracted bundle:

```powershell
.\status-agent.ps1
```

Or use Windows Service Control:

```powershell
Get-Service -Name spoting-agent
sc.exe query spoting-agent
sc.exe qc spoting-agent
sc.exe qfailure spoting-agent
```

The service command line should include:

```text
--config "C:\ProgramData\SPOTING Agent\config.json"
```

## Windows Config

The installer writes:

```text
C:\ProgramData\SPOTING Agent\config.json
```

Effective config shape:

```json
{
  "backend_url": "http://SERVER:8000",
  "tapak_id": 1,
  "queue_dir": "C:\\ProgramData\\SPOTING Agent\\queue",
  "log_dir": "C:\\ProgramData\\SPOTING Agent\\logs",
  "log_file": "spoting-agent.log",
  "log_max_bytes": 5242880,
  "log_backup_count": 5,
  "poll_interval_seconds": 10,
  "upload_retry_seconds": 30,
  "log_level": "INFO"
}
```

The PowerShell installer writes `queue_dir` and `log_dir` explicitly. The setup wizard may omit those two fields; when omitted, the agent defaults them to `queue` and `logs` beside `config.json`, which resolves to the same `C:\ProgramData\SPOTING Agent` location.

The queue directory stores failed uploads while the backend is unavailable. Do not delete it during normal troubleshooting or upgrade.

## Windows Logs

The agent writes rotating log files to:

```text
C:\ProgramData\SPOTING Agent\logs\spoting-agent.log
```

Read the current log:

```powershell
Get-Content "C:\ProgramData\SPOTING Agent\logs\spoting-agent.log" -Tail 100
```

Follow the log live:

```powershell
Get-Content "C:\ProgramData\SPOTING Agent\logs\spoting-agent.log" -Wait
```

Log rotation defaults:

```text
Current log: spoting-agent.log
Max size:    5 MB
Backups:     5
```

Rotated files use names like:

```text
spoting-agent.log.1
spoting-agent.log.2
```

## Windows Upgrade

Run the newer setup wizard as Administrator, or rerun the newer zip installer:

```powershell
.\install-agent.ps1 -BackendUrl "http://SERVER:8000" -TapakId 1
```

The installer is idempotent. It stops the existing service, replaces the binary, preserves config and queue data, recreates the service, and starts it again.

## Windows Uninstall

There are two Windows uninstall paths.

If the agent was installed with `SPOTING-Agent-Setup-1.0.0.exe`, remove it from Windows Settings, Control Panel, or the uninstaller in:

```text
C:\Program Files\SPOTING Agent\uninstall.exe
```

The setup wizard uninstaller stops and removes the `spoting-agent` Windows Service, removes installed program files, and preserves local agent data by default.

If the agent was installed from the zip bundle, open PowerShell as Administrator in the extracted bundle and run:

```powershell
.\uninstall-agent.ps1
```

Default zip uninstall removes:

```text
C:\Program Files\SPOTING Agent
```

Default zip uninstall preserves:

```text
C:\ProgramData\SPOTING Agent\config.json
C:\ProgramData\SPOTING Agent\queue
C:\ProgramData\SPOTING Agent\logs
C:\ProgramData\SPOTING Agent\logs\spoting-agent.log
```

Use purge mode only when the machine should forget all local agent state:

```powershell
.\uninstall-agent.ps1 -PurgeData
```

Purge mode also removes:

```text
C:\ProgramData\SPOTING Agent
```

Confirm removal:

```powershell
Get-Service -Name spoting-agent -ErrorAction SilentlyContinue
Test-Path "C:\Program Files\SPOTING Agent"
Test-Path "C:\ProgramData\SPOTING Agent"
```

## Linux Install

Run as root or with `sudo`:

```bash
sudo ./install-agent.sh --backend-url http://SERVER:8000 --tapak-id 1
```

Installed paths:

```text
/opt/spoting-agent/spoting-agent
/etc/spoting-agent/config.json
/var/lib/spoting-agent/queue
/var/log/spoting-agent
/var/log/spoting-agent/spoting-agent.log
```

Check status:

```bash
./status-agent.sh
systemctl status spoting-agent
journalctl -u spoting-agent -f
tail -f /var/log/spoting-agent/spoting-agent.log
```

Uninstall while preserving config, queue, and logs:

```bash
sudo ./uninstall-agent.sh
```

Uninstall and purge local data:

```bash
sudo ./uninstall-agent.sh --purge-data
```

Default Linux uninstall removes the `spoting-agent` systemd service and `/opt/spoting-agent`. Purge mode also removes `/etc/spoting-agent`, `/var/lib/spoting-agent`, and `/var/log/spoting-agent`.

## macOS Install

Run with `sudo`:

```bash
sudo ./install-agent.sh --backend-url http://SERVER:8000 --tapak-id 1
```

Installed paths:

```text
/Library/Application Support/SPOTING Agent/spoting-agent
/Library/Preferences/spoting-agent/config.json
/Library/Application Support/SPOTING Agent/queue
/Library/Logs/SPOTING Agent
/Library/Logs/SPOTING Agent/spoting-agent.log
```

Check status:

```bash
./status-agent.sh
launchctl print system/com.spoting.agent
tail -f "/Library/Logs/SPOTING Agent/spoting-agent.log"
```

Uninstall while preserving config, queue, and logs:

```bash
sudo ./uninstall-agent.sh
```

Uninstall and purge local data:

```bash
sudo ./uninstall-agent.sh --purge-data
```

Default macOS uninstall unloads the LaunchDaemon and removes the installed binary. Purge mode also removes `/Library/Preferences/spoting-agent`, `/Library/Application Support/SPOTING Agent`, and `/Library/Logs/SPOTING Agent`.

## Troubleshooting

If the Windows service does not start:

```powershell
Get-Service spoting-agent
sc.exe query spoting-agent
Get-Content "C:\ProgramData\SPOTING Agent\config.json"
```

Confirm the backend is reachable:

```powershell
Invoke-WebRequest "http://SERVER:8000"
```

If queued uploads build up, confirm the backend is reachable and that the `tapak_id` is valid. Queue files are stored under:

```text
C:\ProgramData\SPOTING Agent\queue
```

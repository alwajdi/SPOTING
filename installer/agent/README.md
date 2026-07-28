# SPOTING Agent Installer

This folder contains the V1 native installer assets for `spoting-agent`.

The agent is packaged as an OS-specific binary, then distributed together with the matching install, uninstall, status, config, and documentation files.

## Build The Agent Binary

Build on each target OS family. PyInstaller does not cross-compile.

Linux:

```bash
python3 -m venv .venv
. .venv/bin/activate
pip install -r scanning/script/requirements.txt pyinstaller
./installer/agent/build/build-linux.sh
```

macOS:

```bash
python3 -m venv .venv
. .venv/bin/activate
pip install -r scanning/script/requirements.txt pyinstaller
./installer/agent/build/build-macos.sh
```

Windows PowerShell:

```powershell
py -3.8 -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r scanning\script\requirements.txt pyinstaller
.\installer\agent\build\build-windows.ps1
```

For Windows 7 support, use a Python 3.8-compatible dependency set and test the binary on the oldest supported Windows version.

## Build The Windows Setup Wizard

The preferred Windows user-facing package is an NSIS setup executable. Install NSIS on the Windows build machine, then run:

```powershell
.\installer\agent\build\build-windows.ps1
.\installer\agent\build\build-windows-nsis.ps1 -Version 1.0.0
```

This creates:

```text
installer\agent\dist\packages\SPOTING-Agent-Setup-1.0.0.exe
```

The setup wizard asks for `Backend URL` and `Tapak ID`, writes the installed config, creates the `spoting-agent` Windows Service, and starts it. On Windows, the agent uses its default queue path next to the installed config: `C:\ProgramData\SPOTING Agent\queue`.

## Create Release Bundles

After building, run the matching package script. The `.zip` package is still useful for scripted/admin installs. Normal Windows users should receive the NSIS setup `.exe`.

Linux:

```bash
./installer/agent/build/package-linux.sh 1.0.0
```

macOS:

```bash
./installer/agent/build/package-macos.sh 1.0.0
```

Windows:

```powershell
.\installer\agent\build\package-windows.ps1 -Version 1.0.0
```

Windows setup wizard:

```powershell
.\installer\agent\build\build-windows-nsis.ps1 -Version 1.0.0
```

## Install Commands

Linux:

```bash
sudo ./install-agent.sh --backend-url http://SERVER:8000 --tapak-id 1
```

Windows elevated PowerShell:

```powershell
.\install-agent.ps1 -BackendUrl "http://SERVER:8000" -TapakId 1
```

macOS:

```bash
sudo ./install-agent.sh --backend-url http://SERVER:8000 --tapak-id 1
```

## Status Commands

Linux:

```bash
./status-agent.sh
journalctl -u spoting-agent -f
```

Windows:

```powershell
.\status-agent.ps1
```

macOS:

```bash
./status-agent.sh
tail -f "/Library/Logs/SPOTING Agent/spoting-agent.log"
```

## Uninstall

Default uninstall preserves config, logs, and queued uploads.

Linux:

```bash
sudo ./uninstall-agent.sh
sudo ./uninstall-agent.sh --purge-data
```

Windows:

```powershell
.\uninstall-agent.ps1
.\uninstall-agent.ps1 -PurgeData
```

macOS:

```bash
sudo ./uninstall-agent.sh
sudo ./uninstall-agent.sh --purge-data
```

## Runtime Config

Installed config is generated from installer arguments.

Linux:

```text
/etc/spoting-agent/config.json
```

Windows:

```text
C:\ProgramData\SPOTING Agent\config.json
```

macOS:

```text
/Library/Preferences/spoting-agent/config.json
```

The agent supports:

```bash
spoting-agent --config /path/to/config.json
```

It also supports:

```bash
SPOTING_AGENT_CONFIG=/path/to/config.json spoting-agent
```

## Notes

- The installer assumes the backend still supports `POST /ejen/register`, `GET /ejen/{agent_id}/tugasan`, and `POST /ejen/hasil`.
- Linux uses `systemd`; Ubuntu and RHEL/Rocky/Alma are in scope.
- macOS uses `launchd` through a LaunchDaemon.
- Windows uses a Windows Service named `spoting-agent`.
- The agent stores failed uploads in a local queue and retries them on later polling cycles.

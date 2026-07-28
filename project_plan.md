# SPOTING Installer Project Plan

## Current Branch And Commit

- Branch: `Soleh`
- Latest committed work before this file: `ccae37a Add agent installer workflow`
- Current priority: `spoting-agent` installer first, backend/server installer later.

## High-Level Goal

Create installable packages for SPOTING:

- `spoting-server`: central LAN server, Linux only, planned later.
- `spoting-agent`: native privileged scanner service installed on many remote machines.

The current implementation work is focused on `spoting-agent`.

## Deployment Decisions Made

- Architecture: one central SPOTING backend server with many remote scanning agents.
- Backend/server target: Linux only.
- Agent targets:
  - Windows 7+ 64-bit
  - Windows Server
  - Ubuntu
  - RHEL/Rocky/Alma
  - macOS Intel
  - macOS Apple Silicon
- Agent privilege: administrator/root required.
- Agent registration/config: use existing `config.json` approach with:
  - `backend_url`
  - `tapak_id`
- Backend connectivity: LAN HTTP only for V1.
- Installation mode: offline-first.
- Upgrade mode: manual only.
- Agent offline behavior: queue scan uploads locally if backend is unavailable.
- Windows user-friendly installer: use NSIS because it is free/open source and suitable for redistribution.
- Backend/server installer later:
  - Linux only.
  - Podman-first.
  - PostgreSQL installed by SPOTING.
  - Generated reports retained for 90 days.
  - Data preserved on uninstall by default.

## Codebase Summary

This repo is a full-stack SPOTING security scanning/reporting app:

- `backend/`: FastAPI app with SQLAlchemy, PostgreSQL, auth, dashboard, hierarchy CRUD, scan task assignment, agent APIs, scan-result storage, and report generation.
- `frontend/`: Vue 3/Vite UI for login, dashboard, organization/sub-organization/site/profile/task management, and account management.
- `scanning/`: Python scanning agent and scanner modules.
- `database/`: PostgreSQL schema/init SQL.
- `scripts/`: existing Linux server setup, update, backup, restore, and health-check scripts.

A detailed codebase summary was written to `summary.md`.

## Agent Runtime Changes Implemented

File changed:

- `scanning/script/agent.py`

Important changes:

- Added `--config /path/to/config.json`.
- Added `SPOTING_AGENT_CONFIG` environment variable fallback.
- Kept fallback to local `config.json`.
- Added service-friendly logging through Python `logging`.
- Added configurable defaults:
  - `poll_interval_seconds`
  - `upload_retry_seconds`
  - `log_level`
  - `queue_dir`
- Added durable offline upload queue:
  - failed result uploads are written as JSON files;
  - queued files are retried on later polling cycles;
  - successful queued uploads are deleted;
  - queue writes use temp file then rename.

This was needed because OS services do not reliably start from the source directory, so relying on local `config.json` was fragile.

## Installer Folder Added

New root folder:

```text
installer/
└── agent/
```

Files added:

```text
installer/agent/README.md
installer/agent/config.example.json
installer/agent/build/build-linux.sh
installer/agent/build/build-macos.sh
installer/agent/build/build-windows.ps1
installer/agent/build/build-windows-nsis.ps1
installer/agent/build/package-linux.sh
installer/agent/build/package-macos.sh
installer/agent/build/package-windows.ps1
installer/agent/linux/install-agent.sh
installer/agent/linux/spoting-agent.service
installer/agent/linux/status-agent.sh
installer/agent/linux/uninstall-agent.sh
installer/agent/macos/com.spoting.agent.plist
installer/agent/macos/install-agent.sh
installer/agent/macos/status-agent.sh
installer/agent/macos/uninstall-agent.sh
installer/agent/windows/SPOTING-Agent.nsi
installer/agent/windows/install-agent.ps1
installer/agent/windows/status-agent.ps1
installer/agent/windows/uninstall-agent.ps1
```

## Windows Installer Design

Two Windows packaging paths now exist:

1. Admin/scripted zip package:
   - produced by `installer/agent/build/package-windows.ps1`;
   - includes `spoting-agent.exe`, PowerShell install/uninstall/status scripts, config example, and README.

2. User-friendly NSIS setup wizard:
   - source: `installer/agent/windows/SPOTING-Agent.nsi`;
   - build script: `installer/agent/build/build-windows-nsis.ps1`;
   - output: `SPOTING-Agent-Setup-<version>.exe`.

The NSIS setup wizard:

- requires administrator rights;
- rejects 32-bit Windows;
- installs to `C:\Program Files\SPOTING Agent`;
- asks user for `Backend URL`;
- asks user for `Tapak ID`;
- writes config under all-users app data;
- creates queue/log folders;
- creates Windows Service `spoting-agent`;
- starts the service;
- creates normal Windows uninstall entry;
- preserves config/logs/queued uploads on uninstall.

## Windows Build Steps

Run these on a Windows build machine.

Install prerequisites:

- Python 3.8 if preserving Windows 7 support.
- NSIS.
- Git checkout of this repo on branch `Soleh`.

Then:

```powershell
py -3.8 -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r scanning\script\requirements.txt pyinstaller
.\installer\agent\build\build-windows.ps1
.\installer\agent\build\build-windows-nsis.ps1 -Version 1.0.0
```

Expected output:

```text
installer\agent\dist\packages\SPOTING-Agent-Setup-1.0.0.exe
installer\agent\dist\packages\SPOTING-Agent-Setup-1.0.0.exe.sha256
```

Optional zip package:

```powershell
.\installer\agent\build\package-windows.ps1 -Version 1.0.0
```

Expected output:

```text
installer\agent\dist\packages\spoting-agent-windows-x64-1.0.0.zip
installer\agent\dist\packages\spoting-agent-windows-x64-1.0.0.zip.sha256
```

## Windows Install Experience

The user should receive:

```text
SPOTING-Agent-Setup-1.0.0.exe
```

User flow:

1. Double-click installer.
2. Approve administrator prompt.
3. Enter backend URL, for example `http://192.168.0.13:8000`.
4. Enter `tapak_id`, for example `1`.
5. Installer creates and starts service.

Installed paths:

```text
C:\Program Files\SPOTING Agent\spoting-agent.exe
C:\ProgramData\SPOTING Agent\config.json
C:\ProgramData\SPOTING Agent\queue\
C:\ProgramData\SPOTING Agent\logs\
```

Service:

```text
spoting-agent
```

## Linux Installer Design

Linux uses `systemd`.

Installer:

```text
installer/agent/linux/install-agent.sh
```

Service unit:

```text
installer/agent/linux/spoting-agent.service
```

Installed paths:

```text
/opt/spoting-agent/spoting-agent
/etc/spoting-agent/config.json
/var/lib/spoting-agent/queue/
/var/log/spoting-agent/
```

Install command:

```bash
sudo ./install-agent.sh --backend-url http://SERVER:8000 --tapak-id 1
```

Important `systemd` impacts:

- Agent must use absolute paths.
- Service should call `spoting-agent --config /etc/spoting-agent/config.json`.
- Logs go to journald unless file logging is later added.
- Backend may not be online at boot, so agent must keep retrying.
- SELinux on RHEL/Rocky/Alma may affect scanner behavior and must be tested.

## macOS Installer Design

macOS uses shell installer plus `launchd` LaunchDaemon.

Installer:

```text
installer/agent/macos/install-agent.sh
```

LaunchDaemon:

```text
installer/agent/macos/com.spoting.agent.plist
```

Installed paths:

```text
/Library/Application Support/SPOTING Agent/spoting-agent
/Library/Preferences/spoting-agent/config.json
/Library/Application Support/SPOTING Agent/queue/
/Library/Logs/SPOTING Agent/
```

Install command:

```bash
sudo ./install-agent.sh --backend-url http://SERVER:8000 --tapak-id 1
```

For V1 this is a shell installer. Later, a signed and notarized `.pkg` is recommended for enterprise macOS distribution.

## Validation Already Done

Validated locally in the Linux workspace:

```bash
python3 -m py_compile scanning/script/agent.py
find installer/agent -name '*.sh' -print0 | xargs -0 -n1 bash -n
```

Results:

- Python syntax check passed.
- Shell syntax checks passed.

Not validated in this Linux workspace:

- Full agent runtime startup, because dependency `requests` was not installed in this environment.
- Windows PowerShell scripts, because `pwsh` was not installed here.
- NSIS compilation, because `makensis` was not installed here.
- Actual Windows Service install/start.
- Actual Linux `systemd` install/start.
- Actual macOS `launchd` install/start.

## What To Do Next On Windows Codex Machine

1. Confirm branch:

```powershell
git checkout Soleh
git status
```

2. Install Windows build prerequisites:

- Python 3.8 for Windows 7 compatibility.
- NSIS.

3. Build the frozen agent:

```powershell
py -3.8 -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r scanning\script\requirements.txt pyinstaller
.\installer\agent\build\build-windows.ps1
```

4. Build NSIS setup:

```powershell
.\installer\agent\build\build-windows-nsis.ps1 -Version 1.0.0
```

5. Test setup on a Windows VM:

- Install with backend URL and `tapak_id`.
- Confirm Windows Service `spoting-agent` exists.
- Confirm service starts.
- Confirm config file exists.
- Confirm queue folder exists.
- Confirm backend receives agent registration.
- Stop backend and run a task to test queued upload behavior.
- Restore backend and confirm queued result uploads.

6. If build fails, check:

- `makensis.exe` is in PATH, or pass `-Makensis "C:\Path\To\makensis.exe"`.
- PyInstaller can import all scanner modules.
- Windows 7-compatible dependency versions are available.

## Known Risk Items

- Windows 7 support requires Python 3.8-compatible dependencies. Current `scanning/script/requirements.txt` has loose modern version ranges, so a pinned legacy Windows requirements file may be needed.
- Some scanners call external OS tools such as `strings`, `ldd`, `nm`, or `sslscan`. These may need bundling, documentation, or graceful missing-tool handling per OS.
- Current backend agent registration may create duplicate agent rows if the same machine restarts repeatedly. Later backend improvement should register by stable `machine_id` plus `tapak_id`.
- HTTP-only LAN is acceptable for V1 but credentials/results are not encrypted on the wire. HTTPS should be considered later.
- macOS security permissions may restrict scanning visibility until proper permissions/signing are added.

## Useful Files To Open First

- `installer/agent/README.md`
- `installer/agent/windows/SPOTING-Agent.nsi`
- `installer/agent/build/build-windows.ps1`
- `installer/agent/build/build-windows-nsis.ps1`
- `scanning/script/agent.py`
- `summary.md`
- `installer-plan.md`

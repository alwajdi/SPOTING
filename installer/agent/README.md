# SPOTING Agent Build Guide

This folder contains the V1 native installer assets for `spoting-agent`.

Use this document when building release artifacts. Use `INSTALL.md` when deploying the agent on a target machine.

## Release Outputs

Windows build outputs are written to:

```text
installer\agent\dist\windows-x64\spoting-agent.exe
installer\agent\dist\packages\spoting-agent-windows-x64-1.0.0.zip
installer\agent\dist\packages\SPOTING-Agent-Setup-1.0.0.exe
```

The `.exe` setup wizard is the preferred package for normal Windows installs. The `.zip` package is useful for scripted or administrator-driven installs.

## Windows Build Requirements

Windows 7 x64 is the lowest compatibility target, so build the Windows agent with Python `3.8.10` x64.

Required tools:

- Python `3.8.10` x64
- PyInstaller
- Agent dependencies from `scanning\script\requirements.txt`
- NSIS `3.x` for the setup wizard
- `python-3.8.10-amd64.exe` in `installer\agent\windows` if the installer should bundle Python for offline installs

The build scripts automatically use local tools when present:

```text
.tools\Python38\python.exe
.tools\nsis\nsis-3.10\makensis.exe
```

If local tools are not present, the scripts fall back to `py -3.8` and `makensis` from `PATH`.

## Prepare Windows Build Tools

Download the official Python installer and place it where the installer scripts expect it:

```powershell
New-Item -ItemType Directory -Force -Path .tools, installer\agent\windows
Invoke-WebRequest `
  -Uri "https://www.python.org/ftp/python/3.8.10/python-3.8.10-amd64.exe" `
  -OutFile "installer\agent\windows\python-3.8.10-amd64.exe"
```

Install Python locally for builds:

```powershell
$installer = (Resolve-Path "installer\agent\windows\python-3.8.10-amd64.exe").Path
Start-Process -FilePath $installer -Wait -ArgumentList @(
  "/quiet",
  "InstallAllUsers=0",
  "TargetDir=$PWD\.tools\Python38",
  "PrependPath=0",
  "Include_launcher=0",
  "Include_pip=1",
  "Include_test=0",
  "Shortcuts=0"
)
```

Install Python dependencies:

```powershell
.\.tools\Python38\python.exe -m pip install --upgrade pip
.\.tools\Python38\python.exe -m pip install -r scanning\script\requirements.txt pyinstaller
```

Download and extract portable NSIS:

```powershell
curl.exe -L `
  "https://sourceforge.net/projects/nsis/files/NSIS%203/3.10/nsis-3.10.zip/download" `
  -o ".tools\nsis-3.10.zip"

Expand-Archive -Force .tools\nsis-3.10.zip .tools\nsis
```

## Build Windows Artifacts

PowerShell execution policy may block local scripts. Use process-scoped bypass when needed:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass `
  -File .\installer\agent\build\build-windows.ps1
```

Create the administrator zip bundle:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass `
  -File .\installer\agent\build\package-windows.ps1 `
  -Version 1.0.0
```

Create the NSIS setup wizard:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass `
  -File .\installer\agent\build\build-windows-nsis.ps1 `
  -Version 1.0.0
```

If `installer\agent\windows\python-3.8.10-amd64.exe` exists, both the zip bundle and NSIS setup wizard include it. The installed agent itself is a frozen executable, but the bundled Python installer is available for target machines that need Python bootstrapping.

## Verify Windows Artifacts

Check the frozen agent starts:

```powershell
.\installer\agent\dist\windows-x64\spoting-agent.exe --help
```

Check the expected artifacts:

```powershell
Get-Item `
  installer\agent\dist\windows-x64\spoting-agent.exe, `
  installer\agent\dist\packages\spoting-agent-windows-x64-1.0.0.zip, `
  installer\agent\dist\packages\SPOTING-Agent-Setup-1.0.0.exe
```

Check that the zip contains the installer files:

```powershell
Add-Type -AssemblyName System.IO.Compression.FileSystem
[IO.Compression.ZipFile]::OpenRead(
  (Resolve-Path "installer\agent\dist\packages\spoting-agent-windows-x64-1.0.0.zip")
).Entries | Select-Object -ExpandProperty FullName
```

## Linux And macOS Builds

Build on each target OS family. PyInstaller does not cross-compile.

Linux:

```bash
python3 -m venv .venv
. .venv/bin/activate
pip install -r scanning/script/requirements.txt pyinstaller
./installer/agent/build/build-linux.sh
./installer/agent/build/package-linux.sh 1.0.0
```

macOS:

```bash
python3 -m venv .venv
. .venv/bin/activate
pip install -r scanning/script/requirements.txt pyinstaller
./installer/agent/build/build-macos.sh
./installer/agent/build/package-macos.sh 1.0.0
```

## Build Notes

- Windows uses Python `3.8.10` to preserve Windows 7 x64 compatibility.
- `python-dotenv` is pinned below `1.1.0` because newer versions no longer support Python 3.8.
- Build cache and tool home paths are kept under `.tools` to avoid user-profile permission issues.
- The Windows build includes `scanning\script\tools\openssl\openssl_api_rules.json` as PyInstaller data.
- The agent writes rotating logs to the configured `log_dir`; installers set or default this to each platform's agent log directory.
- The installer assumes the backend supports `POST /ejen/register`, `GET /ejen/{agent_id}/tugasan`, and `POST /ejen/hasil`.

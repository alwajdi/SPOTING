# SPOTING Installer Plan

## Scope

This plan focuses on `spoting-agent` first. The backend/server installer will be planned later.

Target model:

- One central SPOTING server on LAN.
- Many remote scanning agents.
- Backend/server runs on Linux.
- Agents run on Windows 7+ 64-bit, Windows Server, Ubuntu, RHEL/Rocky/Alma, and macOS.
- Agent runs with administrator/root privileges.
- Agent registration uses the existing `config.json` model with `backend_url` and `tapak_id`.
- Offline-first installation.
- Manual upgrades only.
- HTTP only for V1.
- Agent queues scan results locally when the backend is unavailable.

## Recommended V1 Approach

Build the agent as a native service/daemon per operating system. Do not run the agent in a container by default because its scanners need host-level visibility into processes, binaries, libraries, certificates, network services, and OS-specific APIs.

Use PyInstaller or an equivalent freezer to package the Python scanning agent into platform-specific binaries:

- Windows x64 legacy build for Windows 7+ and Windows Server.
- Linux x64 build for Ubuntu and RHEL-family distributions.
- macOS x64 build.
- macOS arm64 build.

PyInstaller is not a cross-compiler, so each artifact should be built on the matching OS family. For Linux, build on the oldest supported Linux baseline to avoid glibc compatibility issues on older distributions.

## Agent Release Bundle

Recommended release layout:

```text
spoting-agent-release-1.0.0/
├── windows-x64/
│   ├── spoting-agent.exe
│   ├── install-agent.ps1
│   ├── uninstall-agent.ps1
│   ├── status-agent.ps1
│   └── config.example.json
├── linux-x64/
│   ├── spoting-agent
│   ├── install-agent.sh
│   ├── uninstall-agent.sh
│   ├── status-agent.sh
│   ├── spoting-agent.service
│   └── config.example.json
├── macos-x64/
│   ├── spoting-agent
│   ├── install-agent.sh
│   ├── uninstall-agent.sh
│   ├── status-agent.sh
│   ├── com.spoting.agent.plist
│   └── config.example.json
├── macos-arm64/
│   └── same structure as macos-x64
├── checksums.txt
├── RELEASE_NOTES.md
└── INSTALL.md
```

Each installer should be idempotent: running it again should update files and restart the service without duplicating service registrations.

## Current Agent Configuration

The current agent reads `scanning/script/config.json`:

```json
{
  "backend_url": "http://192.168.0.13:8000",
  "tapak_id": 1
}
```

For V1, keep this model. The installer should ask for or accept:

- `backend_url`, for example `http://192.168.0.13:8000`
- `tapak_id`, the site ID assigned in SPOTING

Recommended installed config locations:

```text
Windows: C:\ProgramData\SPOTING Agent\config.json
Linux:   /etc/spoting-agent/config.json
macOS:   /Library/Preferences/spoting-agent/config.json
```

The agent code should be updated so it can read config from an explicit path:

1. Command-line argument: `--config /path/to/config.json`
2. Environment variable: `SPOTING_AGENT_CONFIG`
3. Fallback: local `config.json`

This is important because services do not always start in the same working directory as the executable.

## Agent Runtime Directories

Windows:

```text
C:\Program Files\SPOTING Agent\          executable and bundled assets
C:\ProgramData\SPOTING Agent\config.json config
C:\ProgramData\SPOTING Agent\queue\      offline result queue
C:\ProgramData\SPOTING Agent\logs\       logs
```

Linux:

```text
/opt/spoting-agent/             executable and bundled assets
/etc/spoting-agent/config.json  config
/var/lib/spoting-agent/queue/   offline result queue
/var/log/spoting-agent/         optional file logs
```

macOS:

```text
/Library/Application Support/SPOTING Agent/   executable and bundled assets
/Library/Preferences/spoting-agent/config.json config
/Library/Application Support/SPOTING Agent/queue/ offline result queue
/Library/Logs/SPOTING Agent/ logs
```

## Windows Agent Installer

Use PowerShell for V1.

The installer should:

1. Require Administrator.
2. Create install, config, queue, and log directories.
3. Copy `spoting-agent.exe`.
4. Write `config.json` from provided `backend_url` and `tapak_id`.
5. Register `spoting-agent` as a Windows Service.
6. Start the service.
7. Confirm service status.

Recommended service name:

```text
spoting-agent
```

Recommended display name:

```text
SPOTING Agent
```

Windows 7 impact:

- Use a conservative Windows x64 build.
- Use Python 3.8-compatible dependencies if keeping Windows 7 support.
- Include runtime DLLs required by the frozen executable.
- Test on actual Windows 7 or Windows Server versions that represent the support baseline.
- Avoid relying on modern Windows APIs in installer scripts or agent code.

## Linux Agent Installer

Use `systemd` for Ubuntu and RHEL/Rocky/Alma.

The installer should:

1. Require root or sudo.
2. Detect architecture and distribution.
3. Create install, config, queue, and log directories.
4. Copy the `spoting-agent` binary.
5. Write `/etc/spoting-agent/config.json`.
6. Install `/etc/systemd/system/spoting-agent.service`.
7. Run `systemctl daemon-reload`.
8. Enable and start `spoting-agent`.
9. Show `systemctl status spoting-agent`.

Recommended service unit:

```ini
[Unit]
Description=SPOTING Agent
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
ExecStart=/opt/spoting-agent/spoting-agent --config /etc/spoting-agent/config.json
Restart=always
RestartSec=10
WorkingDirectory=/opt/spoting-agent
Environment=PYTHONUNBUFFERED=1

[Install]
WantedBy=multi-user.target
```

### systemd Impacts To Know

`systemd` is the right choice for Ubuntu and RHEL-family distributions, but it affects implementation:

- Services do not inherit a normal interactive shell environment. The agent must not depend on the user's current directory, shell profile, or manually activated virtual environment.
- Use absolute paths in `ExecStart`, config, queue, and log paths.
- `WorkingDirectory` should be explicit because the current agent reads `config.json` from the current directory.
- Logs written to stdout/stderr go to journald and can be viewed with `journalctl -u spoting-agent`.
- If file logs are also needed, the agent should explicitly write to `/var/log/spoting-agent`.
- Running as root gives broad host visibility but increases risk. For V1 this is acceptable because the scanner needs privileged inspection, but the service file should avoid unnecessary writable paths.
- `Restart=always` means repeated crashes will restart the agent. Add backoff in the agent loop, which it already mostly does with sleep/retry behavior.
- `network-online.target` helps delay startup until networking is available, but it does not guarantee the SPOTING backend is reachable. The agent must keep retrying.
- SELinux on RHEL/Rocky/Alma may block unexpected paths or scanner behavior. Start with standard paths under `/opt`, `/etc`, `/var/lib`, and `/var/log`; test on enforcing SELinux.
- If scanners invoke external commands such as `strings`, `ldd`, `nm`, or `sslscan`, those tools must either be bundled, installed as prerequisites, or conditionally disabled with clear errors.

## macOS Agent Installer

Use a shell installer for V1 and `launchd` as a LaunchDaemon.

The installer should:

1. Require root via `sudo`.
2. Create application support, config, queue, and log directories.
3. Copy the `spoting-agent` binary.
4. Write config with `backend_url` and `tapak_id`.
5. Install `/Library/LaunchDaemons/com.spoting.agent.plist`.
6. Load and start the daemon with `launchctl`.
7. Confirm the daemon is running.

Recommended LaunchDaemon label:

```text
com.spoting.agent
```

macOS impacts:

- Modern macOS security controls may restrict full-disk, network, process, or keychain/certificate visibility.
- For V1 shell install, document any manual Privacy & Security permissions needed.
- Long term, a signed and notarized `.pkg` is preferable for enterprise deployment, but shell install is acceptable for V1.
- Build separate x64 and arm64 artifacts unless a universal binary build process is added.

## Offline Result Queue

The agent should not lose scan output if the backend is offline.

Recommended behavior:

1. Scanner produces result.
2. Agent attempts upload.
3. If upload fails, agent writes a queue item to disk.
4. On each polling cycle, agent retries queued uploads before or after polling new tasks.
5. When upload succeeds, agent deletes the queue item.

Recommended queue item:

```json
{
  "created_at": "2026-07-28T00:00:00Z",
  "profil_tugasan_id": 123,
  "agent_id": 5,
  "machine_id": "abc",
  "attempt_count": 0,
  "last_error": null,
  "hasil": []
}
```

Use atomic writes:

1. Write to `*.tmp`.
2. Flush and close.
3. Rename to `*.json`.

This avoids corrupt queue files if the machine loses power.

## Agent Code Changes Needed Before Installer

Minimum changes:

- Add configurable config path.
- Add queue directory config.
- Add log directory config or structured stdout logging.
- Add durable offline upload queue.
- Mark task failure to backend when a scanner fails, if backend supports it.
- Avoid infinite duplicate registration if the backend creates a new agent row every restart.
- Make scanner subprocess dependencies explicit per OS.

Recommended config shape:

```json
{
  "backend_url": "http://192.168.0.13:8000",
  "tapak_id": 1,
  "queue_dir": "/var/lib/spoting-agent/queue",
  "poll_interval_seconds": 10,
  "upload_retry_seconds": 30,
  "log_level": "INFO"
}
```

Windows config should use Windows paths:

```json
{
  "backend_url": "http://192.168.0.13:8000",
  "tapak_id": 1,
  "queue_dir": "C:\\ProgramData\\SPOTING Agent\\queue",
  "poll_interval_seconds": 10,
  "upload_retry_seconds": 30,
  "log_level": "INFO"
}
```

## Build Matrix

Recommended V1 build matrix:

```text
windows-legacy-x64  Windows 7+ x64, Python 3.8-compatible dependency set
linux-x64           Oldest practical Ubuntu/RHEL-compatible build baseline
macos-x64           Intel macOS
macos-arm64         Apple Silicon macOS
```

If Linux support needs to include both very old and modern enterprise distributions, split Linux into separate builds:

```text
linux-glibc-old-x64
linux-glibc-modern-x64
```

## Manual Upgrade

Upgrade should be simple:

1. Stop service.
2. Replace binary and bundled assets.
3. Preserve config and queue.
4. Start service.
5. Show health/status.

Never delete queue data during upgrade.

## Uninstall

Default uninstall should:

- Stop and remove the service/daemon.
- Remove executable files.
- Preserve config, logs, and queue by default.

Optional purge mode:

- Remove config.
- Remove logs.
- Remove queue.

Use an explicit flag such as `--purge-data` or `-PurgeData`.

## Validation Checklist

Before shipping an agent installer:

- Install succeeds from an offline bundle.
- Service starts after reboot.
- Agent reads config from the installed config path.
- Agent registers with backend using configured `tapak_id`.
- Agent polls tasks from backend.
- Each supported scanner either runs successfully or reports a clear missing-prerequisite error.
- Upload succeeds when backend is online.
- Queue file is created when backend is offline.
- Queue file is uploaded and removed when backend returns.
- Manual upgrade preserves config and queue.
- Uninstall preserves data by default.
- Purge uninstall removes local agent data.

## Backend Assumptions For Agent V1

The backend must continue to support:

- `POST /ejen/register`
- `GET /ejen/{agent_id}/tugasan`
- `POST /ejen/hasil`

Recommended backend improvement for later:

- Register agents by stable `machine_id` plus `tapak_id` so restarting the agent does not create duplicate agent rows.
- Add authenticated agent credentials after registration.
- Add endpoint for agent health heartbeat.
- Add endpoint for scanner prerequisite/status reporting.

## Deferred Backend Installer

The backend/server installer will be designed separately. Current direction:

- Linux only.
- Podman-first.
- Ubuntu and RHEL/Rocky/Alma.
- Offline-first.
- Installs PostgreSQL for SPOTING.
- Preserves database on uninstall by default.
- Deletes generated reports older than 90 days.
- HTTP on LAN for V1.

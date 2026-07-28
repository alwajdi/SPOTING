# SPOTING Codebase Summary

## Overview

SPOTING is a full-stack security scanning and reporting system. It combines:

- A FastAPI backend that manages organizations, sites, profiles, scan tasks, agents, scan results, reports, users, and dashboard data.
- A Vue 3/Vite frontend for administrators and users to configure the organization hierarchy, manage scan profiles/tasks, view dashboard health, and manage accounts.
- A Python scanning agent that registers itself with the backend, polls for assigned scan tasks, runs local/network scanners, and uploads results.
- PostgreSQL schema and deployment scripts for installing, operating, backing up, and restoring the application on an Ubuntu server.

The application language and domain terms are mostly Malay. Important domain terms include `organisasi` for organization, `sub_organisasi` for sub-organization, `tapak` for site, `profil` for scan profile, `tugasan` for task, `ejen` for agent, and `hasil_imbasan` for scan result.

## Repository Layout

```text
.
├── backend/        FastAPI application, SQLAlchemy models, services, APIs, reports, migrations
├── frontend/       Vue 3 admin/user interface built with Vite
├── scanning/       Python scanning agent and scanner modules
├── database/       PostgreSQL initialization schema and hash helper SQL
├── scripts/        Ubuntu deployment, update, health check, backup, and restore scripts
├── main.py         Small standalone FastAPI placeholder entry point
└── README.md       Minimal project title only
```

## Backend

The main backend application is in `backend/app/main.py`. It creates a FastAPI app, enables permissive CORS, registers SQLAlchemy models, includes API routers, exposes `/` and `/health`, and starts an APScheduler background scheduler during application startup.

The backend depends on a `DATABASE_URL` environment variable. Database access is configured in `backend/app/database/session.py` using SQLAlchemy's `create_engine`, `sessionmaker`, and declarative `Base`.

Main API areas:

- `/auth`: login, password change, user creation, user listing, profile updates, activation/deactivation, password reset, and deletion.
- `/dashboard`: summary counts, organization performance, and profile health.
- `/organisasi`: organization CRUD under customers.
- `/sub-organisasi`: sub-organization CRUD under organizations.
- `/tapak`: site CRUD under sub-organizations.
- `/profil`: scan profile CRUD under sites.
- `/tugasan`: task CRUD, assign/remove tasks to profiles, and trigger scan execution.
- `/jenis_tugasan`: task type listing.
- `/ejen`: agent registration, agent task polling, scan result upload, and task failure marking.
- `/report`: report generation for a profile.

The service layer under `backend/app/services/` contains most business logic. It handles code generation for hierarchy records, task assignment, execution status changes, dashboard aggregation, scan result persistence, and report generation.

## Backend Data Model

The PostgreSQL schema in `database/spoting_schema.sql` defines the main tables:

- `pelanggan`: customer records.
- `organisasi`: organizations under a customer.
- `sub_organisasi`: sub-organizations under an organization.
- `tapak`: sites under sub-organizations.
- `profil`: scan profiles under sites, including execution type, schedule time, and execution status.
- `tugasan`: scan task definitions, with task code, type, protocol, and IP range fields.
- `jenis_tugasan`: task categories.
- `x_profil_tugasan`: join table assigning tasks to profiles and tracking task status.
- `status`: status lookup table.
- `ejen`: registered scanning agents tied to sites.
- `hasil_imbasan`: JSON scan results submitted by agents, with hash fields for chained result integrity.
- `users`: login/account management data.

Alembic migration files also exist under `backend/alembic/`.

## Scan Scheduling And Execution Flow

There are two main execution flows:

1. Immediate/profile-driven execution:
   - A task is assigned to a profile through backend APIs.
   - If the profile execution type is `IMMEDIATE`, the profile status is set to `in process`.
   - Agents registered for the same `tapak` poll `/ejen/{agent_id}/tugasan`.
   - The backend returns pending task assignments for profiles that are `in process`.
   - The agent runs the matching scanner and uploads results to `/ejen/hasil`.
   - The backend marks task assignments complete and marks the profile as completed once all tasks are done.

2. Scheduled execution:
   - Profiles with `execution_type == "SCHEDULED"`, a `scheduled_at` value, and status `telah dijadualkan` are loaded by `backend/app/scheduler/profile_scheduler.py`.
   - APScheduler schedules a one-time job for each matching profile.
   - At run time, the job sets the profile status to `in process`, making its pending tasks available to polling agents.

## Scanning Agent

The scanning agent entry point is `scanning/script/agent.py`. It reads `scanning/script/config.json`, registers itself with the backend using its local IP address and configured `tapak_id`, then loops forever:

1. Poll backend for pending tasks.
2. Dispatch each task by its `kod`.
3. Run the matching scanner.
4. Submit the result JSON back to the backend.

Task dispatch is defined in `scanning/script/common/scanner_dispatcher.py`. Supported task codes include:

- `BIN_USED`: inspect running binaries.
- `BIN_DISK`: inspect binaries on disk.
- `LIBRARIES`: inspect libraries.
- `CERT_KEYS`: inspect certificates and keys.
- `EXEC_SCRIPT`: inspect executable/script code.
- `KERNEL_MODULES`: inspect kernel modules.
- `NETWORK_PROTOCOL`: scan TLS/network protocol targets.
- `NETWORK_APP`: inspect network applications.
- `WEB_APP`: inspect web applications.

The scanner modules use common helpers under `scanning/script/common/` for binary inventory, platform-specific OS behavior, crypto API detection, TLS scanning, certificate parsing, result export, and confidence scoring.

The crypto detection logic combines:

- API rule databases for libraries such as OpenSSL, wolfSSL, NSS, mbedTLS, libsodium, libgcrypt, GnuTLS, and Botan.
- Binary strings/symbols/imports.
- Library dependency inspection.
- Algorithm metadata such as primitive, key length, mode, curve, hash, protocol version, and deprecated status.

The `scanning/script/tools/` directory contains helper scripts and JSON databases used to extract, clean, and generate crypto API rules for supported crypto libraries. Cleaned and generated rule databases are stored under `scanning/databases/`.

## Frontend

The frontend is a Vue 3 application in `frontend/`, built with Vite. It uses Vue Router, Axios, Pinia, lucide icons, Iconify, Flatpickr, and Vitest.

Key frontend areas:

- `frontend/src/main.js`: app bootstrap.
- `frontend/src/router/index.js`: hash-based routes.
- `frontend/src/router/guards.js`: session token, role, and forced-password-change route guards.
- `frontend/src/services/api.js`: Axios client using `VITE_API_URL` and Bearer tokens from `sessionStorage`.
- `frontend/src/features/auth/`: login and password change screens.
- `frontend/src/layout/AdminLayout.vue`: authenticated application layout.
- `frontend/src/features/configuration/`: dashboard, organization hierarchy, profiles, tasks, and account management pages.
- `frontend/src/features/profile/`: profile user page.
- `frontend/src/ui/`: reusable UI components such as tables, buttons, modals, cards, forms, pagination, toolbar, status pill, and toast.
- `frontend/src/i18n/`: Malay UI translations.

Routes are grouped around `/admin`, with protected admin/user pages for dashboard, configuration hierarchy, profiles, tasks, profile user info, and account management.

## Reporting

Reports are generated by `backend/app/services/report_service.py` from stored scan results for a selected profile.

Supported report formats:

- Default Excel report: written as `reports/<profile>.xlsx`.
- CycloneDX JSON report: written as `reports/<profile>-cyclonedx.json`.

Report rows/components include profile name/code, task name/code, agent IP, process, PID, protocol, remote endpoint, executable path, role, crypto details, script path, and scan time when those fields exist in the scan result payload.

## Deployment And Operations

The `scripts/` directory targets Ubuntu server deployment:

- `first_setup.sh`: installs basic prerequisites, clones the SPOTING repository, and launches setup.
- `setup_server.sh`: installs OS packages, PostgreSQL, Node, Python dependencies, Apache, backend service files, database setup, and frontend deployment.
- `update_project.sh`: pulls latest code, reinstalls backend/frontend dependencies, rebuilds the frontend, deploys static files, restarts services, and runs health checks.
- `health_check.sh`: checks recent Git commits, backend health, Apache proxy health, service status, and server IP.
- `backup_database.sh`: creates a timestamped PostgreSQL dump.
- `restore_database.sh`: restores a supplied SQL backup into the `spoting` database.

The frontend build is deployed to `/var/www/html`, and the backend is expected to run as a `spoting` systemd service behind Apache.

## Tests

Frontend Vitest tests exist under `frontend/tests/` for API behavior, router guards, login/change-password flows, dashboard content, account management, organization hierarchy pages, profile pages, and task assignment modals.

No backend test suite was found in the repository during this pass.

## Notable Observations

- `README.md` currently contains only the project title, so operational understanding must come from the code and scripts.
- The root-level `main.py` is a minimal FastAPI placeholder returning `CBOM Scanner Backend Running`; the real backend app is `backend/app/main.py`.
- `backend/requirements.txt` appears to contain UTF-16/null-byte encoded text when read normally, while the root `requirements.txt` is tiny. Dependency installation may need encoding cleanup or use of the correct requirements file.
- `scanning/script/config.json` contains a hard-coded backend URL and `tapak_id`, so agent deployments need per-site configuration.
- The backend uses permissive CORS with `allow_origin_regex=".*"`.
- Authentication appears session-token oriented in the frontend, but the backend auth code should be reviewed before production use to confirm token handling, password storage, and route authorization are complete.

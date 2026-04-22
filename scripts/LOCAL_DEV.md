# Local Dev Scripts

This repository includes a small set of PowerShell and WSL helper scripts for the local RAGFlow workflow used on Windows.

## What These Scripts Start

The local flow is hybrid:

- Docker runs dependency services from [docker/docker-compose-base.yml](D:/Work/Projects/ragflowjy/docker/docker-compose-base.yml), such as MySQL, Redis, MinIO, Infinity/ES, and embedding services.
- WSL runs the main application from source:
  - backend via `bash docker/launch_backend_service.sh`
  - frontend via `npm run dev` in [web](D:/Work/Projects/ragflowjy/web)

The default local endpoints are:

- Frontend: `http://127.0.0.1:9222`
- Backend: `http://127.0.0.1:9380`

## Main Scripts

- [start_ragflow_local.ps1](D:/Work/Projects/ragflowjy/scripts/start_ragflow_local.ps1)
  Starts Docker dependencies if needed, then starts local backend and frontend runners.
- [restart_ragflow_local.ps1](D:/Work/Projects/ragflowjy/scripts/restart_ragflow_local.ps1)
  Restarts `frontend`, `backend`, or `all`, then checks local readiness.
- [stop_ragflow_local.ps1](D:/Work/Projects/ragflowjy/scripts/stop_ragflow_local.ps1)
  Stops local runners and optionally stops or removes Docker dependencies.

## Short Alias Scripts

These are thin wrappers around the main scripts:

- [rf-start.ps1](D:/Work/Projects/ragflowjy/scripts/rf-start.ps1)
- [rf-stop.ps1](D:/Work/Projects/ragflowjy/scripts/rf-stop.ps1)
- [rf-front.ps1](D:/Work/Projects/ragflowjy/scripts/rf-front.ps1)
- [rf-back.ps1](D:/Work/Projects/ragflowjy/scripts/rf-back.ps1)
- [rf-all.ps1](D:/Work/Projects/ragflowjy/scripts/rf-all.ps1)

## Common Commands

Run these from the repo root:

```powershell
cd D:\Work\Projects\ragflowjy
```

Start everything:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\rf-start.ps1
```

Restart only the frontend after a TypeScript/React change:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\rf-front.ps1
```

Restart only the backend after a Python change:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\rf-back.ps1
```

Restart both frontend and backend:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\rf-all.ps1
```

Stop local runners but keep Docker dependencies:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\rf-stop.ps1
```

Stop local runners and also stop Docker dependencies:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\rf-stop.ps1 -DownDocker
```

## Useful Flags

Most scripts support these flags:

- `-Distro Ubuntu-24.04`
  Selects the WSL distro to use.
- `-SkipDocker`
  Skips `docker compose up -d`. Useful when you only changed frontend code and dependencies are already running.
- `-WaitTimeoutSec 180`
  Controls readiness wait time.

Backend-related scripts also support:

- `-WorkerCount 2`
  Sets the worker count passed into the backend launch flow.

Frontend-related scripts also support:

- `-NoProxy`
  Disables automatic startup of the `9222` proxy helper.

## Recommended Daily Workflow

For frontend-only work:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\rf-front.ps1 -SkipDocker
```

For backend-only work:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\rf-back.ps1
```

For coordinated backend + frontend changes:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\rf-all.ps1
```

## Logs and PID Files

The scripts store logs and PID files in [\.codex-logs](D:/Work/Projects/ragflowjy/.codex-logs):

- `frontend_runner.log`
- `backend_runner.log`
- `frontend_runner.pid`
- `backend_runner.pid`
- `proxy_9222.pid`

Useful checks:

```powershell
Get-Content .\.codex-logs\frontend_runner.log -Tail 50
Get-Content .\.codex-logs\backend_runner.log -Tail 50
Invoke-WebRequest -UseBasicParsing http://127.0.0.1:9222/ | Select-Object StatusCode
Invoke-WebRequest -UseBasicParsing http://127.0.0.1:9380/ | Select-Object StatusCode
```

## Notes

- `start_ragflow_local.ps1` is the main "bring the environment up" entrypoint.
- `restart_ragflow_local.ps1` is the best choice for normal iterative development.
- The alias scripts exist only to reduce typing; they intentionally contain no extra logic.

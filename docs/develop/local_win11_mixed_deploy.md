# Run RAGFlowJY On Windows 11 With Mixed Deployment

This guide records a working local deployment flow for `ragflowjy` on Windows 11 using:

- Windows 11 + Docker Desktop
- WSL2 Ubuntu 24.04
- Docker for infrastructure services and TEI embedding
- Source mode for the backend and frontend

This mode is suitable when you want:

- fast code changes to take effect
- local debugging for backend and frontend
- local embedding with TEI
- later connecting a chat model by OpenAI API key or Gemini API key in the UI

## Architecture

The deployment is split into two parts:

- Docker services:
  - MySQL
  - Redis
  - MinIO
  - Elasticsearch
  - TEI embedding service
- Source-mode services in WSL:
  - `ragflow_server.py`
  - `task_executor.py`
  - frontend Vite dev server

## 1. Prerequisites

Install the following on Windows:

- Docker Desktop
- WSL2
- Ubuntu 24.04 in WSL

Recommended Docker Desktop settings:

- use WSL2 backend
- allow enough memory for Elasticsearch and TEI

Recommended machine resources:

- at least 32 GB RAM
- 64 GB RAM is better if you use `BAAI/bge-m3`

## 2. Open The Project In WSL

This guide assumes the repository is located at:

```text
D:\Work\Projects\ragflowjy
```

In WSL it is:

```bash
/mnt/d/Work/Projects/ragflowjy
```

## 3. Install Runtime Dependencies In WSL

Run these commands in Ubuntu:

```bash
sudo apt update
sudo apt install -y python3 python3-pip python3-venv build-essential pkg-config libjemalloc-dev curl git

curl -LsSf https://astral.sh/uv/install.sh | sh
source ~/.bashrc

curl -fsSL https://deb.nodesource.com/setup_20.x | sudo -E bash -
sudo apt-get install -y nodejs
```

## 4. Install Project Dependencies

Run in WSL:

```bash
cd /mnt/d/Work/Projects/ragflowjy
export PYTHONPATH=$(pwd)

uv sync --python 3.12 --all-extras
uv run download_deps.py
```

Then install frontend dependencies:

```bash
cd /mnt/d/Work/Projects/ragflowjy/web
npm install
```

## 5. Enable Local TEI Embedding

The following values are used in [`docker/.env`](/D:/Work/Projects/ragflowjy/docker/.env):

```env
COMPOSE_PROFILES=${COMPOSE_PROFILES},tei-cpu
TEI_MODEL=${TEI_MODEL:-BAAI/bge-m3}
TEI_PORT=6380
```

This enables local TEI with `BAAI/bge-m3`.

Notes:

- `BAAI/bge-m3` is suitable for Chinese and multilingual documents
- it needs much more RAM than `bge-small-en-v1.5`

## 6. Verify Service Config

The mixed deployment uses `localhost` endpoints in [`conf/service_conf.yaml`](/D:/Work/Projects/ragflowjy/conf/service_conf.yaml).

The important values are:

```yaml
mysql.host: localhost
redis.host: localhost:6379
minio.host: localhost:9000
es.hosts: http://localhost:1200
user_default_llm.default_models.embedding_model.base_url: http://localhost:6380
user_default_llm.default_models.embedding_model.name: bge-m3
```

## 7. Start Infrastructure Services

From Windows PowerShell in the repo root:

```powershell
docker compose -f docker\docker-compose-base.yml up -d
```

This should start:

- MySQL on `3306`
- Redis on `6379`
- MinIO on `9000` and `9001`
- Elasticsearch on `1200`
- TEI on `6380`

You can check containers with:

```powershell
docker compose -f docker\docker-compose-base.yml ps
```

## 8. One-Command Start And Stop

For daily use on Windows PowerShell, the recommended way is to use the helper scripts in [`scripts/`](/D:/Work/Projects/ragflowjy/scripts).

Start the full local stack:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\start_ragflow_local.ps1 -WorkerCount 2
```

Stop the local stack:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\stop_ragflow_local.ps1
```

Useful variants:

- Start with more task executors:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\start_ragflow_local.ps1 -WorkerCount 4
```

- Stop services and also bring Docker containers fully down:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\stop_ragflow_local.ps1 -DownDocker
```

What these scripts do:

- start or stop Docker infrastructure services
- start or stop backend and task executors inside WSL
- start or stop the frontend dev server inside WSL
- create a local `9222` proxy only when needed

The scripts added for this flow are:

- [`scripts/start_ragflow_local.ps1`](/D:/Work/Projects/ragflowjy/scripts/start_ragflow_local.ps1)
- [`scripts/stop_ragflow_local.ps1`](/D:/Work/Projects/ragflowjy/scripts/stop_ragflow_local.ps1)
- [`scripts/start_ragflow_local.sh`](/D:/Work/Projects/ragflowjy/scripts/start_ragflow_local.sh)
- [`scripts/stop_ragflow_local.sh`](/D:/Work/Projects/ragflowjy/scripts/stop_ragflow_local.sh)

## 9. Manual Start Backend And Task Executor

Open a WSL terminal and run:

```bash
cd /mnt/d/Work/Projects/ragflowjy
source /root/.local/bin/env
export PYTHONPATH=$(pwd)
bash docker/launch_backend_service.sh
```

This script now:

- reads `docker/.env` correctly even if the file uses Windows `CRLF`
- prefers `.venv/bin/python` when available

Expected behavior:

- backend startup is slow on first load
- `task_executor.py` usually becomes ready first
- `ragflow_server.py` may take around 1 minute or a bit longer

When startup succeeds, backend listens on:

```text
http://127.0.0.1:9380
```

Notes:

- `http://127.0.0.1:9380/` returns `404`, and that is normal
- root path is not the UI entry

## 10. Manual Start Frontend

Open another WSL terminal and run:

```bash
cd /mnt/d/Work/Projects/ragflowjy/web
npm run dev
```

When startup succeeds, frontend listens on:

```text
http://127.0.0.1:9222
```

If Windows cannot access `127.0.0.1:9222` directly while WSL can, a fallback proxy script is available:

- [`proxy_9222.ps1`](/D:/Work/Projects/ragflowjy/proxy_9222.ps1)

## 11. Service URLs

After startup:

- frontend: `http://127.0.0.1:9222`
- backend API: `http://127.0.0.1:9380`
- backend health endpoint: `http://127.0.0.1:9380/system/healthz`
- MinIO API: `http://127.0.0.1:9000`
- MinIO console: `http://127.0.0.1:9001`
- Elasticsearch: `http://127.0.0.1:1200`
- TEI embedding: `http://127.0.0.1:6380`

## 12. Initialize Admin User

If you need the superuser account, run in WSL:

```bash
cd /mnt/d/Work/Projects/ragflowjy
source /root/.local/bin/env
export PYTHONPATH=$(pwd)
uv run python api/ragflow_server.py --init-superuser
```

Default credentials:

- email: `admin@ragflow.io`
- password: `admin`

Login page:

```text
http://127.0.0.1:9222/login
```

## 13. Model Setup Strategy

This deployment separates model roles:

- embedding model:
  - local TEI
  - `BAAI/bge-m3`
- chat model:
  - configure later in the UI with OpenAI API key or Gemini API key

Important:

- TEI only solves embedding
- query and chat still need a valid chat model
- if no chat model is configured, the chat page may show errors like:
  - `` `llm_id` ... doesn't exist ``

Recommended UI setup:

- keep embedding model as local `bge-m3` or `BAAI/bge-m3@Builtin`
- set a valid chat model after adding your OpenAI or Gemini API key

## 14. Startup Order For Daily Development

Use this order:

1. Preferred:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\start_ragflow_local.ps1 -WorkerCount 2
```

2. Manual mode if you are debugging startup details:

Start Docker infrastructure:

```powershell
docker compose -f docker\docker-compose-base.yml up -d
```

3. Start backend and task executor in WSL:

```bash
cd /mnt/d/Work/Projects/ragflowjy
source /root/.local/bin/env
export PYTHONPATH=$(pwd)
bash docker/launch_backend_service.sh
```

4. Start frontend in another WSL terminal:

```bash
cd /mnt/d/Work/Projects/ragflowjy/web
npm run dev
```

5. Open the frontend:

```text
http://127.0.0.1:9222
```

## 15. Stop Services

Preferred:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\stop_ragflow_local.ps1
```

Or fully stop and remove the running Docker stack:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\stop_ragflow_local.ps1 -DownDocker
```

Manual mode:

To stop source-mode services:

- press `Ctrl+C` in the WSL terminals that run backend and frontend

To stop Docker services:

```powershell
docker compose -f docker\docker-compose-base.yml down
```

Do not use `down -v` unless you intentionally want to remove local data volumes.

## 16. Common Issues

### Frontend opens, but backend root path shows 404

This is normal.

Use:

- frontend UI: `http://127.0.0.1:9222`
- health endpoint: `http://127.0.0.1:9380/system/healthz`

### TEI is running, but chat page still fails

This is also expected if no chat model is configured yet.

TEI only provides embeddings.

### `Realtime synonym is disabled, since no redis connection.`

If Redis container is healthy and `localhost:6379` is reachable from WSL, this warning can come from an earlier startup attempt.

Check Redis with:

```bash
cd /mnt/d/Work/Projects/ragflowjy
source /root/.local/bin/env
uv run python - <<'PY'
import valkey
r = valkey.StrictRedis(host='localhost', port=6379, db=1, password='infini_rag_flow', decode_responses=True)
print(r.ping())
PY
```

### WSL can open frontend, but Windows cannot open `127.0.0.1:9222`

Use the fallback local proxy script:

- [`proxy_9222.ps1`](/D:/Work/Projects/ragflowjy/proxy_9222.ps1)

### Startup script fails because `.env` uses CRLF

This repo already includes a fix in:

- [`docker/launch_backend_service.sh`](/D:/Work/Projects/ragflowjy/docker/launch_backend_service.sh)

### `llm_id ... doesn't exist` on the chat page

This usually means:

- the default chat model points to a stale model id
- or no valid `chat` model is configured for the current tenant

Fix it in the UI by setting a valid default chat model after you configure the OpenAI or Gemini API key.

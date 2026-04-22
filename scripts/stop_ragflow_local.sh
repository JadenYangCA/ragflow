#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
LOG_DIR="${REPO_ROOT}/.codex-logs"

stop_pid_file() {
  local pid_file="$1"
  local name="$2"

  if [ ! -f "${pid_file}" ]; then
    return 0
  fi

  local pid
  pid="$(tr -d '[:space:]' < "${pid_file}")"
  rm -f "${pid_file}"

  if [ -z "${pid}" ]; then
    return 0
  fi

  if kill -0 "${pid}" 2>/dev/null; then
    echo "Stopping ${name} PID ${pid}"
    kill -TERM "${pid}" 2>/dev/null || true
    for _ in $(seq 1 20); do
      if ! kill -0 "${pid}" 2>/dev/null; then
        break
      fi
      sleep 1
    done
    if kill -0 "${pid}" 2>/dev/null; then
      kill -KILL "${pid}" 2>/dev/null || true
    fi
  fi
}

stop_pid_file "${LOG_DIR}/frontend_runner.pid" "frontend runner"
stop_pid_file "${LOG_DIR}/backend_runner.pid" "backend runner"

pkill -f 'api/ragflow_server.py' 2>/dev/null || true
pkill -f 'rag/svr/task_executor.py' 2>/dev/null || true
pkill -f 'vite --host' 2>/dev/null || true
pkill -f 'node .*vite' 2>/dev/null || true


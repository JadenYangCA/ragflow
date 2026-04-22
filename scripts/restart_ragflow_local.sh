#!/usr/bin/env bash

set -euo pipefail

TARGET="all"
WS_COUNT="2"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --target)
      TARGET="${2:-}"
      shift 2
      ;;
    --workers)
      WS_COUNT="${2:-}"
      shift 2
      ;;
    *)
      echo "Unknown argument: $1" >&2
      exit 1
      ;;
  esac
done

case "${TARGET}" in
  all|frontend|backend)
    ;;
  *)
    echo "Unsupported target: ${TARGET}" >&2
    exit 1
    ;;
esac

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
LOG_DIR="${REPO_ROOT}/.codex-logs"
DOCKER_ENV_FILE="${REPO_ROOT}/docker/.env"

mkdir -p "${LOG_DIR}"

if [ -f /root/.local/bin/env ]; then
  # shellcheck disable=SC1091
  source /root/.local/bin/env
fi

export PYTHONPATH="${REPO_ROOT}"

load_compose_profiles() {
  if [ ! -f "${DOCKER_ENV_FILE}" ]; then
    return 0
  fi

  local profiles
  profiles="$(
    grep -E '^[[:space:]]*COMPOSE_PROFILES=' "${DOCKER_ENV_FILE}" \
      | sed -E 's/^[[:space:]]*COMPOSE_PROFILES=//' \
      | sed -E 's/\$\{COMPOSE_PROFILES\},?//g' \
      | sed -E 's/\$\{[^}]+\}//g' \
      | tr -d '\r' \
      | tr ',' '\n' \
      | sed -E 's/^[[:space:]]+|[[:space:]]+$//g' \
      | sed '/^$/d' \
      | awk '!seen[$0]++' \
      | paste -sd ',' -
  )"
  if [ -n "${profiles}" ]; then
    export COMPOSE_PROFILES="${profiles}"
  fi
}

is_pid_running() {
  local pid_file="$1"
  if [ ! -f "${pid_file}" ]; then
    return 1
  fi

  local pid
  pid="$(tr -d '[:space:]' < "${pid_file}")"
  if [ -z "${pid}" ]; then
    return 1
  fi

  kill -0 "${pid}" 2>/dev/null
}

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

stop_backend() {
  stop_pid_file "${LOG_DIR}/backend_runner.pid" "backend runner"
  pkill -f 'api/ragflow_server.py' 2>/dev/null || true
  pkill -f 'rag/svr/task_executor.py' 2>/dev/null || true
}

stop_frontend() {
  stop_pid_file "${LOG_DIR}/frontend_runner.pid" "frontend runner"
  pkill -f 'vite --host' 2>/dev/null || true
  pkill -f 'node .*vite' 2>/dev/null || true
}

start_backend() {
  local pid_file="${LOG_DIR}/backend_runner.pid"
  local log_file="${LOG_DIR}/backend_runner.log"

  if is_pid_running "${pid_file}"; then
    echo "Backend runner already running with PID $(cat "${pid_file}")"
    return 0
  fi

  (
    cd "${REPO_ROOT}"
    export WS="${WS_COUNT}"
    setsid bash docker/launch_backend_service.sh > "${log_file}" 2>&1 < /dev/null &
    echo $! > "${pid_file}"
  )

  echo "Started backend runner with PID $(cat "${pid_file}")"
}

start_frontend() {
  local pid_file="${LOG_DIR}/frontend_runner.pid"
  local log_file="${LOG_DIR}/frontend_runner.log"

  if is_pid_running "${pid_file}"; then
    echo "Frontend runner already running with PID $(cat "${pid_file}")"
    return 0
  fi

  (
    cd "${REPO_ROOT}/web"
    setsid npm run dev > "${log_file}" 2>&1 < /dev/null &
    echo $! > "${pid_file}"
  )

  echo "Started frontend runner with PID $(cat "${pid_file}")"
}

load_compose_profiles

case "${TARGET}" in
  frontend)
    stop_frontend
    start_frontend
    ;;
  backend)
    stop_backend
    start_backend
    ;;
  all)
    stop_frontend
    stop_backend
    start_backend
    start_frontend
    ;;
esac

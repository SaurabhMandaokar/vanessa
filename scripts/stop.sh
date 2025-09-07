#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PID_DIR="$ROOT_DIR/.pids"

target="${1:-dev}"
case "$target" in
  dev)
    N8N_PID_FILE="$PID_DIR/n8n-dev.pid"
    GW_PID_FILE="$PID_DIR/slack-gateway-dev.pid"
    ;;
  prod)
    N8N_PID_FILE="$PID_DIR/n8n-prod.pid"
    GW_PID_FILE="$PID_DIR/slack-gateway-prod.pid"
    ;;
  *)
    echo "Usage: $0 [dev|prod]" >&2
    exit 1
    ;;
esac

stop_pid() {
  local file="$1"
  local name="$2"
  if [ -f "$file" ]; then
    local pid
    pid=$(cat "$file")
    if kill -0 "$pid" 2>/dev/null; then
      echo "Stopping $name (pid $pid)..."
      kill "$pid" || true
    fi
    rm -f "$file"
  fi
}

stop_pid "$N8N_PID_FILE" "n8n"
stop_pid "$GW_PID_FILE" "Slack gateway"

echo "Stopped $target."

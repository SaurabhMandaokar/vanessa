#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_FILE="$ROOT_DIR/env/.env.prod"
LOG_DIR="$ROOT_DIR/logs"
PID_DIR="$ROOT_DIR/.pids"

if ! command -v n8n >/dev/null 2>&1; then
  echo "n8n not found. Install with: npm install -g n8n" >&2
  exit 1
fi

if [ ! -f "$ENV_FILE" ]; then
  echo "Missing $ENV_FILE. Copy env/.env.example and fill values." >&2
  exit 1
fi

mkdir -p "$LOG_DIR" "$PID_DIR"

# Load environment
set -a
source "$ENV_FILE"
set +a

# Install gateway deps if missing
if [ ! -d "$ROOT_DIR/slack-gateway/node_modules" ]; then
  (cd "$ROOT_DIR/slack-gateway" && npm install)
fi

echo "Starting n8n (prod)..."
nohup n8n >"$LOG_DIR/n8n-prod.log" 2>&1 &
echo $! >"$PID_DIR/n8n-prod.pid"

echo "Starting Slack gateway (prod)..."
nohup node "$ROOT_DIR/slack-gateway/src/index.js" >"$LOG_DIR/gateway-prod.log" 2>&1 &
echo $! >"$PID_DIR/slack-gateway-prod.pid"

echo "Started. n8n UI: http://localhost:${N8N_PORT:-5678}"

#!/usr/bin/env bash
set -euo pipefail

SERVICE_NAME="spoting-agent"
INSTALL_DIR="/opt/spoting-agent"
CONFIG_DIR="/etc/spoting-agent"
DATA_DIR="/var/lib/spoting-agent"
QUEUE_DIR="$DATA_DIR/queue"
LOG_DIR="/var/log/spoting-agent"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AGENT_BINARY="$SCRIPT_DIR/spoting-agent"
BACKEND_URL=""
TAPAK_ID=""

usage() {
  echo "Usage: sudo ./install-agent.sh --backend-url http://SERVER:8000 --tapak-id ID [--agent-binary PATH]"
}

while [ $# -gt 0 ]; do
  case "$1" in
    --backend-url)
      BACKEND_URL="${2:-}"
      shift 2
      ;;
    --tapak-id)
      TAPAK_ID="${2:-}"
      shift 2
      ;;
    --agent-binary)
      AGENT_BINARY="${2:-}"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown argument: $1"
      usage
      exit 1
      ;;
  esac
done

if [ "$(id -u)" -ne 0 ]; then
  echo "ERROR: run as root, usually with sudo."
  exit 1
fi

if [ -z "$BACKEND_URL" ] || [ -z "$TAPAK_ID" ]; then
  echo "ERROR: --backend-url and --tapak-id are required."
  usage
  exit 1
fi

if [ ! -f "$AGENT_BINARY" ]; then
  echo "ERROR: agent binary not found: $AGENT_BINARY"
  exit 1
fi

if ! command -v systemctl >/dev/null 2>&1; then
  echo "ERROR: systemd is required for this installer."
  exit 1
fi

mkdir -p "$INSTALL_DIR" "$CONFIG_DIR" "$QUEUE_DIR" "$LOG_DIR"
install -m 0755 "$AGENT_BINARY" "$INSTALL_DIR/spoting-agent"

cat > "$CONFIG_DIR/config.json" <<EOF
{
  "backend_url": "$BACKEND_URL",
  "tapak_id": $TAPAK_ID,
  "queue_dir": "$QUEUE_DIR",
  "log_dir": "$LOG_DIR",
  "log_file": "spoting-agent.log",
  "log_max_bytes": 5242880,
  "log_backup_count": 5,
  "poll_interval_seconds": 10,
  "upload_retry_seconds": 30,
  "log_level": "INFO"
}
EOF

install -m 0644 "$SCRIPT_DIR/spoting-agent.service" "/etc/systemd/system/$SERVICE_NAME.service"

systemctl daemon-reload
systemctl enable "$SERVICE_NAME"
systemctl restart "$SERVICE_NAME"

echo "SPOTING Agent installed."
systemctl --no-pager --full status "$SERVICE_NAME" || true

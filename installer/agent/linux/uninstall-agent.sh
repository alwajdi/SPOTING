#!/usr/bin/env bash
set -euo pipefail

PURGE_DATA="false"
SERVICE_NAME="spoting-agent"

if [ "${1:-}" = "--purge-data" ]; then
  PURGE_DATA="true"
fi

if [ "$(id -u)" -ne 0 ]; then
  echo "ERROR: run as root, usually with sudo."
  exit 1
fi

if command -v systemctl >/dev/null 2>&1; then
  systemctl stop "$SERVICE_NAME" >/dev/null 2>&1 || true
  systemctl disable "$SERVICE_NAME" >/dev/null 2>&1 || true
fi

rm -f "/etc/systemd/system/$SERVICE_NAME.service"
rm -rf /opt/spoting-agent

if command -v systemctl >/dev/null 2>&1; then
  systemctl daemon-reload
fi

if [ "$PURGE_DATA" = "true" ]; then
  rm -rf /etc/spoting-agent /var/lib/spoting-agent /var/log/spoting-agent
  echo "SPOTING Agent uninstalled and local data purged."
else
  echo "SPOTING Agent uninstalled. Config, queue, and logs were preserved."
fi

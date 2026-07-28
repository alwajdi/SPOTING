#!/usr/bin/env bash
set -euo pipefail

PURGE_DATA="false"
LABEL="com.spoting.agent"
PLIST_PATH="/Library/LaunchDaemons/$LABEL.plist"
INSTALL_DIR="/Library/Application Support/SPOTING Agent"
CONFIG_DIR="/Library/Preferences/spoting-agent"
LOG_DIR="/Library/Logs/SPOTING Agent"

if [ "${1:-}" = "--purge-data" ]; then
  PURGE_DATA="true"
fi

if [ "$(id -u)" -ne 0 ]; then
  echo "ERROR: run as root, usually with sudo."
  exit 1
fi

launchctl bootout system "$PLIST_PATH" >/dev/null 2>&1 || true
rm -f "$PLIST_PATH"
rm -rf "$INSTALL_DIR"

if [ "$PURGE_DATA" = "true" ]; then
  rm -rf "$CONFIG_DIR" "$LOG_DIR"
  echo "SPOTING Agent uninstalled and local data purged."
else
  echo "SPOTING Agent uninstalled. Config and logs were preserved."
fi

#!/usr/bin/env bash
set -euo pipefail

CONFIG_DIR="${HOME}/.config/j313-audio"
WP_CONF="${HOME}/.config/wireplumber/wireplumber.conf.d/99-z-j313-enhanced.conf"
CLI_BIN="${HOME}/.local/bin/j313-audio"

echo "=== asahi-j313-audio uninstaller ==="

if [[ -x "$CLI_BIN" ]]; then
    "$CLI_BIN" uninstall
else
    rm -f "$WP_CONF" "${CONFIG_DIR}/active.json" "${CONFIG_DIR}/active-preset"
    systemctl --user restart wireplumber
fi

rm -f "$CLI_BIN"

if [[ "${1:-}" == "--purge" ]]; then
    rm -rf "$CONFIG_DIR"
    echo "Purged ${CONFIG_DIR}."
else
    echo "Removed CLI and WirePlumber config. Run './uninstall.sh --purge' to also delete ${CONFIG_DIR}."
fi

echo "Done! Stock Asahi Linux audio is active."

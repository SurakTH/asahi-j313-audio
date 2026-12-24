#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PRESET_DST="${HOME}/.config/j313-audio/presets"
ACTIVE_JSON="${HOME}/.config/j313-audio/active.json"
WP_CONF_DIR="${HOME}/.config/wireplumber/wireplumber.conf.d"
WP_CONF="${WP_CONF_DIR}/99-z-j313-enhanced.conf"
BIN_DIR="${HOME}/.local/bin"
CLI_DST="${BIN_DIR}/j313-audio"

PRESET="${1:-macos}"

echo "=== asahi-j313-audio installer ==="

# 1. Hardware check: strictly MacBook Air 13" M1 (apple,j313)
if [[ ! -r /proc/device-tree/compatible ]] || ! tr '\0' ' ' < /proc/device-tree/compatible | grep -q 'apple,j313'; then
    echo "Error: This audio DSP is tuned exclusively for MacBook Air 13\" M1 (apple,j313)." >&2
    echo "Running j313 speaker FIR/DSP settings on a different Mac model is unsafe." >&2
    exit 1
fi

# 2. Safety & dependency checks
if ! systemctl is-active --quiet speakersafetyd 2>/dev/null; then
    echo "Error: speakersafetyd is not active. Aborting to protect your speakers." >&2
    exit 1
fi

if [[ ! -f /usr/share/asahi-audio/j313/48.wav ]]; then
    echo "Error: /usr/share/asahi-audio/j313/48.wav not found. Please install asahi-audio first." >&2
    exit 1
fi

if [[ ! -d /usr/lib64/lv2/lsp-plugins.lv2 && ! -d /usr/lib/lv2/lsp-plugins.lv2 ]]; then
    echo "Error: lsp-plugins-lv2 not found. Please install lsp-plugins-lv2 first." >&2
    exit 1
fi

if [[ ! -d /usr/lib64/lv2/bankstown.lv2 && ! -d /usr/lib/lv2/bankstown.lv2 ]]; then
    echo "Error: lv2-bankstown not found. Please install lv2-bankstown first." >&2
    exit 1
fi

if [[ ! -f "${REPO_DIR}/presets/${PRESET}.json" ]]; then
    echo "Error: Unknown preset '${PRESET}'. Available: macos, bass, vocal" >&2
    exit 1
fi

# 3. Install presets, CLI, and user WirePlumber config (zero system files touched)
mkdir -p "$PRESET_DST" "$WP_CONF_DIR" "$BIN_DIR"
cp -f "${REPO_DIR}/presets/"*.json "$PRESET_DST/"
ln -sfn "${PRESET_DST}/${PRESET}.json" "$ACTIVE_JSON"

install -m 0755 "${REPO_DIR}/bin/j313-audio" "$CLI_DST"

escaped_path="$(printf '%s' "$ACTIVE_JSON" | sed 's/[&|]/\\&/g')"
sed "s|__ACTIVE_JSON_PATH__|${escaped_path}|g" \
    "${REPO_DIR}/wireplumber/99-z-j313-enhanced.conf.template" > "$WP_CONF"

# 4. Reload WirePlumber and select Enhanced sink
echo "Installed preset '${PRESET}'. Reloading WirePlumber..."
"$CLI_DST" preset "$PRESET"

if [[ ":${PATH}:" != *":${BIN_DIR}:"* ]]; then
    echo ""
    echo "Note: ${BIN_DIR} is not in your PATH. Add this to ~/.bashrc or ~/.zshrc:"
    echo "  export PATH=\"\${HOME}/.local/bin:\${PATH}\""
fi

echo ""
echo "Done! You can switch between 'MacBook Air J313 Speakers (Enhanced)' and stock"
echo "'MacBook Air J313 Speakers' anytime in GNOME/KDE sound settings or via 'j313-audio'."

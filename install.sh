#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${HOME}/.config/j313-audio"
PRESET_DST="${CONFIG_DIR}/presets"
BASE_DST="${CONFIG_DIR}/base.json"
ACTIVE_JSON="${CONFIG_DIR}/active.json"
WP_CONF_DIR="${HOME}/.config/wireplumber/wireplumber.conf.d"
WP_CONF="${WP_CONF_DIR}/99-z-j313-enhanced.conf"
BIN_DIR="${HOME}/.local/bin"
CLI_DST="${BIN_DIR}/j313-audio"

PRESET="macos"
AUTO_YES="0"

while (( $# > 0 )); do
    case "$1" in
        -y|--yes) AUTO_YES="1" ;;
        -h|--help)
            echo "Usage: ./install.sh [preset] [-y|--yes]"
            echo "Presets: macos (default), bass, vocal, night"
            exit 0
            ;;
        *) PRESET="$1" ;;
    esac
    shift
done

echo "=== asahi-j313-audio installer ==="

# 1. Hardware check: strictly MacBook Air 13" M1 (apple,j313)
if [[ ! -r /proc/device-tree/compatible ]] || ! tr '\0' ' ' < /proc/device-tree/compatible | grep -q 'apple,j313'; then
    echo "Error: These DSP profiles are tuned exclusively for MacBook Air 13\" M1 (apple,j313)." >&2
    echo "Using j313 speaker FIR/DSP parameters on another Mac model is unsafe." >&2
    exit 1
fi

# 2. Dependency & speakersafetyd checks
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
    echo "Error: Unknown preset '${PRESET}'. Available: macos, bass, vocal, night" >&2
    exit 1
fi

# 3. Transparent disclaimer & user confirmation
cat <<'EOF'

------------------------------------------------------------------------
DISCLAIMER (USE AT YOUR OWN RISK - NO SAFETY GUARANTEE)
------------------------------------------------------------------------
- These presets were tuned by ear primarily for the author's personal
  MacBook Air 13" M1 (apple,j313) and listening taste.
- No hardware safety guarantee is offered. Speaker condition varies per
  unit (age, surround wear, prior stress, environment).
- Although conservative DSP guardrails are kept (final_hp=200 Hz,
  convolver gain=1.0, max volume=-2.0 dB, -1.0 dBTP True Peak limiter,
  untouched speakersafetyd), higher average RMS loudness makes speakers
  work harder at a given volume slider position.
- Please start testing at LOW volume (30-40%) and stop immediately
  (switch back to stock or run ./uninstall.sh) if you hear any rattling,
  buzzing, or distortion.
------------------------------------------------------------------------
EOF

if [[ "$AUTO_YES" != "1" ]]; then
    read -r -p "Continue installation? [y/N] " reply
    case "$reply" in
        [yY]|[yY][eE][sS]) ;;
        *)
            echo "Installation cancelled."
            exit 0
            ;;
    esac
fi

# 4. Install unified graph, presets, CLI, and user WirePlumber config (zero system files touched)
mkdir -p "$PRESET_DST" "$WP_CONF_DIR" "$BIN_DIR"
rm -f "${PRESET_DST}/spatial.json"
cp -f "${REPO_DIR}/graph/base.json" "$BASE_DST"
cp -f "${REPO_DIR}/presets/"*.json "$PRESET_DST/"
install -m 0755 "${REPO_DIR}/bin/j313-audio" "$CLI_DST"

escaped_path="$(printf '%s' "$ACTIVE_JSON" | sed 's/[&|]/\\&/g')"
sed "s|__ACTIVE_JSON_PATH__|${escaped_path}|g" \
    "${REPO_DIR}/wireplumber/99-z-j313-enhanced.conf.template" > "$WP_CONF"

# Remove any old symlink from earlier versions so active.json is a clean compiled file
rm -f "$ACTIVE_JSON"

echo "Installing preset '${PRESET}'..."
"$CLI_DST" preset "$PRESET" --quiet
# Always reload WirePlumber once on install/upgrade so any base.json structural or curve changes apply
systemctl --user restart wireplumber
sleep 1.5
"$CLI_DST" preset "$PRESET" --quiet
"$CLI_DST" status

if [[ ":${PATH}:" != *":${BIN_DIR}:"* ]]; then
    echo ""
    echo "Note: ${BIN_DIR} is not in your PATH. Add this to ~/.bashrc or ~/.zshrc:"
    echo "  export PATH=\"\${HOME}/.local/bin:\${PATH}\""
fi

echo ""
echo "Done! Tip: start listening at 30-40% volume first. Switch presets instantly with:"
echo "  j313-audio preset <macos|bass|vocal|night>"
echo "  j313-audio tune --bass +1 --width 1.6"
echo "  j313-audio cycle"

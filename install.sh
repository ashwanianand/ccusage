#!/usr/bin/env bash
# ccusage-monitor installer. Detects macOS vs Linux and sets up the right
# display. Copies the kit to ~/.local/share/ccusage-monitor so paths are stable.
set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEST="$HOME/.local/share/ccusage-monitor"

# --- prerequisite check -------------------------------------------------------
missing=()
command -v jq   >/dev/null 2>&1 || missing+=("jq")
command -v curl >/dev/null 2>&1 || missing+=("curl")
if [ "${#missing[@]}" -gt 0 ]; then
  echo "Missing required tools: ${missing[*]}"
  echo "  macOS:  brew install ${missing[*]}"
  echo "  Linux:  sudo apt install ${missing[*]}   (or your package manager)"
  exit 1
fi

echo "Installing ccusage-monitor to $DEST"
mkdir -p "$DEST" "$HOME/.cache/ccusage"
cp -R "$SRC/." "$DEST/"
chmod +x "$DEST/ccusage-fetch.sh" "$DEST/linux/ccusage-polybar.sh" 2>/dev/null || true

OS="$(uname -s)"
case "$OS" in
  Darwin)
    JS="$DEST/macos/ccusage-menubar.js"
    FETCH="$DEST/ccusage-fetch.sh"
    AGENTS="$HOME/Library/LaunchAgents"
    PLIST="$AGENTS/com.ccusage.menubar.plist"
    mkdir -p "$AGENTS"
    sed -e "s|__JS__|$JS|g" -e "s|__FETCH__|$FETCH|g" -e "s|__HOME__|$HOME|g" \
        "$DEST/macos/com.ccusage.menubar.plist" > "$PLIST"

    launchctl unload "$PLIST" 2>/dev/null || true
    launchctl load "$PLIST"
    echo
    echo "✓ macOS menu-bar agent installed and started."
    echo "  The item should appear in the menu bar within ~15s."
    echo
    echo "  NOTE: macOS reads your Claude token from the Keychain. The first time,"
    echo "  it may prompt to allow 'security' access — click 'Always Allow'."
    echo "  If the item shows '--', check the log:  ~/.cache/ccusage/menubar.log"
    ;;

  Linux)
    POLYBAR="$DEST/linux/ccusage-polybar.sh"
    echo
    echo "✓ Files installed. Now wire it into polybar:"
    echo
    echo "  1) Add this module to your polybar config (~/.config/polybar/config.ini):"
    echo
    echo "     [module/ccusage]"
    echo "     type = custom/script"
    echo "     exec = $POLYBAR"
    echo "     interval = 60"
    echo "     format = <label>"
    echo
    echo "  2) Add 'ccusage' to a bar's module list, e.g.:"
    echo "         modules-left = i3 ccusage"
    echo
    echo "  3) Reload polybar (e.g. 'polybar-msg cmd restart' or your launch script)."
    echo
    echo "  Requires a Nerd Font for the icon (edit the glyph in ccusage-polybar.sh"
    echo "  if you don't have one) and 'notify-send' for click notifications."
    ;;

  *)
    echo "Unsupported OS: $OS (this kit supports macOS and Linux)."
    exit 1
    ;;
esac

echo
echo "Done. First usage fetch happens within a few seconds."

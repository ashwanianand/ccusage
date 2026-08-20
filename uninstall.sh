#!/usr/bin/env bash
# Removes ccusage-monitor.
set -euo pipefail

DEST="$HOME/.local/share/ccusage-monitor"
OS="$(uname -s)"

if [ "$OS" = "Darwin" ]; then
  PLIST="$HOME/Library/LaunchAgents/com.ccusage.menubar.plist"
  launchctl unload "$PLIST" 2>/dev/null || true
  rm -f "$PLIST"
  echo "✓ Removed macOS LaunchAgent."
elif [ "$OS" = "Linux" ]; then
  echo "Remove the [module/ccusage] block from ~/.config/polybar/config.ini"
  echo "and drop 'ccusage' from your modules-* line, then reload polybar."
fi

rm -rf "$DEST" "$HOME/.cache/ccusage"
echo "✓ Removed $DEST and cache."

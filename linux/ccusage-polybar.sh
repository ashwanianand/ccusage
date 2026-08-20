#!/usr/bin/env bash
# ccusage-polybar.sh — polybar custom/script module for Claude Code usage.
#
#   exec      : ccusage-polybar.sh         -> prints the label
#   left-click: ccusage-polybar.sh notify  -> desktop notification w/ reset times
#
# Reads ~/.cache/ccusage/state.json (written by ../ccusage-fetch.sh) and shows
# "<5h>% <7d>%" colored by severity (orange >=60, red >=90). The icon needs a
# Nerd Font; if you don't have one, replace the 󰚩 glyph below with "CC".

export PATH="/usr/local/bin:/usr/bin:/bin:$HOME/.local/bin:$PATH"

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FETCH="$HERE/../ccusage-fetch.sh"
STATE="$HOME/.cache/ccusage/state.json"
SELF="$HERE/ccusage-polybar.sh"

remaining() { # "time until <iso>" as Dd Hh Mm (GNU date)
  local iso="$1" t r d h m
  { [ -z "$iso" ] || [ "$iso" = "null" ]; } && { printf 'unknown'; return; }
  t=$(date -d "$iso" +%s 2>/dev/null) || { printf 'unknown'; return; }
  r=$(( t - $(date +%s) ))
  [ "$r" -le 0 ] && { printf 'now'; return; }
  d=$(( r / 86400 )); h=$(( (r % 86400) / 3600 )); m=$(( (r % 3600) / 60 ))
  if [ "$d" -gt 0 ]; then printf '%dd %dh %dm' "$d" "$h" "$m"
  else printf '%dh %dm' "$h" "$m"; fi
}

if [ "$1" = "notify" ]; then
  fr=$(jq -r '.five_reset // empty' "$STATE" 2>/dev/null)
  wr=$(jq -r '.week_reset // empty' "$STATE" 2>/dev/null)
  notify-send -a "Claude Code" "Claude Code usage" \
    "5h resets in $(remaining "$fr")\n7d resets in $(remaining "$wr")"
  exit 0
fi

# Kick off a throttled refresh in the background (won't block the bar).
( bash "$FETCH" >/dev/null 2>&1 & )

five=$(jq -r '.five // empty' "$STATE" 2>/dev/null)
week=$(jq -r '.week // empty' "$STATE" 2>/dev/null)
if [ -z "$five" ] || [ "$five" = "null" ]; then echo "󰚩 --"; exit 0; fi

col() {
  if   [ "$1" -ge 90 ] 2>/dev/null; then printf '#f38ba8'   # red
  elif [ "$1" -ge 60 ] 2>/dev/null; then printf '#fab387'   # orange
  else printf '#cdd6f4'; fi                                  # foreground
}

icon='%{T5}󰚩%{T-}'   # %{T5} = 5th polybar font; adjust to your Nerd Font slot
echo "%{A1:$SELF notify:}$icon %{F$(col "$five")}${five}%%{F-} %{F$(col "$week")}${week}%%{F-}%{A}"

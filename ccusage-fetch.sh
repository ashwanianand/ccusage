#!/usr/bin/env bash
# ccusage-fetch.sh — shared core for ccusage-monitor (macOS + Linux).
#
# Fetches Claude Code usage from the OAuth usage endpoint and writes it to
# ~/.cache/ccusage/state.json. Self-throttled: only hits the API every
# ~10min + random jitter, so requests aren't on a predictable cadence and
# won't get rate-limited/blocked. Pass "force" to bypass the throttle.
#
# state.json:
#   {"five":15,"week":6,"five_reset":"<iso>","week_reset":"<iso>","due":<epoch>,"ts":<epoch>}
# On a failed fetch the last-good numbers are kept; only "due" is bumped so it
# retries sooner instead of going blank.

export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:$PATH"

STATE="$HOME/.cache/ccusage/state.json"
mkdir -p "$(dirname "$STATE")"
now=$(date +%s)

# Respect the throttle unless forced.
if [ "$1" != "force" ] && [ -f "$STATE" ]; then
  due=$(jq -r '.due // 0' "$STATE" 2>/dev/null)
  case "$due" in ''|*[!0-9]*) due=0 ;; esac
  [ "$now" -lt "$due" ] && exit 0
fi

# Token: prefer the credentials file (Linux / older macOS), else macOS Keychain.
if [ -f "$HOME/.claude/.credentials.json" ]; then
  token=$(jq -r '.claudeAiOauth.accessToken' "$HOME/.claude/.credentials.json" 2>/dev/null)
else
  token=$(security find-generic-password -s "Claude Code-credentials" -w 2>/dev/null \
          | jq -r '.claudeAiOauth.accessToken' 2>/dev/null)
fi

bump_retry() { # keep last-good data, just retry sooner (~60-120s)
  local retry=$(( now + 60 + RANDOM % 60 ))
  if [ -f "$STATE" ] && out=$(jq --argjson due "$retry" '.due=$due' "$STATE" 2>/dev/null); then
    printf '%s\n' "$out" > "$STATE"
  else
    jq -n --argjson due "$retry" '{due:$due}' > "$STATE"
  fi
}

if [ -z "$token" ] || [ "$token" = "null" ]; then bump_retry; exit 0; fi

json=$(curl -s --max-time 10 https://api.anthropic.com/api/oauth/usage \
  -H "Authorization: Bearer $token" \
  -H "anthropic-beta: oauth-2025-04-20")

five=$(printf '%s' "$json" | jq -r '.five_hour.utilization // empty' 2>/dev/null)
week=$(printf '%s' "$json" | jq -r '.seven_day.utilization // empty' 2>/dev/null)

if [ -n "$five" ] && [ -n "$week" ]; then
  five_reset=$(printf '%s' "$json" | jq -r '.five_hour.resets_at // empty')
  week_reset=$(printf '%s' "$json" | jq -r '.seven_day.resets_at // empty')
  due=$(( now + 600 + RANDOM % 180 ))
  jq -n --argjson five "$five" --argjson week "$week" \
        --arg fr "$five_reset" --arg wr "$week_reset" \
        --argjson due "$due" --argjson ts "$now" \
        '{five:$five, week:$week, five_reset:$fr, week_reset:$wr, due:$due, ts:$ts}' > "$STATE"
else
  bump_retry
fi

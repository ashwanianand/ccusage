# ccusage-monitor

See your **Claude Code usage limits** at a glance — in the **macOS menu bar** or a
**Linux polybar** — without opening the app.

It shows two numbers, your **5-hour** and **7-day** utilization, colored by severity:

```
18% 6%        ← white normal · orange ≥60% · red ≥90%
```

Click it for the time remaining until each limit resets.

> Built entirely from tools that already ship with macOS / a typical Linux desktop.
> **Nothing to install** beyond `jq` and `curl`.

---

## How it works

Claude Code authenticates with an OAuth token stored locally. The same token can
query Anthropic's usage endpoint:

```
GET https://api.anthropic.com/api/oauth/usage
Authorization: Bearer <token>
anthropic-beta: oauth-2025-04-20
```

`ccusage-fetch.sh` reads your token (from the macOS Keychain, or
`~/.claude/.credentials.json` on Linux), calls that endpoint, and caches the
result in `~/.cache/ccusage/state.json`. It **self-throttles to ~10 min + random
jitter** so requests stay well under any rate limit and aren't on a predictable
cadence.

The display layer just reads that cache:
- **macOS** — `ccusage-menubar.js`, a JavaScript-for-Automation (`osascript`) app
  that creates a real menu-bar `NSStatusItem`. A `launchd` LaunchAgent keeps it
  running at login.
- **Linux** — `ccusage-polybar.sh`, a polybar `custom/script` module.

```
ccusage-fetch.sh ──► ~/.cache/ccusage/state.json ──► menu bar / polybar
```

---

## Requirements

- **`jq`** and **`curl`** (`brew install jq` / `sudo apt install jq curl`).
- You must be **logged into Claude Code** on the machine (so the token exists).
- **Linux only:** polybar, a **Nerd Font** for the icon (or edit the glyph), and
  `notify-send` for click notifications.

---

## Install

```bash
cd ccusage-monitor
./install.sh
```

The installer detects your OS, copies the kit to
`~/.local/share/ccusage-monitor`, and:

- **macOS:** writes & loads the LaunchAgent — the menu-bar item appears within ~15s.
- **Linux:** prints the polybar module snippet to paste into your config.

### macOS notes
- The **first** fetch triggers a Keychain prompt to let `security` read the
  Claude token — click **Always Allow**.
- If the item shows `--`, check `~/.cache/ccusage/menubar.log`.
- The Keychain item is normally named `Claude Code-credentials`. If your setup
  differs, find it with `security dump-keychain 2>/dev/null | grep -i claude`
  and update the service name in `ccusage-fetch.sh`.

### Linux notes
- Add the printed `[module/ccusage]` block to `~/.config/polybar/config.ini`,
  add `ccusage` to a `modules-left/center/right` line, and reload polybar.
- `%{T5}` in the script selects polybar font slot 5 for the icon — change it to
  match your Nerd Font, or replace the `󰚩` glyph with `CC`.

---

## Usage

- **Glance:** the two percentages are always visible.
- **Click** (macOS menu / polybar left-click): time until each limit resets.
- **Refresh:** happens automatically in the background (throttled, ~10 min +
  jitter) on both platforms — Linux also re-runs on the polybar interval.
- **Quit (macOS):** there's no menu item for this; run `uninstall.sh`, or
  `launchctl unload ~/Library/LaunchAgents/com.ccusage.menubar.plist` to stop
  it without removing the files.

---

## Uninstall

```bash
~/.local/share/ccusage-monitor/uninstall.sh
```

(macOS: also removes the LaunchAgent. Linux: prints what to delete from your
polybar config.)

---

## Privacy

Your token never leaves your machine except in the `Authorization` header of the
request to `api.anthropic.com` (the same endpoint Claude Code itself uses). No
third-party servers, no telemetry. Everything is plain shell + a short JXA script
you can read.

---

## Files

| File | Purpose |
|------|---------|
| `ccusage-fetch.sh` | Shared core: fetch usage → `state.json` (throttled + jitter) |
| `macos/ccusage-menubar.js` | macOS menu-bar app (JXA / `osascript`) |
| `macos/com.ccusage.menubar.plist` | LaunchAgent template (keeps it running) |
| `linux/ccusage-polybar.sh` | polybar `custom/script` module |
| `install.sh` / `uninstall.sh` | OS-detecting (un)installer |

'use strict';
// ccusage-menubar.js — Claude Code usage in the macOS menu bar.
// Pure JavaScript for Automation (JXA); nothing to install.
//
//   osascript -l JavaScript ccusage-menubar.js [/path/to/ccusage-fetch.sh]
//
// Shows "<5h>% <7d>%" colored by severity (orange >=60, red >=90).
// Click for a menu with time-until-reset and quit.
// Data comes from ~/.cache/ccusage/state.json, written by ccusage-fetch.sh.
//
// NOTE: deliberately avoids ObjC.registerSubclass — on some systems (seen on
// macOS 15 / Intel) the ObjC bridge's libffi closure allocation spins forever,
// hanging the script before the status item appears. So instead of an NSTimer
// with a callback target, we pump AppKit events ourselves in a 15s loop, and
// the only menu action (Quit) targets NSApp's built-in terminate: selector.

ObjC.import('Cocoa');

const HOME  = $.NSHomeDirectory().js;
const STATE = HOME + '/.cache/ccusage/state.json';

// Locate ccusage-fetch.sh: from launch args if given, else the default install
// location.
function fetchPath() {
  const a = $.NSProcessInfo.processInfo.arguments;
  for (let i = 0; i < a.count; i++) {
    const s = a.objectAtIndex(i).js;
    if (s && s.indexOf('ccusage-fetch.sh') >= 0) return s;
  }
  return HOME + '/.local/share/ccusage-monitor/ccusage-fetch.sh';
}
const FETCH = fetchPath();

const app = $.NSApplication.sharedApplication;
app.setActivationPolicy($.NSApplicationActivationPolicyAccessory); // menu-bar only, no Dock icon

const statusItem = $.NSStatusBar.systemStatusBar
  .statusItemWithLength($.NSVariableStatusItemLength);
statusItem.button.title = 'CC …';

// ---- dropdown menu -----------------------------------------------------------
const menu = $.NSMenu.alloc.init;
menu.autoenablesItems = false;
const itemFive = $.NSMenuItem.alloc.init; itemFive.enabled = false;
const itemWeek = $.NSMenuItem.alloc.init; itemWeek.enabled = false;
itemFive.title = '5h: …';
itemWeek.title = '7d: …';
menu.addItem(itemFive);
menu.addItem(itemWeek);
statusItem.menu = menu;

// ---- helpers -----------------------------------------------------------------
function readState() {
  const s = $.NSString.stringWithContentsOfFileEncodingError(STATE, $.NSUTF8StringEncoding, null);
  if (s.isNil && s.isNil()) return null;
  try { return JSON.parse(s.js); } catch (e) { return null; }
}

function runFetch() {
  const task = $.NSTask.alloc.init;
  task.launchPath = '/bin/bash';
  task.arguments  = [FETCH];
  try { task.launch; } catch (e) { /* ignore */ }
}

function fmtRemaining(iso) {
  if (!iso) return 'unknown';
  const ms = new Date(iso).getTime() - Date.now();
  if (isNaN(ms)) return 'unknown';
  if (ms <= 0)   return 'now';
  let s = Math.floor(ms / 1000);
  const d = Math.floor(s / 86400); s %= 86400;
  const h = Math.floor(s / 3600);  s %= 3600;
  const m = Math.floor(s / 60);
  return d > 0 ? `${d}d ${h}h ${m}m` : `${h}h ${m}m`;
}

// NSAttributedString's initializers aren't bridged in JXA on this system, so
// severity is shown with a colored dot instead of colored text.
function mark(v) {
  if (v >= 90) return '🔴';
  if (v >= 60) return '🟠';
  return '';
}

function setTitle(five, week) {
  statusItem.button.title = `${mark(five)}${five}% ${mark(week)}${week}%`;
}

function tick() {
  const st  = readState();
  const now = Date.now() / 1000;
  // Trigger a (throttled) background refresh when due, or when we have nothing.
  if (!st || !st.due || now >= st.due) runFetch();

  if (!st || st.five == null) {
    statusItem.button.title = 'CC --';
    itemFive.title = '5h: unavailable';
    itemWeek.title = '7d: unavailable';
    return;
  }
  setTitle(st.five, st.week);
  itemFive.title = `5h window: ${st.five}%  —  resets in ${fmtRemaining(st.five_reset)}`;
  itemWeek.title = `7d window: ${st.week}%  —  resets in ${fmtRemaining(st.week_reset)}`;
}

// ---- main loop ----------------------------------------------------------------
// app.run drives AppKit's own run loop, so the status-item menu opens on click
// (a manual event pump never receives status-bar clicks). A block-based repeating
// NSTimer repaints every 15s — blocks avoid the libffi/registerSubclass hang that
// callback-target NSTimers trigger on some Intel macOS 15 systems.
tick(); // paint immediately
$.NSTimer.scheduledTimerWithTimeIntervalRepeatsBlock(15, true, function (t) {
  tick();
});
app.run;

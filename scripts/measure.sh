#!/bin/bash
# Measures an installed AppStack on this Mac and prints the results with the test conditions.
#
#   scripts/measure.sh            all measurements (about 1 minute)
#
# What it does, in order:
#   1. Quits AppStack and checks that nothing of it keeps running at rest.
#   2. Opens the AppStack window and samples its CPU and memory for 10 s (don't touch it meanwhile).
#   3. Quits AppStack, then opens the first app of your first non-empty collection 5 times through
#      the same appstack:// link a widget icon uses, and times link → app in front, and link → AppStack
#      gone. Before each run Finder is brought to the front. Your apps are never quit.
#   4. Reports the widget extension's memory if macOS has it running.
# Timing resolution is about ±30 ms (polling). The time WidgetKit needs to turn a click into the link
# is not included. Nothing is changed in your collections or settings.
set -uo pipefail

APP="${APPSTACK_APP:-/Applications/AppStack.app}"
BUNDLE_ID="com.mechakoush.appstack"
STORE="$HOME/Library/Application Support/AppStack/collections.json"
RUNS=5

ms() { perl -MTime::HiRes=time -e 'printf "%.0f\n", time * 1000'; }
appstack_pid() { pgrep -x AppStack | head -1; }
front_bundle() { lsappinfo info -only bundleid "$(lsappinfo front)" 2>/dev/null | sed -n 's/.*="\(.*\)"/\1/p'; }
quit_appstack() {
  [[ -z "$(appstack_pid)" ]] && return 0   # don't let AppleScript launch it just to quit it
  osascript -e "tell application id \"$BUNDLE_ID\" to quit" >/dev/null 2>&1 || true
  for _ in $(seq 1 50); do [[ -z "$(appstack_pid)" ]] && return 0; sleep 0.1; done
  return 1
}
median() { sort -n | awk '{a[NR]=$1} END {if (NR) print a[int((NR+1)/2)]; else print "n/a"}'; }

[[ "$(uname)" == "Darwin" ]] || { echo "Run this on macOS." >&2; exit 1; }
[[ -d "$APP" ]] || { echo "AppStack not found at $APP (set APPSTACK_APP=/path/to/AppStack.app)." >&2; exit 1; }

echo "## AppStack measurements"
echo
echo "Conditions"
echo "- Date: $(date '+%Y-%m-%d %H:%M')"
echo "- AppStack: $(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Contents/Info.plist") ($APP)"
echo "- macOS: $(sw_vers -productVersion) ($(sw_vers -buildVersion))"
echo "- Mac: $(sysctl -n hw.model), $(sysctl -n machdep.cpu.brand_string), $(( $(sysctl -n hw.memsize) / 1073741824 )) GB"
echo "- Power: $(pmset -g batt | head -1 | sed "s/Now drawing from //; s/'//g")"
echo

echo "1. At rest"
if quit_appstack; then echo "- AppStack processes after quitting: 0"; else echo "- AppStack still running 5 s after quit: FAIL"; fi
WPID="$(pgrep -x AppStackWidget | head -1 || true)"
if [[ -n "$WPID" ]]; then
  echo "- Widget extension (managed by macOS): pid $WPID, $(ps -o rss= -p "$WPID" | awk '{printf "%.1f MB RSS", $1/1024}'), CPU $(ps -o %cpu= -p "$WPID" | tr -d ' ')%"
else
  echo "- Widget extension: not running at the moment (macOS starts it only to render)"
fi
echo

echo "2. AppStack window open, idle"
open -a "$APP"
for _ in $(seq 1 50); do [[ -n "$(appstack_pid)" ]] && break; sleep 0.1; done
PID="$(appstack_pid)"
if [[ -z "$PID" ]]; then
  echo "- AppStack did not start: FAIL"
else
  sleep 3
  CPU="$(top -l 3 -s 5 -pid "$PID" -stats cpu | tail -1 | tr -d ' ')"
  FOOT="$(vmmap --summary "$PID" 2>/dev/null | sed -n 's/^Physical footprint: *//p' | head -1)"
  RSS="$(ps -o rss= -p "$PID" | awk '{printf "%.1f MB", $1/1024}')"
  echo "- CPU (average over 5 s, window idle): ${CPU:-n/a}%"
  echo "- Memory: physical footprint ${FOOT:-n/a}, RSS $RSS"
fi
quit_appstack || true
echo

echo "3. Opening an app through a widget link (appstack://)"
TARGET="$(osascript -l JavaScript - "$STORE" <<'JS' 2>/dev/null
function run(argv) {
  ObjC.import('Foundation');
  var text = $.NSString.stringWithContentsOfFileEncodingError(argv[0], $.NSUTF8StringEncoding, null);
  var data = JSON.parse(ObjC.unwrap(text));
  for (var c of data.collections) for (var a of c.apps)
    if (a.bundleIdentifier) return [c.id, a.id, a.bundleIdentifier].join(' ');
  return '';
}
JS
)"
if [[ -z "$TARGET" ]]; then
  echo "- No collection with an app found in $STORE: skipped"
else
  read -r CID AID TBUNDLE <<<"$TARGET"
  quit_appstack || echo "- warning: AppStack was still running before this step; results below may be off"
  URL="appstack://open?collection=$CID&app=$AID"
  if lsappinfo info -only pid -app "$TBUNDLE" 2>/dev/null | grep -q '"pid"=[0-9]'; then FIRST=warm; else FIRST=cold; fi
  echo "- App: $TBUNDLE (first run: $FIRST start of the app; later runs: already running)"
  FRONT_TIMES="" QUIT_TIMES=""
  for run in $(seq 1 $RUNS); do
    open -a Finder; sleep 1
    t0="$(ms)"; open "$URL"
    front=""; for _ in $(seq 1 500); do [[ "$(front_bundle)" == "$TBUNDLE" ]] && { front="$(ms)"; break; }; done
    gone=""; for _ in $(seq 1 300); do [[ -z "$(appstack_pid)" ]] && { gone="$(ms)"; break; }; sleep 0.02; done
    f="${front:+$((front - t0))}"; g="${gone:+$((gone - t0))}"
    if [[ -n "$g" ]]; then quit_msg="AppStack gone after $g ms"; else
      # Terminal's `open` can start AppStack differently from a widget click; record how it ran, then quit
      # it so the next run starts the same way. Verify quitting with a real widget click.
      quit_msg="AppStack still running ($(lsappinfo info -only ApplicationType -app "$BUNDLE_ID" 2>/dev/null | sed -n 's/.*="\(.*\)"/\1/p'))"
      quit_appstack || true
    fi
    echo "  - run $run: app in front after ${f:-timeout} ms; $quit_msg"
    [[ -n "$f" ]] && FRONT_TIMES+="$f"$'\n'
    [[ -n "$g" ]] && QUIT_TIMES+="$g"$'\n'
    sleep 1
  done
  echo "- Median link → app in front: $(printf '%s' "$FRONT_TIMES" | median) ms"
  echo "- Median link → AppStack quit: $(printf '%s' "$QUIT_TIMES" | median) ms"
  echo "- Note: these runs use Terminal's \`open\`. To check that AppStack quits after a real click: quit it, click a widget icon, wait 5 s, run \`pgrep -x AppStack\` (no output = quit)."
fi

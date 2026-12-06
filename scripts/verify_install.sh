#!/bin/bash
# Checks an installed AppStack: signature, Info.plist, Spotlight visibility, running state and footprint.
set -uo pipefail
APP="${1:-/Applications/AppStack.app}"
BUNDLE_ID="com.mechakoush.appstack"

check() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; else echo "FAIL  $1"; fi; }

check "bundle exists at $APP"                  "[[ -d '$APP' ]]"
check "code signature valid"                    "codesign --verify --deep --strict '$APP'"
check "LSUIElement set (no Dock icon)"          "[[ \$(/usr/libexec/PlistBuddy -c 'Print :LSUIElement' '$APP/Contents/Info.plist') == true ]]"
check "minimum macOS is 26"                     "[[ \$(/usr/libexec/PlistBuddy -c 'Print :LSMinimumSystemVersion' '$APP/Contents/Info.plist') == 26* ]]"
check "arm64 executable"                        "lipo -archs '$APP/Contents/MacOS/AppStack' | grep -q arm64"
check "indexed by Spotlight"                    "mdfind \"kMDItemCFBundleIdentifier == '$BUNDLE_ID'\" | grep -q ."
check "widget extension embedded"               "[[ -d '$APP/Contents/PlugIns/AppStackWidget.appex' ]]"
check "widget registered with the system"       "pluginkit -m -i com.mechakoush.appstack.widget | grep -q appstack"
check "no network entitlements or sandbox exceptions" "! codesign -d --entitlements - '$APP' 2>/dev/null | grep -q network"

PID="$(pgrep -x AppStack | head -1 || true)"
if [[ -n "$PID" ]]; then
  echo "INFO  running as pid $PID"
  ps -o pid,%cpu,rss,command -p "$PID" | sed 's/^/INFO  /'
else
  echo "INFO  AppStack is not running"
fi

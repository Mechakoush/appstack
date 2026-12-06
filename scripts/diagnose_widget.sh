#!/bin/bash
# Read-only check of AppStack's widget data. Prints counts, versions and dates only: no collection
# names, app names or paths, so the output is safe to paste into a bug report.
#
#   scripts/diagnose_widget.sh
set -uo pipefail

BUNDLE_ID="com.mechakoush.appstack"
APP="/Applications/AppStack.app"
STORE="$HOME/Library/Application Support/AppStack/collections.json"
GROUP="$(find "$HOME/Library/Group Containers" -maxdepth 1 -name "*.$BUNDLE_ID" 2>/dev/null | head -1)"
SNAP="${GROUP:+$GROUP/widget.json}"
when() { [[ -e "$1" ]] && stat -f '%Sm' -t '%Y-%m-%d %H:%M:%S' "$1" || echo "missing"; }

echo "## AppStack widget diagnostics ($(date '+%Y-%m-%d %H:%M:%S'), macOS $(sw_vers -productVersion))"
if [[ -d "$APP" ]]; then
  echo "- Installed app: $(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Contents/Info.plist") (build $(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$APP/Contents/Info.plist")), modified $(when "$APP/Contents/MacOS/AppStack")"
else
  echo "- Installed app: none in /Applications"
fi
COPIES="$(mdfind "kMDItemCFBundleIdentifier == '$BUNDLE_ID'" 2>/dev/null)"
echo "- Copies Spotlight knows: $(printf '%s' "$COPIES" | grep -c . ) total, $(printf '%s' "$COPIES" | grep -vc '^/Applications/AppStack.app$') outside /Applications"
PLUG="$(pluginkit -m -v -i "$BUNDLE_ID.widget" 2>/dev/null)"
echo "- Widget extensions registered: $(printf '%s' "$PLUG" | grep -c .) ($(printf '%s' "$PLUG" | grep -c '/Applications/AppStack.app/') from /Applications; versions: $(printf '%s' "$PLUG" | sed -n 's/.*(\([^)]*\)).*/\1/p' | sort -u | tr '\n' ' '))"
echo "- AppStack running now: $(pgrep -x AppStack >/dev/null && echo yes || echo no)"
echo "- collections.json modified: $(when "$STORE")"
echo "- widget.json modified:      $(when "${SNAP:-/nonexistent}")"
[[ -n "$GROUP" ]] || { echo "- App Group container: NOT FOUND (the widget can't get data)"; exit 0; }

osascript -l JavaScript - "$STORE" "$SNAP" "$GROUP/Icons" <<'JS'
function run(argv) {
  ObjC.import('Foundation');
  const fm = $.NSFileManager.defaultManager;
  const read = p => { const s = $.NSString.stringWithContentsOfFileEncodingError(p, $.NSUTF8StringEncoding, null);
                      return s.isNil() ? null : JSON.parse(ObjC.unwrap(s)); };
  const saved = read(argv[0]), widget = read(argv[1]);
  if (!saved) return '- collections.json: unreadable or missing';
  if (!widget) return '- widget.json: unreadable or missing';
  const out = [`- Collections: ${saved.collections.length} saved, ${widget.collections.length} in widget data`];
  saved.collections.forEach((c, i) => {
    const w = widget.collections.find(x => x.id === c.id);
    if (!w) { out.push(`  - collection ${i + 1}: ${c.apps.length} apps saved, MISSING from widget data`); return; }
    const savedIDs = c.apps.map(a => a.id), widgetIDs = w.apps.map(a => a.id);
    const missing = savedIDs.filter(id => !widgetIDs.includes(id)).length;
    const extra = widgetIDs.filter(id => !savedIDs.includes(id)).length;
    const sameOrder = savedIDs.join() === widgetIDs.join();
    const noIcon = w.apps.filter(a => !fm.fileExistsAtPath(argv[2] + '/' + a.icon)).length;
    out.push(`  - collection ${i + 1}: ${c.apps.length} apps saved, ${w.apps.length} in widget data` +
             `, missing ${missing}, extra ${extra}, same order ${sameOrder ? 'yes' : 'NO'}, icon files missing ${noIcon}`);
  });
  return out.join('\n');
}
JS
echo "- Icon files in container: $(find "$GROUP/Icons" -type f 2>/dev/null | grep -c .)"

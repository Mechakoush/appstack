#!/bin/bash
# Reproducible build for AppStack.
#
#   scripts/build.sh                 test + Release build → build/Release/AppStack.app
#   scripts/build.sh --install       ...then copy to /Applications (refuses to overwrite)
#   scripts/build.sh --install --replace
#                                    ...replace an existing install (old copy kept in build/backups)
#   scripts/build.sh --skip-tests    skip the unit tests
#   scripts/build.sh --open          launch the installed (or built) app at the end
#
# Signing needs an Apple development team (a free Apple ID works): sign in under
# Xcode › Settings › Accounts and create an "Apple Development" certificate there.
# The team ID is detected from that certificate, or set APPSTACK_TEAM_ID=XXXXXXXXXX.
set -euo pipefail

cd "$(dirname "$0")/.."
source scripts/common.sh
ROOT="$PWD"
DERIVED="$ROOT/build/DerivedData"
OUT="$ROOT/build/Release"
DEST="/Applications/$APP_NAME"

RUN_TESTS=1 INSTALL=0 REPLACE=0 OPEN=0
for arg in "$@"; do
  case "$arg" in
    --skip-tests) RUN_TESTS=0 ;;
    --install) INSTALL=1 ;;
    --replace) REPLACE=1 ;;
    --open) OPEN=1 ;;
    -h|--help) sed -n '2,10p' "$0"; exit 0 ;;
    *) echo "Unknown option: $arg" >&2; exit 2 ;;
  esac
done

# Build products and backups must never be picked by Launch Services or Spotlight.
hide_build_copies() {
  mkdir -p "$ROOT/build"
  touch "$ROOT/build/.metadata_never_index"
  find "$ROOT/build" -name "$APP_NAME" -type d -prune 2>/dev/null | while read -r copy; do
    "$LSREGISTER" -u "$copy" >/dev/null 2>&1 || true
  done
}

step "Checking toolchain"
require_macos_toolchain

step "Finding signing team"
TEAM="$(detect_team)"
[[ -n "$TEAM" ]] || { no_team_help; exit 4; }
echo "Team: $TEAM"
SIGN=(DEVELOPMENT_TEAM="$TEAM" -allowProvisioningUpdates)

if (( RUN_TESTS )); then
  step "Running unit tests"
  mkdir -p "$ROOT/build"
  LOG="$ROOT/build/test.log"
  if ! xcodebuild test -project AppStack.xcodeproj -scheme AppStack \
      -destination 'platform=macOS,arch=arm64' -derivedDataPath "$DERIVED" "${SIGN[@]}" >"$LOG" 2>&1; then
    echo "Tests failed. Details (full log: $LOG):" >&2
    grep -E "error:|recorded an issue|Expectation failed|failed after|Failing tests|^\s+[A-Za-z]+Tests\." "$LOG" | head -60 >&2
    exit 1
  fi
  grep -E "Test run with .* passed|TEST SUCCEEDED" "$LOG" | tail -2 || true
fi

step "Building Release"
xcodebuild build -project AppStack.xcodeproj -scheme AppStack -configuration Release \
  -destination 'platform=macOS,arch=arm64' -derivedDataPath "$DERIVED" "${SIGN[@]}" -quiet
mkdir -p "$OUT"
rm -rf "${OUT:?}/$APP_NAME"
ditto "$DERIVED/Build/Products/Release/$APP_NAME" "$OUT/$APP_NAME"

step "Verifying signature"
codesign --verify --deep --strict --verbose=1 "$OUT/$APP_NAME"
codesign -dv "$OUT/$APP_NAME" 2>&1 | grep -E 'Identifier|Signature|TeamIdentifier|flags' || true
[[ -d "$OUT/$APP_NAME/Contents/PlugIns/AppStackWidget.appex" ]] && echo "Widget extension: included" || echo "warning: widget extension missing" >&2
echo "Built: $OUT/$APP_NAME"
LAUNCH="$OUT/$APP_NAME"

if (( INSTALL )); then
  step "Installing to $DEST"
  if [[ -e "$DEST" ]]; then
    if (( ! REPLACE )); then
      echo "An AppStack is already installed at $DEST. Re-run with --install --replace to replace it." >&2
      exit 3
    fi
    quit_running
    BACKUP="$ROOT/build/backups/AppStack-$(date +%Y%m%d-%H%M%S).app"
    mkdir -p "$(dirname "$BACKUP")"
    mv "$DEST" "$BACKUP"
    echo "Previous install moved to $BACKUP"
  fi
  quit_running
  ditto "$OUT/$APP_NAME" "$DEST"
  hide_build_copies
  "$LSREGISTER" -f "$DEST"
  pluginkit -a "$DEST/Contents/PlugIns/AppStackWidget.appex" 2>/dev/null || true
  mdimport "$DEST" 2>/dev/null || true
  echo "Installed: $DEST"
  LAUNCH="$DEST"
fi

if (( OPEN )); then
  step "Launching"
  open "$LAUNCH"
fi

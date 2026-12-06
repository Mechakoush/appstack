#!/bin/bash
# Builds, verifies and packages an AppStack release; optionally publishes it to GitHub.
#
#   scripts/release.sh 0.1.1                  clean test + Release build, verify, package into dist/
#   scripts/release.sh 0.1.1-rc.1             release candidate: tag v0.1.1-rc.1, always a prerelease
#   scripts/release.sh 0.1.1 --publish        ...and create GitHub prerelease v0.1.1 with the assets (needs gh)
#   scripts/release.sh 0.1.1 --publish --final  ...as a normal release instead of a prerelease
#   scripts/release.sh 0.1.1 --adhoc         sign ad hoc instead of with your Apple development team (used by CI)
#   scripts/release.sh 0.1.1 --skip-tests    skip unit tests
#   scripts/release.sh 0.1.1 --skip-launch   skip the launch check (no GUI session)
#
# Output in dist/: AppStack-v<version>-arm64.zip, its .sha256, and RELEASE_NOTES.md (from CHANGELOG.md).
# The version without -rc.N must match MARKETING_VERSION in the Xcode project (single source of truth).
# Release binaries are stripped, and the build fails if they still contain a local /Users/ path.
set -euo pipefail

cd "$(dirname "$0")/.."
source scripts/common.sh
ROOT="$PWD"

VERSION="${1:-${VERSION:-}}"
[[ $# -gt 0 ]] && shift
PUBLISH=0 PRERELEASE=1 ADHOC=0 RUN_TESTS=1 LAUNCH_CHECK=1 TARGET="${RELEASE_TARGET:-}"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --publish) PUBLISH=1 ;;
    --final) PRERELEASE=0 ;;
    --adhoc) ADHOC=1 ;;
    --skip-tests) RUN_TESTS=0 ;;
    --skip-launch) LAUNCH_CHECK=0 ;;
    --target) TARGET="$2"; shift ;;
    -h|--help) sed -n '2,14p' "$0"; exit 0 ;;
    *) die "unknown option: $1" ;;
  esac
  shift
done

[[ "$VERSION" =~ ^([0-9]+\.[0-9]+\.[0-9]+)(-rc\.[0-9]+)?$ ]] \
  || die "usage: scripts/release.sh <major.minor.patch>[-rc.N] [options]"
BASE_VERSION="${BASH_REMATCH[1]}"
if [[ "$VERSION" != "$BASE_VERSION" ]]; then
  (( PRERELEASE )) || die "a release candidate cannot be --final"
fi
TAG="v$VERSION"
NAME="AppStack-$TAG-arm64"
DIST="$ROOT/dist"
ZIP="$DIST/$NAME.zip"
SUM="$ZIP.sha256"
DERIVED="$ROOT/build/release-DerivedData"

step "Checking toolchain and version"
require_macos_toolchain
PROJECT_VERSION="$(sed -n 's/.*MARKETING_VERSION = \([0-9.]*\);/\1/p' AppStack.xcodeproj/project.pbxproj | sort -u)"
[[ "$PROJECT_VERSION" == "$BASE_VERSION" ]] || die "project MARKETING_VERSION is '$PROJECT_VERSION', expected $BASE_VERSION. Update the project first."
grep -q "^## \[$BASE_VERSION\]" CHANGELOG.md || die "CHANGELOG.md has no '## [$BASE_VERSION]' section"
echo "Version $VERSION (tag $TAG)"

if (( PUBLISH )); then
  command -v gh >/dev/null || die "--publish needs the GitHub CLI: brew install gh && gh auth login"
  gh auth status >/dev/null 2>&1 || die "gh is not logged in: run gh auth login"
  if gh release view "$TAG" >/dev/null 2>&1; then die "release $TAG already exists"; fi
  if [[ -z "$TARGET" ]]; then
    git rev-parse --git-dir >/dev/null 2>&1 || die "not a git checkout: pass --target <commit SHA>"
    [[ -z "$(git status --porcelain)" ]] || die "working tree has uncommitted changes"
    TARGET="$(git rev-parse HEAD)"
  fi
  echo "Release target: $TARGET"
fi

step "Signing"
if (( ADHOC )); then
  SIGN=(CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= PROVISIONING_PROFILE_SPECIFIER=)
  echo "Ad hoc signing (no team; the widget's App Group is not team-prefixed)"
else
  TEAM="$(detect_team)"
  [[ -n "$TEAM" ]] || { no_team_help; exit 4; }
  SIGN=(DEVELOPMENT_TEAM="$TEAM" -allowProvisioningUpdates)
  echo "Apple Development signing, team $TEAM"
fi
BUILD_FLAGS=(-project AppStack.xcodeproj -scheme AppStack -destination 'platform=macOS,arch=arm64'
             -derivedDataPath "$DERIVED" ARCHS=arm64 ONLY_ACTIVE_ARCH=NO "${SIGN[@]}")

rm -rf "$DERIVED" "$DIST"
mkdir -p "$DIST" "$ROOT/build"
touch "$ROOT/build/.metadata_never_index"

if (( RUN_TESTS )); then
  step "Running unit tests"
  LOG="$ROOT/build/release-test.log"
  if ! xcodebuild test "${BUILD_FLAGS[@]}" >"$LOG" 2>&1; then
    grep -E "error:|recorded an issue|Expectation failed|Failing tests" "$LOG" | head -60 >&2 || true
    die "tests failed (full log: $LOG)"
  fi
  grep -E "Test run with .* passed|TEST SUCCEEDED" "$LOG" | tail -2 || true
fi

step "Clean Release build (arm64)"
# Strip symbols so the shipped binaries carry no debug map (it records the build machine's paths).
xcodebuild clean build "${BUILD_FLAGS[@]}" -configuration Release -quiet \
  DEPLOYMENT_POSTPROCESSING=YES STRIP_INSTALLED_PRODUCT=YES
APP="$DERIVED/Build/Products/Release/$APP_NAME"
[[ -d "$APP" ]] || die "build produced no $APP_NAME"
"$LSREGISTER" -u "$APP" >/dev/null 2>&1 || true

step "Packaging with ditto"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP"
(cd "$DIST" && shasum -a 256 "$NAME.zip" > "$NAME.zip.sha256")
cat "$SUM"

NOTES="$DIST/RELEASE_NOTES.md"
awk -v v="$BASE_VERSION" 'index($0, "## [" v "]") == 1 {f=1; next} /^## \[/ {f=0} f' CHANGELOG.md > "$NOTES"
[[ -s "$NOTES" ]] || echo "AppStack $TAG" > "$NOTES"

step "Verifying the packaged app"
CHECK_DIR="$(mktemp -d)"
trap 'rm -rf "$CHECK_DIR"' EXIT
ditto -x -k "$ZIP" "$CHECK_DIR"
X="$CHECK_DIR/$APP_NAME"
(cd "$DIST" && shasum -a 256 -c "$NAME.zip.sha256")
codesign --verify --deep --strict --verbose=1 "$X"
codesign -dv "$X" 2>&1 | grep -E '^(Identifier|Signature|TeamIdentifier)=' || true
[[ "$(lipo -archs "$X/Contents/MacOS/AppStack")" == "arm64" ]] || die "app binary is not arm64-only"
[[ -d "$X/Contents/PlugIns/AppStackWidget.appex" ]] || die "widget extension missing"
[[ "$(lipo -archs "$X/Contents/PlugIns/AppStackWidget.appex/Contents/MacOS/AppStackWidget")" == "arm64" ]] || die "widget binary is not arm64-only"
PLIST_VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$X/Contents/Info.plist")"
[[ "$PLIST_VERSION" == "$BASE_VERSION" ]] || die "bundle version $PLIST_VERSION != $BASE_VERSION"
echo "Bundle version $PLIST_VERSION, arm64, widget embedded"
for BIN in "$X/Contents/MacOS/AppStack" "$X/Contents/PlugIns/AppStackWidget.appex/Contents/MacOS/AppStackWidget"; do
  # Not grep -q: it exits early, strings gets SIGPIPE, and with pipefail the check would pass.
  if strings -a "$BIN" | grep '/Users/' >/dev/null; then
    strings -a "$BIN" | grep '/Users/' | head -3 >&2
    die "$(basename "$BIN") contains a local /Users/ path; refusing to package it"
  fi
done
echo "No local paths in binaries"
SIGNER="$(codesign -dvv "$X" 2>&1 | sed -n 's/^Authority=//p' | head -1)"
[[ -n "$SIGNER" ]] && echo "Signing certificate (visible to anyone who downloads the ZIP): $SIGNER"
echo "Gatekeeper assessment (informational; not notarized, so 'rejected' is expected):"
spctl --assess --type execute --verbose=2 "$X" 2>&1 | sed 's/^/  /' || true

if (( LAUNCH_CHECK )); then
  step "Launch check (extracted copy, outside Xcode)"
  open -n -g "$X"
  PID=""
  for _ in $(seq 1 15); do
    PID="$(pgrep -f "$X/Contents/MacOS/AppStack" | head -1 || true)"
    [[ -n "$PID" ]] && break
    sleep 1
  done
  [[ -n "$PID" ]] || die "packaged app did not launch"
  sleep 2
  kill -0 "$PID" 2>/dev/null || die "packaged app exited right after launch"
  echo "Launched and running (pid $PID); quitting"
  kill -TERM "$PID" 2>/dev/null || true
  sleep 1
  "$LSREGISTER" -u "$X" >/dev/null 2>&1 || true
fi

if (( PUBLISH )); then
  step "Publishing $TAG"
  FLAGS=(--title "AppStack $TAG" --notes-file "$NOTES" --target "$TARGET")
  (( PRERELEASE )) && FLAGS+=(--prerelease)
  gh release create "$TAG" "$ZIP" "$SUM" "${FLAGS[@]}"
  gh release view "$TAG" --json url,assets --jq '.url, (.assets[] | "\(.name) \(.size) bytes")'
fi

step "Done"
ls -l "$DIST"

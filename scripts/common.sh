# Shared helpers for AppStack scripts. Source, don't execute.

step() { printf '\n==> %s\n' "$*"; }
die() { echo "error: $*" >&2; exit 1; }

APP_NAME="AppStack.app"
BUNDLE_ID="com.mechakoush.appstack"
LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

require_macos_toolchain() {
  [[ "$(uname)" == "Darwin" ]] || die "AppStack must be built on macOS."
  command -v xcodebuild >/dev/null || die "xcodebuild not found. Install Xcode 26+ and run: sudo xcode-select -s /Applications/Xcode.app"
  echo "macOS $(sw_vers -productVersion) ($(uname -m)), $(xcodebuild -version | head -1), SDK $(xcrun --sdk macosx --show-sdk-version)"
  local sdk_major
  sdk_major="$(xcrun --sdk macosx --show-sdk-version | cut -d. -f1)"
  (( sdk_major >= 26 )) || die "macOS SDK 26 or later is required."
}

# Prints the team ID of the first "Apple Development" certificate in the keychain, or nothing.
detect_team() {
  if [[ -n "${APPSTACK_TEAM_ID:-}" ]]; then echo "$APPSTACK_TEAM_ID"; return; fi
  security find-certificate -a -c "Apple Development" -p 2>/dev/null \
    | openssl x509 -noout -subject 2>/dev/null \
    | sed -n 's/.*OU *= *\([A-Z0-9]\{10\}\).*/\1/p' | head -1 || true
}

no_team_help() {
  cat >&2 <<'MSG'
No Apple development team found. Signing for the widget's App Group needs one (a free Apple ID is enough):
  1. Open Xcode › Settings… › Accounts, click +, sign in with your Apple ID.
  2. Select your team › Manage Certificates… › + › Apple Development.
  3. Run this script again.
MSG
}

# Quit every running AppStack (whatever copy it runs from) and wait until it is gone.
quit_running() {
  osascript -e "tell application id \"$BUNDLE_ID\" to quit" >/dev/null 2>&1 || true
  for _ in 1 2 3 4 5; do pgrep -x AppStack >/dev/null || return 0; sleep 1; done
  pkill -x AppStack 2>/dev/null || true
  sleep 1
}

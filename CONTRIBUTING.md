# Contributing to AppStack

Thanks for your interest. AppStack is intentionally tiny, so the bar for new features is high, and bug fixes and polish are very welcome.

## Scope
- Read [docs/PRODUCT.md](docs/PRODUCT.md) first. Items under "Out of scope" will not be accepted.
- Please open an issue to discuss any new feature **before** writing code.
- No third-party dependencies, networking, analytics, polling timers or private APIs. Native Apple frameworks only.

## Development setup
- macOS 26+ on Apple silicon, Xcode 26+.
- Open `AppStack.xcodeproj`, choose your own team under **Signing & Capabilities** for the AppStack and AppStackWidget targets (a free Apple ID works), and press ⌘U to run the tests.
- Or from Terminal: `scripts/build.sh` (tests + Release build).
- Never commit your team ID, certificates, provisioning profiles, `xcuserdata`, build output or release ZIPs. `DEVELOPMENT_TEAM` stays empty in the project; the scripts pass it at build time.

## Changes
- Keep pull requests small and focused, and explain *why*.
- Add or update unit tests in `AppStackTests/` (Swift Testing) for logic changes. UI and widget behavior can't be unit-tested well: describe what you checked by hand on which macOS version.
- Pull requests run CI (unit tests + an ad hoc Release build on macOS 26). It must pass.
- Update `CHANGELOG.md` under an "Unreleased" heading for user-visible changes.
- Never claim something was tested if it wasn't.

## Style
- Follow the existing code: Swift, small types, `@MainActor` for UI state, comments that explain why.
- UI follows Apple's Human Interface Guidelines; the widget shows only app icons (see [docs/DESIGN.md](docs/DESIGN.md)).

## Reporting bugs
Open an issue using the bug report form. It asks for:
- the macOS version and Mac model
- the AppStack version (AppStack › About AppStack)
- what you did, what you expected and what happened

Do not post personal files. For security problems, follow [SECURITY.md](SECURITY.md) instead.

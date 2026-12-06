# Acceptance criteria
Record each item as PASS, FAIL or NOT RUN with OS/build and evidence. Do not infer manual success from unit tests.

## Functional
- Create at least three collections; rename and delete safely.
- Drop valid .app bundles into the window; reject non-app files; originals untouched; duplicates within a collection refused.
- Reorder and remove apps; changes appear in the widget without restarting anything.
- Widget Edit sheet lists collections; each widget shows the chosen collection.
- Clicking a widget icon opens/activates the correct app, whether or not AppStack is running; AppStack does not stay running afterwards.
- Missing or moved apps handled without crash; removable.
- Quit/relaunch preserves collections and order; corrupt JSON handled without overwriting the original.
- No Dock icon or process at rest; Dock icon only while the window is open; closing the window quits.

## Visual and accessibility
- Widget shows only original app icons in all four sizes; light/dark and dimmed desktop states look correct.
- VoiceOver announces app names in the widget and controls in the window; keyboard works in the window.

## Engineering
- Build and tests run in Xcode on macOS 26+; document exact commands and results.
- No external packages, network calls, telemetry, polling timers, private APIs or unnecessary permissions.
- Measure time from widget click to app activation and AppStack's memory while the window is open.
- Standalone .app launches; signing/notarization status documented.

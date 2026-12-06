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

## Manual test checklist
For a release, on a Mac with a fresh `scripts/build.sh --install --replace`. Record each result in STATUS.md with the macOS version.

1. **Collections:** create 3, rename one, clear a name (shows "Untitled Collection"), delete one (another gets selected).
2. **Adding apps:** drag 2 apps from Finder; drag a text file (refused, beep); drag the same app twice (refused); use Add Applications…
3. **Reorder and remove:** drag an app to a new position, remove one; the widget updates within a second.
4. **Widget sizes:** add small, medium, large and extra large widgets; each shows only icons in an even grid; Edit sheet lists the collections.
5. **Appearance:** switch light/dark (System Settings › Appearance), click another window so the desktop dims, try a tinted widget style if available.
6. **Launching:** with AppStack quit, click an icon (app opens, AppStack doesn't stay in Activity Monitor); with the window open, click an icon (window stays).
7. **Missing app:** add a copy of an app, move that copy to the Trash, click it in the widget: an alert offers to remove it.
8. **Resting state:** close the window; AppStack disappears from the Dock and Activity Monitor.
9. **Restart persistence:** restart the Mac; widgets and collection order are unchanged.
10. **VoiceOver** (⌘F5): in the widget it reads app names; in the window, every control has a name and works with the keyboard (Tab, arrows, Space).
11. **Performance:** `scripts/measure.sh`; paste results into PERFORMANCE.md.

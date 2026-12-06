# Changelog

## [Unreleased]
### Added
- `scripts/measure.sh` measures resting state, window CPU and memory, and widget-link launch latency on your Mac; see docs/PERFORMANCE.md.

### Fixed
- If collections can't be saved (for example, the disk is full), AppStack now says so once, instead of only logging it, and keeps retrying with each change.
- Clicking a widget icon no longer rewrites the collections file and the widget data each time AppStack quits; it writes only when something changed.
- When AppStack is started by a widget click, it opens the app before refreshing the widget data, and skips an old launch-at-login check, so the app opens sooner.
- A collection whose name was cleared shows as "Untitled Collection" instead of an empty row (in the window and the widget's Edit sheet).
- After deleting the selected collection, the window selects another one instead of showing "No Collection Selected".

## [0.1.2] - 2026-12-06
### Fixed
- Widget icons sit in a grid that spreads evenly over the whole widget (equal gaps between icons and at the edges), instead of being packed to the left.
- Drag to reorder apps in the AppStack window now works. Apps dragged in from Finder can also be dropped at a specific position in the list.

## [0.1.1] - 2026-12-06
Initial public release, distributed as source. Build it yourself; see README › Install.

### Features
- Native WidgetKit desktop widget in small, medium, large and extra large sizes, showing the original icons of one app collection (up to 4, 8, 16 or 32 apps). Click an icon to open the app.
- Choose the collection in the widget's standard Edit sheet.
- AppStack window: create, rename and delete collections; drag apps in from Finder or use Add Applications; reorder and remove apps.
- Moved apps are found again by bundle identifier; missing apps can be removed.
- Local-only storage in `~/Library/Application Support/AppStack`. No network access, no telemetry.

### Reliability
- An unreadable data file is moved aside, never overwritten. If it can't even be moved aside, AppStack saves nothing for that session and explains what to check.
- Widget icons are content-addressed (SHA-256 of the app's identity, version and modification date): no file-name collisions, updated apps get fresh icons, unused icons are cleaned up.
- 29 unit tests (Swift Testing), run in CI on every pull request.

### Notes
- Apple silicon only; macOS 26 or later.
- No prebuilt download yet: builds without a developer team can't share data with the widget, and AppStack is not yet Developer ID signed or notarized. See docs/DISTRIBUTION.md.

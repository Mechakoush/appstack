# Changelog

## [Unreleased]
### Fixed
- Widget icons are spread evenly over the whole widget for any number of apps: equal gaps, balanced rows, and the group centered, instead of being packed into the top-left corner.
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

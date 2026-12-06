# Status

Current version: **0.1.2** (source release). Install by building from source.

## Verified
- Unit tests: 34 tests in 6 suites pass with Xcode 26.6 (GitHub Actions, macOS 26 runner, ad hoc signing; `main` after the post-release audit fixes). 0.1.1 (29 tests) also passed with Xcode 27.2 on macOS 27.2.1 (Apple Development signing).
- 0.1.2 on macOS 27.2.1, source build: the medium widget shows its icons in an evenly spaced grid (5 apps, dark desktop); dragging apps up and down in the window reorders them.
- Built from source with Apple Development signing on macOS 27.2.1: the app installs, the widget lists the collections in its Edit sheet and shows their app icons.
- Builds signed ad hoc (no team) **do not work**: the widget lists no collections, because macOS grants no App Group container without a team. Prebuilt downloads therefore wait for Developer ID signing.

## Known risks
1. Order of the launch notification and the URL event at cold start: handled both ways, and the "link arrives before loading" case has a unit test; not tested end to end.
2. Click latency was measured with Terminal's `open`, not a real click; the WidgetKit click → link step isn't included ([PERFORMANCE.md](PERFORMANCE.md)).
3. Whether an updated app's new icon appears in the widget is untested (`NSWorkspace.icon(forFile:)` may cache).
4. Developer ID signing and notarization not set up yet (see DISTRIBUTION.md).

## Acceptance matrix (0.1.2)
See [ACCEPTANCE.md](ACCEPTANCE.md) for the criteria.

| # | Criterion | Status |
|---|---|---|
| F1 | ≥3 collections; rename; delete | Partly verified: 4 collections, 2 renamed (macOS 27.2.1, 0.1.2 window screenshot); delete by hand NOT RUN; unit tests cover the model |
| F2 | Drop .app into window; non-apps rejected; duplicates refused | Unit tests only |
| F3 | Reorder/remove reflected in widget | NOT RUN |
| F4 | Edit sheet lists collections; widget shows chosen one | PASS (macOS 27.2.1, source build) |
| F5 | Click opens correct app, AppStack running or not; AppStack quits afterwards | Partly verified: with AppStack quit, a widget click opened the app and AppStack quit (macOS 27.2.1, 2026-12-06); with the window open: NOT RUN |
| F6 | Missing app handled | Unit tests only (resolve) |
| F7 | Relaunch preserves data; corrupt JSON kept | Unit tests only |
| F8 | No Dock icon/process at rest; Dock icon only with window; close quits | NOT RUN |
| V1 | Icons only, all four sizes, light/dark, dimmed desktop | Medium size, dark mode checked (grid layout, 0.1.2) |
| V2 | VoiceOver in widget and window | NOT RUN |
| E1 | Build + tests on macOS 26+ | PASS |
| E2 | No packages/network/telemetry/polling/private APIs | PASS (source review 2026-12-06: imports are Apple frameworks only; no networking, timers or private API calls; entitlements: App Group, widget sandbox) |
| E3 | Click-to-open latency; memory with window open | PASS (measured 2026-12-06: link → app in front 181 ms median; window 30.5 MB, 0 % CPU idle; see PERFORMANCE.md) |
| E4 | Standalone .app; signing documented | PASS (source build; DISTRIBUTION.md) |

# Status

Current version: **0.1.2** (source release). Install by building from source.

## Verified
- Unit tests: 30 tests pass with Xcode 26.6 (GitHub Actions, macOS 26 runner, ad hoc signing). 0.1.1 (29 tests) also passed with Xcode 27.2 on macOS 27.2.1 (Apple Development signing).
- 0.1.2 on macOS 27.2.1, source build: the medium widget shows its icons in an evenly spaced grid (5 apps, dark desktop); dragging apps up and down in the window reorders them.
- Built from source with Apple Development signing on macOS 27.2.1: the app installs, the widget lists the collections in its Edit sheet and shows their app icons.
- Builds signed ad hoc (no team) **do not work**: the widget lists no collections, because macOS grants no App Group container without a team. Prebuilt downloads therefore wait for Developer ID signing.

## Known risks
1. Order of the launch notification and the URL event at cold start (handled both ways; not deliberately tested).
2. Latency of a widget click (cold start of AppStack) not measured.
3. Whether an updated app's new icon appears in the widget without restarting AppStack is untested (`NSWorkspace.icon(forFile:)` may cache).
4. Developer ID signing and notarization not set up yet (see DISTRIBUTION.md).

## Acceptance matrix (0.1.2)
See [ACCEPTANCE.md](ACCEPTANCE.md) for the criteria.

| # | Criterion | Status |
|---|---|---|
| F1 | ≥3 collections; rename; delete | Partly verified (3 collections created; unit tests cover the model) |
| F2 | Drop .app into window; non-apps rejected; duplicates refused | Unit tests only |
| F3 | Reorder/remove reflected in widget | NOT RUN |
| F4 | Edit sheet lists collections; widget shows chosen one | PASS (macOS 27.2.1, source build) |
| F5 | Click opens correct app, AppStack running or not; AppStack quits afterwards | NOT RUN |
| F6 | Missing app handled | Unit tests only (resolve) |
| F7 | Relaunch preserves data; corrupt JSON kept | Unit tests only |
| F8 | No Dock icon/process at rest; Dock icon only with window; close quits | NOT RUN |
| V1 | Icons only, all four sizes, light/dark, dimmed desktop | Medium size, dark mode checked (grid layout, 0.1.2) |
| V2 | VoiceOver in widget and window | NOT RUN |
| E1 | Build + tests on macOS 26+ | PASS |
| E2 | No packages/network/telemetry/polling/private APIs | PASS (source review) |
| E3 | Click-to-open latency; memory with window open | NOT RUN |
| E4 | Standalone .app; signing documented | PASS (source build; DISTRIBUTION.md) |

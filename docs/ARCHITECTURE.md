# Architecture
One macOS app target (AppKit lifecycle + SwiftUI views), one WidgetKit extension and unit tests. No private APIs, no third-party code, no networking.

## Components
- `AppStack/AppStackApp.swift`: AppKit entry point and menus. `LSUIElement` keeps the app out of the Dock; the activation policy becomes `.regular` only while the AppStack window is open. Launched normally → shows the window; launched for an `appstack://` link → opens the app and quits. Closing the window quits.
- `AppModel`: collections, debounced persistence (on change, never polling; on quit only if something changed), app launching, widget-link handling, window. On a cold start from a widget click, the pending link is handled before the widget data is republished.
- `CollectionStore`: versioned JSON in `~/Library/Application Support/AppStack`, atomic writes. A corrupt or newer-version file is moved aside and never overwritten. If it can't even be moved aside, `load()` returns `.unavailable`, and `AppModel` then saves nothing (and publishes nothing to the widget) for that session. Decoding ignores fields from older versions.
- `AppLauncher`: validates .app bundles, resolves moved apps by bundle ID, opens apps with `NSWorkspace.openApplication`, icons via `NSWorkspace.icon(forFile:)`.
- `WidgetPublisher` (app) + `Shared/WidgetShared.swift`: after each save the app writes `widget.json` and 128 px icon PNGs to the shared App Group container (`<TeamID>.com.mechakoush.appstack`) and reloads the widget timeline only if the snapshot changed. Icon files are named by a SHA-256 of bundle ID, path, version, modification dates and pixel size. That way names never collide, an updated app gets a new file, and unchanged apps reuse theirs. Files no longer referenced are deleted after each publish.
- `AppStackWidget/`: `AppIntentConfiguration` with a collection picker (`AppEntity` + `EntityQuery` over the snapshot), timeline policy `.never` (reloaded by the app), icon grid of `Link`s to `appstack://open?collection=…&app=…`.

## Why links instead of launching from the widget
The widget extension is sandboxed and its ability to launch arbitrary apps is unverified, so a click opens the AppStack URL; LaunchServices starts AppStack invisibly, which opens the app and exits. Cost: a short cold start per click. Only apps already in a collection can be opened through the URL.

## Security and distribution
The widget extension is sandboxed (required). The app is not sandboxed (it stores and launches arbitrary app locations chosen by the user) and has only the App Group entitlement. Local builds are signed automatically with the builder's Apple Development team (a free Apple ID suffices); GitHub Actions builds are signed ad hoc. Not notarized. Release binaries are stripped. See [DISTRIBUTION.md](DISTRIBUTION.md).

# AppStack

Native macOS desktop widgets for your app collections. Each AppStack widget shows the original icons of a group of apps you choose; click an icon to open the app.

AppStack is deliberately small: one window to manage collections, one native WidgetKit widget, nothing running in the background, no network access.

<p align="center">
  <img src="docs/images/widget-medium.png" width="480" alt="A medium AppStack widget on the macOS desktop showing five app icons in an evenly spaced grid: four in the top row, one below">
</p>
<p align="center">
  <img src="docs/images/window.png" width="560" alt="The AppStack window: a list of collections on the left and the five apps of the selected collection on the right">
</p>

**Status:** early development (v0.1.2). Build from source; see the [changelog](CHANGELOG.md).

## Features
- Native desktop widget in small, medium, large and extra large sizes (up to 4, 8, 16 and 32 apps).
- Each widget shows one collection, chosen in the widget's standard **Edit Widget** sheet.
- Only the apps' original icons appear in the widget: no labels, no custom chrome. Light, dark, tinted and dimmed desktop appearances are handled by macOS.
- Manage collections in the AppStack window: create, rename, delete; drag apps in from Finder, reorder, remove.
- Apps that were moved are found again by bundle identifier; missing apps can be removed from a collection.

## System requirements
- macOS 26 or later
- A Mac with Apple silicon (M1 or later). Intel Macs are not supported.
- About 5 MB of disk space

## Install
There is **no downloadable build yet**: install by building from source (about 5 minutes, free).

Why: the widget gets its data from the app through an App Group, which macOS only grants to apps signed by a developer team. Builds without a team (ad hoc) were tested on 2026-12-06 and the widget stayed empty, so they aren't published. Downloadable builds will come once AppStack is signed with a Developer ID and notarized.

1. Install Xcode 26 or later from the App Store and open it once.
2. In Xcode › Settings › Accounts, add your Apple ID (a free one is fine), then **Manage Certificates › + › Apple Development**.
3. In Terminal:
   ```bash
   git clone https://github.com/Mechakoush/appstack.git && cd appstack
   ```
   ```bash
   scripts/build.sh --install --open
   ```
   This runs the tests, builds AppStack signed with your own team, and installs it in Applications.
4. In the AppStack window, create a collection and drag apps into it from Finder, or use **Add Applications…**.
5. Right-click the desktop › **Edit Widgets…**, search for **AppStack**, and drag a widget to the desktop. Right-click the widget › **Edit "AppStack"** to choose its collection.

**Update:** `git pull && scripts/build.sh --install --replace`.
**Uninstall:** remove AppStack widgets, quit AppStack, move it to the Trash, and optionally delete `~/Library/Application Support/AppStack`.

## How it works
Clicking an icon in the widget opens an `appstack://` link. macOS starts AppStack in the background (no Dock icon, no window), AppStack opens the app you clicked and then quits. The AppStack window, and its Dock icon, appear only when you open AppStack yourself. Closing the window quits it. Nothing runs at rest.

## Privacy
- No network access, no analytics, no telemetry, no accounts.
- Your collections are stored only on your Mac, in `~/Library/Application Support/AppStack/collections.json`. AppStack also writes a copy of the collection names and app icons to its own shared container, so the widget can show them.
- AppStack reads only the apps you add (their name, bundle identifier, version and icon). It never modifies them.
- The app is not sandboxed because it opens apps anywhere on disk; the widget extension is sandboxed. See [SECURITY.md](SECURITY.md).

## Signing and notarization
- AppStack is **not notarized** and has no Developer ID signature yet. Building from source signs it with your own Apple Development certificate, so it runs on your Mac without Gatekeeper warnings.
- Do not turn off Gatekeeper or System Integrity Protection for AppStack.
- Details: [docs/DISTRIBUTION.md](docs/DISTRIBUTION.md).

## Known limitations
- **No downloadable build yet** (see Install). Builds without a developer team can't share data with the widget, so they aren't published.
- **Not notarized.** Fine for your own source build; other people would see a Gatekeeper warning.
- **Widget clicks start AppStack briefly** (it opens the app, then quits). Measured: about 0.2 s to bring an already running app to the front, 0.4 s with a cold start (M4 Max; see [docs/PERFORMANCE.md](docs/PERFORMANCE.md)).
- **The widget updates when AppStack runs.** Changes made in the window appear right away. If an app updates its icon, the widget should pick up the new one the next time AppStack opens (by design; not yet tested).
- Widgets show at most 4 / 8 / 16 / 32 apps (small / medium / large / extra large); further apps in the collection are not shown.
- Apple silicon and macOS 26+ only. No collection name inside the widget, by design.

## FAQ
**Why is there no download?** The widget reads its data through an App Group, which macOS grants only to apps signed by a developer team. A downloadable build needs Developer ID signing and notarization (a paid Apple Developer membership). Until then, building from source with a free Apple ID is the way to install.

**Does AppStack run in the background?** No. Nothing runs at rest. A widget click starts AppStack invisibly; it opens the app and quits.

**Does it collect any data or use the network?** No network access, analytics or accounts. Everything stays in two local files; see Privacy.

**Can I show the collection name, labels or a custom background in the widget?** No. The widget shows only the apps' own icons, and macOS draws the widget background. That's the design, not a missing feature.

**The widget looks out of date after I updated AppStack.** Remove the widget and add it again; if that doesn't help, log out and back in. macOS caches widget extensions.

**How do I add more apps than the widget shows?** Use a bigger widget size, or split the apps into two collections and add two widgets.

## Maintaining and releases
See [docs/MAINTAINING.md](docs/MAINTAINING.md) (triage, versions, releases, testing, privacy) and [docs/RELEASING.md](docs/RELEASING.md).

## Contributing and security
- [CONTRIBUTING.md](CONTRIBUTING.md): scope, code style and how to send changes.
- [SECURITY.md](SECURITY.md): how to report a vulnerability privately.

## Documentation
[Product](docs/PRODUCT.md) · [Design](docs/DESIGN.md) · [Architecture](docs/ARCHITECTURE.md) · [Roadmap](docs/ROADMAP.md) · [Acceptance](docs/ACCEPTANCE.md) · [Status](docs/STATUS.md) · [Performance](docs/PERFORMANCE.md) · [Distribution](docs/DISTRIBUTION.md) · [Releasing](docs/RELEASING.md) · [Maintaining](docs/MAINTAINING.md)

## Stack
Swift, SwiftUI, AppKit, WidgetKit and App Intents. No third-party dependencies.

## License
[MIT](LICENSE). App icons shown in the widget belong to their respective apps; AppStack only displays the icons macOS provides.

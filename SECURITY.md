# Security policy

## Supported versions
Only the latest release receives fixes. AppStack is in early development (0.x).

## Reporting a vulnerability
Please **do not open a public issue** for security problems.

Report it privately through GitHub: on this repository's **Security** tab choose **Report a vulnerability** (GitHub private vulnerability reporting). Include the affected version, macOS version, steps to reproduce and the impact you expect.

You should get an acknowledgement within 7 days. This is a one-person, spare-time project, so fixes may take longer; you'll be kept informed and credited unless you prefer not to be.

## Security model (what AppStack does and doesn't do)
- **No network access.** AppStack makes no network connections and has no network entitlements.
- **Local data only:** `~/Library/Application Support/AppStack/collections.json` (collection names, app paths and bundle identifiers) and the App Group container (widget snapshot and icon PNGs).
- **The app is not sandboxed**, because it must open applications from any location the user chooses. It only opens apps the user explicitly added to a collection.
- **The widget extension is sandboxed.** It reads only the shared snapshot and icons.
- **`appstack://open?collection=<id>&app=<id>` links** are accepted from any source (any app or web page can open a custom URL). They can only open an app that is already in one of your collections, identified by random IDs, and they never add, change or remove anything.
- **No binaries are published.** AppStack is distributed as source and built with your own signing identity. Prebuilt downloads will come only with Developer ID signing and notarization; they will be published with a SHA-256 checksum.

import AppKit
import WidgetKit

/// Writes the widget snapshot and app icons to the App Group container, then reloads widgets.
/// Does nothing when the app was built without an App Group (e.g. ad hoc signing).
///
/// Icons are content-addressed: the file name hashes the app's identity, version and modification
/// date, so an updated app gets a new file, unchanged apps reuse theirs, and files no longer referenced
/// by the snapshot are deleted.
@MainActor
enum WidgetPublisher {
    static let iconPixels = 128

    static func publish(_ collections: [AppCollection]) {
        guard let snapshotURL = WidgetShared.snapshotURL, let iconsURL = WidgetShared.iconsURL else { return }
        do {
            try FileManager.default.createDirectory(at: iconsURL, withIntermediateDirectories: true)
            let snapshot = WidgetSnapshot(collections: collections.map { c in
                WidgetSnapshot.Collection(id: c.id, name: c.displayName, apps: c.apps.map { app in
                    let appURL = AppLauncher.resolve(app) ?? app.url
                    let file = iconFileName(for: app, at: appURL)
                    writeIconIfNeeded(appURL: appURL, to: iconsURL.appendingPathComponent(file))
                    return WidgetSnapshot.App(id: app.id, name: app.displayName, icon: file)
                })
            })
            if WidgetShared.loadSnapshot() != snapshot {
                try JSONEncoder().encode(snapshot).write(to: snapshotURL, options: .atomic)
                WidgetCenter.shared.reloadTimelines(ofKind: WidgetShared.kind)
            }
            removeOrphanIcons(in: iconsURL, keeping: Set(snapshot.collections.flatMap { $0.apps.map(\.icon) }))
        } catch {
            NSLog("AppStack: failed to publish widget data: \(error.localizedDescription)")
        }
    }

    /// Name of the icon file for an app as it currently is on disk.
    static func iconFileName(for app: AppReference, at appURL: URL) -> String {
        // Read from disk each time: Bundle and URL cache these values, which would hide an update.
        var bundleURL = appURL
        bundleURL.removeAllCachedResourceValues()
        var plistURL = appURL.appendingPathComponent("Contents/Info.plist")
        plistURL.removeAllCachedResourceValues()
        let info = (try? Data(contentsOf: plistURL))
            .flatMap { try? PropertyListSerialization.propertyList(from: $0, format: nil) } as? [String: Any]
        let modified = (try? bundleURL.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        let plistModified = (try? plistURL.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        return WidgetShared.iconFileName(for: [
            "v1", "\(iconPixels)",
            app.bundleIdentifier ?? "",
            appURL.standardizedFileURL.path,
            info?["CFBundleShortVersionString"] as? String ?? "",
            info?["CFBundleVersion"] as? String ?? "",
            modified.map { "\($0.timeIntervalSinceReferenceDate)" } ?? "",
            plistModified.map { "\($0.timeIntervalSinceReferenceDate)" } ?? "",
        ])
    }

    /// Deletes every file in the icons folder that the snapshot no longer references
    /// (old app versions, removed apps, files from the pre-0.1.1 naming scheme, interrupted writes).
    /// The folder belongs to AppStack alone.
    static func removeOrphanIcons(in iconsURL: URL, keeping referenced: Set<String>) {
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(at: iconsURL, includingPropertiesForKeys: nil) else { return }
        for file in files where !referenced.contains(file.lastPathComponent) {
            try? fm.removeItem(at: file)
        }
    }

    private static func writeIconIfNeeded(appURL: URL, to url: URL) {
        guard !FileManager.default.fileExists(atPath: url.path) else { return }
        // Read the icon fresh from disk (not from IconCache), so an updated app's new icon is used.
        let icon = NSWorkspace.shared.icon(forFile: appURL.path)
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: iconPixels, pixelsHigh: iconPixels,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        icon.draw(in: NSRect(x: 0, y: 0, width: iconPixels, height: iconPixels))
        NSGraphicsContext.restoreGraphicsState()
        do {
            guard let png = rep.representation(using: .png, properties: [:]) else { return }
            try png.write(to: url, options: .atomic)
        } catch {
            NSLog("AppStack: failed to write widget icon: \(error.localizedDescription)")
        }
    }
}

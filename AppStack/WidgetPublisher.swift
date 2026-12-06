import AppKit
import OSLog
import WidgetKit

/// Writes the widget snapshot and app icons to the App Group container, then asks WidgetKit to reload.
/// Does nothing when the app was built without an App Group (e.g. ad hoc signing).
///
/// Icons are content-addressed: the file name hashes the app's identity, version and modification
/// date, so an updated app gets a new file and unchanged apps reuse theirs. Icons no longer referenced
/// are kept for `orphanGracePeriod`, because a widget timeline rendered from the previous snapshot may
/// still be shown (and re-rendered) until WidgetKit processes the reload.
@MainActor
enum WidgetPublisher {
    static let iconPixels = 128
    static let orphanGracePeriod: TimeInterval = 24 * 60 * 60

    enum Outcome: Equatable {
        /// Built without an App Group: there is no widget data to write.
        case noContainer
        /// Snapshot unchanged and no reload forced.
        case unchanged
        /// New snapshot written and a reload requested.
        case published
        /// Snapshot unchanged, reload requested anyway (`force`).
        case reloaded
        /// Writing the snapshot failed; no reload requested (the widget keeps its last good data).
        case failed

        var requestedReload: Bool { self == .published || self == .reloaded }
    }

    /// Diagnostics only: counts and outcomes, never collection names, app names or paths.
    /// Read with: log show --last 1h --predicate 'subsystem == "com.mechakoush.appstack"'
    static let log = Logger(subsystem: "com.mechakoush.appstack", category: "publish")

    @discardableResult
    static func publish(_ collections: [AppCollection], force: Bool = false,
                        snapshotURL: URL? = WidgetShared.snapshotURL,
                        iconsURL: URL? = WidgetShared.iconsURL,
                        now: Date = Date(),
                        reload: () -> Void = { WidgetCenter.shared.reloadTimelines(ofKind: WidgetShared.kind) })
        -> Outcome {
        guard let snapshotURL, let iconsURL else {
            log.notice("publish skipped: no App Group container")
            return .noContainer
        }
        var iconFailures = 0
        let snapshot = WidgetSnapshot(collections: collections.map { c in
            WidgetSnapshot.Collection(id: c.id, name: c.displayName, apps: c.apps.map { app in
                let appURL = AppLauncher.resolve(app) ?? app.url
                let file = iconFileName(for: app, at: appURL)
                // A missing icon is drawn as a placeholder by the widget; the app still appears.
                if !writeIconIfNeeded(appURL: appURL, to: iconsURL.appendingPathComponent(file)) { iconFailures += 1 }
                return WidgetSnapshot.App(id: app.id, name: app.displayName, icon: file)
            })
        })
        let previous = WidgetShared.loadSnapshot(from: snapshotURL)
        let changed = previous != snapshot
        if changed {
            do {
                try JSONEncoder().encode(snapshot).write(to: snapshotURL, options: .atomic)
            } catch {
                log.error("publish failed: snapshot not written (\(error.localizedDescription, privacy: .public))")
                return .failed
            }
            // Icons the previous snapshot used become unreferenced now; start their grace period.
            markRetired(previous.map(referencedIcons) ?? [], in: iconsURL, at: now)
        }
        if changed || force { reload() }
        removeOrphanIcons(in: iconsURL, keeping: referencedIcons(snapshot), unusedSince: now.addingTimeInterval(-orphanGracePeriod))
        let apps = snapshot.collections.reduce(0) { $0 + $1.apps.count }
        log.notice("publish: collections=\(snapshot.collections.count, privacy: .public) apps=\(apps, privacy: .public) changed=\(changed, privacy: .public) reload=\(changed || force, privacy: .public) iconFailures=\(iconFailures, privacy: .public)")
        return changed ? .published : (force ? .reloaded : .unchanged)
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

    static func referencedIcons(_ snapshot: WidgetSnapshot) -> Set<String> {
        Set(snapshot.collections.flatMap { $0.apps.map(\.icon) })
    }

    /// Records when icons stopped being referenced (their modification date), so the grace period
    /// counts from then rather than from when the icon was first written.
    static func markRetired(_ names: Set<String>, in iconsURL: URL, at date: Date) {
        for name in names {
            try? FileManager.default.setAttributes([.modificationDate: date],
                                                   ofItemAtPath: iconsURL.appendingPathComponent(name).path)
        }
    }

    /// Deletes files in the icons folder that the snapshot doesn't reference and that haven't been
    /// used since `cutoff` (old app versions, removed apps, older naming schemes, interrupted writes).
    /// The folder belongs to AppStack alone.
    static func removeOrphanIcons(in iconsURL: URL, keeping referenced: Set<String>, unusedSince cutoff: Date) {
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(at: iconsURL, includingPropertiesForKeys: [.contentModificationDateKey])
        else { return }
        for file in files where !referenced.contains(file.lastPathComponent) {
            let modified = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
            if (modified ?? .distantPast) < cutoff { try? fm.removeItem(at: file) }
        }
    }

    /// Returns false if the icon could not be written.
    private static func writeIconIfNeeded(appURL: URL, to url: URL) -> Bool {
        let fm = FileManager.default
        guard !fm.fileExists(atPath: url.path) else { return true }
        do {
            try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        } catch {
            return false
        }
        // Read the icon fresh from disk (not from IconCache), so an updated app's new icon is used.
        let icon = NSWorkspace.shared.icon(forFile: appURL.path)
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: iconPixels, pixelsHigh: iconPixels,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return false }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        icon.draw(in: NSRect(x: 0, y: 0, width: iconPixels, height: iconPixels))
        NSGraphicsContext.restoreGraphicsState()
        guard let png = rep.representation(using: .png, properties: [:]) else { return false }
        do {
            try png.write(to: url, options: .atomic)
            return true
        } catch {
            log.error("icon not written (\(error.localizedDescription, privacy: .public))")
            return false
        }
    }
}

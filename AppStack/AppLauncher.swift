import AppKit

/// Validates, resolves, launches and draws icons for application shortcuts.
enum AppLauncher {
    /// Returns a reference if `url` is an application bundle; nil for anything else.
    static func reference(for url: URL) -> AppReference? {
        let url = url.standardizedFileURL
        guard url.isFileURL, url.pathExtension.lowercased() == "app" else { return nil }
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue else {
            return nil
        }
        let bundle = Bundle(url: url)
        guard let bundle, bundle.bundlePath.hasSuffix(".app") else { return nil }
        return AppReference(bundleIdentifier: bundle.bundleIdentifier, url: url)
    }

    /// Current location of the app: the stored path if it still exists, otherwise looked up by bundle ID.
    static func resolve(_ app: AppReference) -> URL? {
        if FileManager.default.fileExists(atPath: app.url.path) { return app.url }
        if let id = app.bundleIdentifier {
            return NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
        }
        return nil
    }

    /// Launches or activates the app. Calls `completion(false)` on the main actor if it cannot be opened.
    @MainActor
    static func open(_ app: AppReference, completion: @escaping @MainActor (Bool) -> Void) {
        guard let url = resolve(app) else { completion(false); return }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: config) { _, error in
            Task { @MainActor in completion(error == nil) }
        }
    }

    @MainActor
    static func revealInFinder(_ app: AppReference) {
        guard let url = resolve(app) else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }
}

/// Small in-memory icon cache keyed by path; icons are drawn lazily by AppKit at display size.
@MainActor
final class IconCache {
    static let shared = IconCache()
    private var icons: [String: NSImage] = [:]

    func icon(for app: AppReference) -> NSImage {
        var url = AppLauncher.resolve(app) ?? app.url
        url.removeAllCachedResourceValues()
        let modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        // Keyed by modification date too, so an app updated while AppStack runs shows its new icon.
        let key = "\(url.path)|\(modified?.timeIntervalSinceReferenceDate ?? 0)"
        if let icon = icons[key] { return icon }
        let icon = NSWorkspace.shared.icon(forFile: url.path)
        icons[key] = icon
        return icon
    }
}

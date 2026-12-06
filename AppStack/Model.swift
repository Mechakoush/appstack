import Foundation

/// A shortcut to an installed application. Never the application itself.
struct AppReference: Codable, Identifiable, Hashable {
    var id: UUID
    var bundleIdentifier: String?
    var url: URL

    init(id: UUID = UUID(), bundleIdentifier: String?, url: URL) {
        self.id = id
        self.bundleIdentifier = bundleIdentifier
        self.url = url
    }

    /// Name derived from the bundle file name; used in Settings and for accessibility.
    var displayName: String {
        url.deletingPathExtension().lastPathComponent
    }

    /// True when `other` points at the same application.
    func isSameApp(as other: AppReference) -> Bool {
        if let a = bundleIdentifier, let b = other.bundleIdentifier { return a == b }
        return url.standardizedFileURL.path == other.url.standardizedFileURL.path
    }
}

/// A named group of apps shown by an AppStack widget.
/// Files from older versions contain extra panel fields; they are ignored when decoding.
struct AppCollection: Codable, Identifiable, Hashable {
    var id: UUID
    /// Shown in Settings and in the widget's Edit sheet, never inside the widget.
    var name: String
    var apps: [AppReference]

    init(id: UUID = UUID(), name: String, apps: [AppReference] = []) {
        self.id = id
        self.name = name
        self.apps = apps
    }

    /// Name shown in the window and in the widget's Edit sheet. A name the user cleared would
    /// otherwise show as an empty, hard-to-click row.
    var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Untitled Collection" : trimmed
    }

    /// Removes duplicate apps (same app may appear in different collections, not twice in one).
    mutating func normalize() {
        var seen: [AppReference] = []
        for app in apps where !seen.contains(where: { $0.id == app.id || $0.isSameApp(as: app) }) {
            seen.append(app)
        }
        apps = seen
    }

    func contains(_ app: AppReference) -> Bool {
        apps.contains { $0.isSameApp(as: app) }
    }

    /// Inserts an app, refusing duplicates within this collection. Returns true if inserted.
    @discardableResult
    mutating func insert(_ app: AppReference, at index: Int? = nil) -> Bool {
        guard !contains(app) else { return false }
        let i = min(max(index ?? apps.count, 0), apps.count)
        apps.insert(app, at: i)
        return true
    }

    @discardableResult
    mutating func remove(appID: UUID) -> AppReference? {
        guard let i = apps.firstIndex(where: { $0.id == appID }) else { return nil }
        return apps.remove(at: i)
    }
}

extension AppCollection {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try c.decode(UUID.self, forKey: .id),
            name: try c.decodeIfPresent(String.self, forKey: .name) ?? "Collection",
            apps: try c.decodeIfPresent([AppReference].self, forKey: .apps) ?? [])
    }
}

/// Root of the persisted file.
struct StoreFile: Codable {
    static let currentVersion = 1
    var schemaVersion: Int
    var collections: [AppCollection]
}

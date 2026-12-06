import CryptoKit
import Foundation

/// Data the app publishes for the widget, stored in the shared App Group container.
struct WidgetSnapshot: Codable, Equatable {
    struct App: Codable, Identifiable, Hashable {
        var id: UUID
        var name: String
        /// File name of a PNG inside `WidgetShared.iconsURL`.
        var icon: String
    }

    struct Collection: Codable, Identifiable, Hashable {
        var id: UUID
        var name: String
        var apps: [App]
    }

    var collections: [Collection]
}

/// Constants and helpers shared by the app and the widget extension.
enum WidgetShared {
    static let kind = "AppStackCollection"
    static let urlScheme = "appstack"

    /// `$(TeamIdentifierPrefix)com.mechakoush.appstack`, expanded into each Info.plist at build time.
    static var groupID: String? {
        Bundle.main.object(forInfoDictionaryKey: "AppStackAppGroup") as? String
    }

    static var containerURL: URL? {
        guard let groupID, !groupID.isEmpty else { return nil }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID)
    }

    static var snapshotURL: URL? { containerURL?.appendingPathComponent("widget.json") }
    static var iconsURL: URL? { containerURL?.appendingPathComponent("Icons", isDirectory: true) }

    static func loadSnapshot() -> WidgetSnapshot? {
        guard let url = snapshotURL, let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    /// Link a widget icon opens: `appstack://open?collection=<uuid>&app=<uuid>`.
    static func openURL(collection: UUID, app: UUID) -> URL {
        var c = URLComponents()
        c.scheme = urlScheme
        c.host = "open"
        c.queryItems = [
            URLQueryItem(name: "collection", value: collection.uuidString),
            URLQueryItem(name: "app", value: app.uuidString),
        ]
        return c.url!
    }

    static func parseOpenURL(_ url: URL) -> (collection: UUID, app: UUID)? {
        guard url.scheme == urlScheme, url.host == "open",
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
              let c = items.first(where: { $0.name == "collection" })?.value.flatMap(UUID.init(uuidString:)),
              let a = items.first(where: { $0.name == "app" })?.value.flatMap(UUID.init(uuidString:))
        else { return nil }
        return (c, a)
    }

    /// Icon file name derived from everything that affects the rendered icon (bundle identifier, path,
    /// app version, bundle modification date, pixel size). Different inputs give different names, so
    /// an updated app gets a fresh icon and two apps can never share a file. SHA-256, hex, 64 characters.
    static func iconFileName(for parts: [String]) -> String {
        // Length-prefix each part so ["ab", "c"] and ["a", "bc"] differ.
        let key = parts.map { "\($0.utf8.count):\($0)" }.joined()
        let digest = SHA256.hash(data: Data(key.utf8))
        return digest.map { String(format: "%02x", $0) }.joined() + ".png"
    }

    /// Grid geometry for the widget: the area is split into `columns` × `rows` equal cells, and each
    /// icon is a square that fits its cell and is centered in it. Icons are therefore spread evenly
    /// across the whole widget, also when the widget is much wider than it is tall.
    static func gridLayout(in size: CGSize, columns: Int, rows: Int, spacing: CGFloat)
        -> (cell: CGSize, icon: CGFloat) {
        let cell = CGSize(
            width: max(0, (size.width - CGFloat(columns - 1) * spacing) / CGFloat(columns)),
            height: max(0, (size.height - CGFloat(rows - 1) * spacing) / CGFloat(rows)))
        return (cell, min(cell.width, cell.height))
    }

    /// True for names produced by `iconFileName(for:)`.
    static func isIconFileName(_ name: String) -> Bool {
        name.count == 68 && name.hasSuffix(".png")
            && name.dropLast(4).allSatisfy { $0.isHexDigit && !$0.isUppercase }
    }
}

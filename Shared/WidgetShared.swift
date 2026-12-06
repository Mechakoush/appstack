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

    /// How often WidgetKit may rebuild the widget's timeline on its own, as a safety net in case a
    /// reload request from the app was missed. WidgetKit decides the exact time; the app doesn't poll.
    static let fallbackRefreshInterval: TimeInterval = 60 * 60

    static func loadSnapshot() -> WidgetSnapshot? {
        snapshotURL.flatMap(loadSnapshot(from:))
    }

    static func loadSnapshot(from url: URL) -> WidgetSnapshot? {
        guard let data = try? Data(contentsOf: url) else { return nil }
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

    /// Where each icon goes in the widget.
    ///
    /// The widget is a fixed `maxColumns` × `maxRows` grid, filled left to right, top to bottom. The
    /// icon size is the largest square that keeps at least `spacing` between icons and at the edges.
    /// The free space is then shared equally, so the columns spread over the full width and the rows
    /// over the full height: the gaps between icons and at the edges are equal in each direction.
    static func iconLayout(count: Int, in size: CGSize, maxColumns: Int, maxRows: Int, spacing: CGFloat)
        -> (icon: CGFloat, centers: [CGPoint]) {
        guard maxColumns > 0, maxRows > 0 else { return (0, []) }
        let n = min(max(count, 0), maxColumns * maxRows)
        let icon = max(0, min((size.width - CGFloat(maxColumns + 1) * spacing) / CGFloat(maxColumns),
                              (size.height - CGFloat(maxRows + 1) * spacing) / CGFloat(maxRows)))
        let hGap = (size.width - CGFloat(maxColumns) * icon) / CGFloat(maxColumns + 1)
        let vGap = (size.height - CGFloat(maxRows) * icon) / CGFloat(maxRows + 1)
        let centers = (0..<n).map { i in
            CGPoint(x: hGap + icon / 2 + CGFloat(i % maxColumns) * (icon + hGap),
                    y: vGap + icon / 2 + CGFloat(i / maxColumns) * (icon + vGap))
        }
        return (icon, centers)
    }

    /// True for names produced by `iconFileName(for:)`.
    static func isIconFileName(_ name: String) -> Bool {
        name.count == 68 && name.hasSuffix(".png")
            && name.dropLast(4).allSatisfy { $0.isHexDigit && !$0.isUppercase }
    }
}

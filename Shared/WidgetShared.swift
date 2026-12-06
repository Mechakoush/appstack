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

    /// Where each icon goes in the widget.
    ///
    /// The icon size is fixed per widget size: the largest square that fits a full
    /// `maxColumns` × `maxRows` grid with at least `spacing` between icons and at the edges. The `count` icons are
    /// then arranged in as few rows as possible, balanced (5 apps in a 4-column widget give 3 + 2, 10 apps in 3 rows give 4 + 3 + 3),
    /// and the free space is shared equally: the gaps between icons and at the widget's edges are the
    /// same within each direction, and a shorter last row is centered.
    static func iconLayout(count: Int, in size: CGSize, maxColumns: Int, maxRows: Int, spacing: CGFloat)
        -> (icon: CGFloat, centers: [CGPoint]) {
        let n = min(max(count, 0), maxColumns * maxRows)
        guard n > 0, maxColumns > 0, maxRows > 0 else { return (0, []) }
        // `spacing` is kept between icons and at the edges, so gaps never get smaller than it.
        let icon = max(0, min((size.width - CGFloat(maxColumns + 1) * spacing) / CGFloat(maxColumns),
                              (size.height - CGFloat(maxRows + 1) * spacing) / CGFloat(maxRows)))
        let rows = (n + maxColumns - 1) / maxColumns
        let columns = (n + rows - 1) / rows
        let hGap = (size.width - CGFloat(columns) * icon) / CGFloat(columns + 1)
        let vGap = (size.height - CGFloat(rows) * icon) / CGFloat(rows + 1)
        var centers: [CGPoint] = []
        for row in 0..<rows {
            // Spread the apps over the rows as evenly as possible (10 in 3 rows: 4, 3, 3).
            let inRow = n / rows + (row < n % rows ? 1 : 0)
            let rowWidth = CGFloat(inRow) * icon + CGFloat(inRow - 1) * hGap
            let x0 = (size.width - rowWidth) / 2
            let y = vGap + icon / 2 + CGFloat(row) * (icon + vGap)
            for i in 0..<inRow {
                centers.append(CGPoint(x: x0 + icon / 2 + CGFloat(i) * (icon + hGap), y: y))
            }
        }
        return (icon, centers)
    }

    /// True for names produced by `iconFileName(for:)`.
    static func isIconFileName(_ name: String) -> Bool {
        name.count == 68 && name.hasSuffix(".png")
            && name.dropLast(4).allSatisfy { $0.isHexDigit && !$0.isUppercase }
    }
}

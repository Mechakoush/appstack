import AppIntents
import SwiftUI
import WidgetKit

@main
struct AppStackWidgets: WidgetBundle {
    var body: some Widget {
        CollectionWidget()
    }
}

struct CollectionWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: WidgetShared.kind, intent: SelectCollectionIntent.self, provider: CollectionProvider()) { entry in
            CollectionWidgetView(entry: entry)
        }
        .configurationDisplayName("AppStack")
        .description("Open apps from one of your AppStack collections.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge])
    }
}

// MARK: Configuration

struct CollectionEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Collection"
    static var defaultQuery = CollectionQuery()

    var id: UUID
    var name: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

struct CollectionQuery: EntityQuery {
    private func all() -> [CollectionEntity] {
        (WidgetShared.loadSnapshot()?.collections ?? []).map { CollectionEntity(id: $0.id, name: $0.name) }
    }

    func entities(for identifiers: [UUID]) async throws -> [CollectionEntity] {
        all().filter { identifiers.contains($0.id) }
    }

    func suggestedEntities() async throws -> [CollectionEntity] { all() }

    func defaultResult() async -> CollectionEntity? { all().first }
}

struct SelectCollectionIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Collection"
    static var description = IntentDescription("Choose which AppStack collection this widget shows.")

    @Parameter(title: "Collection")
    var collection: CollectionEntity?
}

// MARK: Timeline

struct CollectionEntry: TimelineEntry {
    let date: Date
    let collection: WidgetSnapshot.Collection?
}

struct CollectionProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> CollectionEntry {
        CollectionEntry(date: .now, collection: nil)
    }

    func snapshot(for configuration: SelectCollectionIntent, in context: Context) async -> CollectionEntry {
        entry(for: configuration)
    }

    func timeline(for configuration: SelectCollectionIntent, in context: Context) async -> Timeline<CollectionEntry> {
        // No polling: the app reloads the timeline whenever collections change.
        Timeline(entries: [entry(for: configuration)], policy: .never)
    }

    private func entry(for configuration: SelectCollectionIntent) -> CollectionEntry {
        let collections = WidgetShared.loadSnapshot()?.collections ?? []
        let selected = collections.first { $0.id == configuration.collection?.id } ?? collections.first
        return CollectionEntry(date: .now, collection: selected)
    }
}

// MARK: View

struct CollectionWidgetView: View {
    let entry: CollectionEntry
    @Environment(\.widgetFamily) private var family

    private var grid: (columns: Int, rows: Int) {
        switch family {
        case .systemSmall: (2, 2)
        case .systemMedium: (4, 2)
        case .systemLarge: (4, 4)
        case .systemExtraLarge: (8, 4)
        default: (4, 2)
        }
    }

    var body: some View {
        Group {
            if let collection = entry.collection, !collection.apps.isEmpty {
                IconGrid(collection: collection, columns: grid.columns, rows: grid.rows)
            } else {
                // Icon-only empty state; set up collections in AppStack itself.
                Image(systemName: "square.grid.2x2")
                    .font(.system(size: 28, weight: .light))
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("Empty AppStack collection")
            }
        }
        .containerBackground(.background, for: .widget)
    }
}

private struct IconGrid: View {
    let collection: WidgetSnapshot.Collection
    let columns: Int
    let rows: Int
    private let spacing: CGFloat = 8

    var body: some View {
        let apps = Array(collection.apps.prefix(columns * rows))
        let usedRows = (apps.count + columns - 1) / columns
        GeometryReader { geo in
            let layout = WidgetShared.gridLayout(in: geo.size, columns: columns, rows: rows, spacing: spacing)
            VStack(alignment: .leading, spacing: spacing) {
                ForEach(0..<usedRows, id: \.self) { row in
                    HStack(spacing: spacing) {
                        ForEach(apps[(row * columns)..<min((row + 1) * columns, apps.count)]) { app in
                            Link(destination: WidgetShared.openURL(collection: collection.id, app: app.id)) {
                                icon(app).frame(width: layout.icon, height: layout.icon)
                            }
                            .frame(width: layout.cell.width, height: layout.cell.height)
                            .accessibilityLabel(app.name)
                        }
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
        }
    }

    @ViewBuilder
    private func icon(_ app: WidgetSnapshot.App) -> some View {
        if let url = WidgetShared.iconsURL?.appendingPathComponent(app.icon),
           let image = NSImage(contentsOf: url) {
            Image(nsImage: image)
                .resizable()
                .interpolation(.high)
                .widgetAccentedRenderingMode(.fullColor)
        } else {
            Image(systemName: "app.dashed")
                .resizable()
                .foregroundStyle(.secondary)
        }
    }
}

import SwiftUI
import UniformTypeIdentifiers

/// The AppStack window: manage the collections that widgets show.
struct SettingsView: View {
    let model: AppModel
    @State private var selection: UUID?

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                List(selection: $selection) {
                    ForEach(model.collections) { c in
                        Text(c.displayName).tag(c.id)
                    }
                }
                .listStyle(.sidebar)
                HStack(spacing: 4) {
                    Button { selection = model.newCollection() } label: { Image(systemName: "plus") }
                        .help("New Collection")
                        .accessibilityLabel("New Collection")
                    Button {
                        if let selection { model.confirmDelete(selection) }
                    } label: { Image(systemName: "minus") }
                        .disabled(selection == nil)
                        .help("Delete Collection")
                        .accessibilityLabel("Delete Collection")
                    Spacer()
                }
                .buttonStyle(.borderless)
                .padding(8)
            }
            .frame(width: 180)
            Divider()
            if let id = selection, model.collection(id) != nil {
                CollectionDetail(model: model, id: id)
            } else {
                ContentUnavailableView(
                    "No Collection Selected", systemImage: "square.grid.2x2",
                    description: Text("Create a collection, add apps, then add the AppStack widget to your desktop."))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(minWidth: 620, minHeight: 440)
        .onAppear { if selection == nil { selection = model.collections.first?.id } }
        .onChange(of: model.collections.map(\.id)) { _, ids in
            // After the selected collection is deleted, select another instead of showing nothing.
            if let selection, ids.contains(selection) { return }
            selection = ids.first
        }
    }
}

private struct CollectionDetail: View {
    let model: AppModel
    let id: UUID
    @State private var isDropTarget = false

    var body: some View {
        let c = model.collection(id) ?? AppCollection(name: "")
        // A List, not a Form: on macOS only List supports drag-to-reorder (onMove) and
        // dropping files at a position (onInsert).
        List {
            Section {
                LabeledContent("Name") {
                    TextField("Name", text: model.nameBinding(id))
                        .labelsHidden()
                        .multilineTextAlignment(.trailing)
                }
            } footer: {
                Text("Choose this name in the widget: right-click the widget › Edit “AppStack”.")
            }
            Section {
                if c.apps.isEmpty {
                    Text("Drag applications here from Finder, or click Add Applications.")
                        .foregroundStyle(.secondary)
                }
                ForEach(c.apps) { app in
                    AppRow(app: app) { model.removeApp(app.id, from: id) }
                }
                .onMove { model.moveApps(in: id, from: $0, to: $1) }
                .onInsert(of: [.fileURL]) { index, providers in add(providers, at: index) }
                Button("Add Applications…") { model.chooseApps(for: id) }
            } header: {
                Text("Applications")
            } footer: {
                Text("Drag to reorder. Small widgets show the first 4 apps, medium 8, large 16, extra large 32.")
            }
            Section {
                Text("Right-click the desktop › Edit Widgets…, search for AppStack and drag it onto the desktop.")
                    .foregroundStyle(.secondary)
            } header: {
                Text("Adding the Widget")
            }
        }
        .listStyle(.inset)
        .overlay {
            if isDropTarget {
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(Color.accentColor, lineWidth: 3)
                    .padding(4)
                    .allowsHitTesting(false)
            }
        }
        .onDrop(of: [.fileURL], isTargeted: $isDropTarget) { providers in
            add(providers, at: nil)
            return true
        }
    }

    /// Adds dropped application files at `index` (nil: at the end); beeps if none were valid.
    private func add(_ providers: [NSItemProvider], at index: Int?) {
        Task { @MainActor in
            var urls: [URL] = []
            for provider in providers {
                if let url = await provider.loadFileURL() { urls.append(url) }
            }
            if model.addApps(urls, to: id, at: index) == 0 { NSSound.beep() }
        }
    }
}

private struct AppRow: View {
    let app: AppReference
    let remove: () -> Void

    var body: some View {
        let missing = AppLauncher.resolve(app) == nil
        HStack {
            Image(nsImage: IconCache.shared.icon(for: app))
                .resizable().frame(width: 20, height: 20)
                .opacity(missing ? 0.45 : 1)
            Text(app.displayName)
            if missing {
                Text("Not Found").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button(role: .destructive, action: remove) { Image(systemName: "minus.circle") }
                .buttonStyle(.borderless)
                .help("Remove from Collection")
                .accessibilityLabel("Remove \(app.displayName)")
        }
    }
}

extension NSItemProvider {
    func loadFileURL() async -> URL? {
        await withCheckedContinuation { continuation in
            _ = loadObject(ofClass: URL.self) { url, _ in
                continuation.resume(returning: url)
            }
        }
    }
}

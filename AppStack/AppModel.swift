import AppKit
import Observation
import SwiftUI
import WidgetKit

/// Owns collections and persistence, opens apps for the widget, and shows the AppStack window.
@MainActor
@Observable
final class AppModel {
    private(set) var collections: [AppCollection] = []

    @ObservationIgnored private let store: CollectionStore
    @ObservationIgnored private var saveTask: Task<Void, Never>?
    @ObservationIgnored private var window: NSWindow?
    @ObservationIgnored private var isStarted = false
    /// Set when the saved collections file exists but could not be read or backed up.
    /// While set, nothing is written to disk or to the widget, so the original file survives.
    @ObservationIgnored private(set) var isPersistenceBlocked = false
    /// Unit tests: no modal alerts and no writes to the real widget container.
    @ObservationIgnored private let headless: Bool
    /// Widget link received before collections were loaded.
    @ObservationIgnored private var pendingURL: (url: URL, completion: @MainActor () -> Void)?
    /// True while `collections` differ from the saved file. Quitting writes only then, so a widget
    /// click (which starts and quits AppStack) doesn't rewrite the file and republish every time.
    @ObservationIgnored private(set) var hasUnsavedChanges = false
    /// A failed save is reported once per session, so the user knows changes aren't being kept.
    @ObservationIgnored private var hasReportedSaveFailure = false

    init(store: CollectionStore = CollectionStore(), headless: Bool = false) {
        self.store = store
        self.headless = headless
    }

    var isWindowVisible: Bool { window?.isVisible == true }

    // MARK: Lifecycle

    /// - Parameter reloadWidgets: also ask WidgetKit to reload when the widget data is unchanged. Used
    ///   when the user opens AppStack, so a widget that missed an earlier reload catches up.
    func start(reloadWidgets: Bool = false) {
        isStarted = true
        switch store.load() {
        case .empty:
            collections = [AppCollection(name: "Collection 1")]
            saveNow()
        case .loaded(let loaded):
            collections = loaded
        case .recovered(let backup):
            collections = [AppCollection(name: "Collection 1")]
            hasUnsavedChanges = true   // write a fresh, readable file next to the backup
            if !headless { DispatchQueue.main.async { self.showRecoveryAlert(backup: backup) } }
        case .unavailable(let reason):
            collections = []
            isPersistenceBlocked = true
            if !headless { DispatchQueue.main.async { self.showUnavailableAlert(reason: reason) } }
        }
        // A widget click that started AppStack is handled first, so publishing (which reads every
        // app's Info.plist and may draw icons) doesn't delay opening the app.
        if let pending = pendingURL {
            pendingURL = nil
            handleURL(pending.url, completion: pending.completion)
        }
        publishWidget(force: reloadWidgets)
    }

    func stop() {
        saveTask?.cancel()
        if isStarted, hasUnsavedChanges { saveNow() }
    }

    /// Before quitting: saves changes still waiting for the 400 ms debounce and publishes them.
    /// If that requested a widget reload, waits (at most 1 s) for a round trip to WidgetKit so the
    /// request isn't lost when the process exits, then calls `done`. Returns false if there was
    /// nothing to wait for (`done` is not called then).
    func prepareForTermination(_ done: @escaping @MainActor () -> Void) -> Bool {
        saveTask?.cancel()
        guard isStarted, hasUnsavedChanges, saveNow().requestedReload else { return false }
        let once = RunOnce(done)
        Task { @MainActor in
            _ = try? await WidgetCenter.shared.currentConfigurations()
            once.run()
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1))
            once.run()
        }
        return true
    }

    /// Menu command: saves pending changes and asks WidgetKit to reload every AppStack widget, even if
    /// the widget data didn't change. WidgetKit decides when the widgets actually redraw.
    func refreshWidgets() {
        saveTask?.cancel()
        if hasUnsavedChanges { saveNow() }
        publishWidget(force: true)
    }

    // MARK: Collections

    func collection(_ id: UUID) -> AppCollection? {
        collections.first { $0.id == id }
    }

    func update(_ id: UUID, _ change: (inout AppCollection) -> Void) {
        guard let i = collections.firstIndex(where: { $0.id == id }) else { return }
        var c = collections[i]
        change(&c)
        c.normalize()
        guard c != collections[i] else { return }
        collections[i] = c
        scheduleSave()
    }

    func nameBinding(_ id: UUID) -> Binding<String> {
        Binding(
            get: { self.collection(id)?.name ?? "" },
            set: { newValue in self.update(id) { $0.name = newValue } })
    }

    @discardableResult
    func newCollection() -> UUID {
        let names = Set(collections.map(\.name))
        var n = collections.count + 1
        while names.contains("Collection \(n)") { n += 1 }
        let c = AppCollection(name: "Collection \(n)")
        collections.append(c)
        scheduleSave()
        return c.id
    }

    func deleteCollection(_ id: UUID) {
        collections.removeAll { $0.id == id }
        scheduleSave()
    }

    func confirmDelete(_ id: UUID) {
        guard let c = collection(id) else { return }
        let alert = NSAlert()
        alert.messageText = "Delete “\(c.displayName)”?"
        alert.informativeText = "Widgets showing it will show another collection. The applications themselves are not affected."
        alert.addButton(withTitle: "Delete")
        alert.addButton(withTitle: "Cancel")
        alert.buttons.first?.hasDestructiveAction = true
        if let window {
            alert.beginSheetModal(for: window) { response in
                if response == .alertFirstButtonReturn { self.deleteCollection(id) }
            }
        } else if alert.runModal() == .alertFirstButtonReturn {
            deleteCollection(id)
        }
    }

    // MARK: Apps

    /// Adds application bundles; non-app URLs and duplicates within the collection are ignored.
    /// Returns the number added.
    @discardableResult
    func addApps(_ urls: [URL], to id: UUID, at index: Int? = nil) -> Int {
        var added = 0
        update(id) { c in
            var i = index ?? c.apps.count
            for url in urls {
                guard let ref = AppLauncher.reference(for: url) else { continue }
                if c.insert(ref, at: i) { i += 1; added += 1 }
            }
        }
        return added
    }

    func chooseApps(for id: UUID) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.prompt = "Add"
        if let window {
            panel.beginSheetModal(for: window) { response in
                if response == .OK { self.addApps(panel.urls, to: id) }
            }
        } else if panel.runModal() == .OK {
            addApps(panel.urls, to: id)
        }
    }

    func removeApp(_ appID: UUID, from id: UUID) {
        update(id) { $0.remove(appID: appID) }
    }

    /// Reorders apps within a collection (List `onMove` semantics).
    func moveApps(in id: UUID, from offsets: IndexSet, to destination: Int) {
        update(id) { $0.apps.move(fromOffsets: offsets, toOffset: destination) }
    }

    // MARK: Opening apps from the widget

    /// Handles `appstack://open?...` links from the widget. Only apps already in a collection can be opened.
    /// Calls `completion` once the app was opened or the user dismissed an error.
    func handleURL(_ url: URL, completion: @escaping @MainActor () -> Void = {}) {
        guard isStarted else { pendingURL = (url, completion); return }
        guard let target = WidgetShared.parseOpenURL(url),
              let app = collection(target.collection)?.apps.first(where: { $0.id == target.app })
        else { completion(); return }
        launch(app, in: target.collection, completion: completion)
    }

    func launch(_ app: AppReference, in id: UUID, completion: @escaping @MainActor () -> Void = {}) {
        if let resolved = AppLauncher.resolve(app), resolved != app.url {
            // The app moved; remember its new location.
            update(id) { c in
                if let i = c.apps.firstIndex(where: { $0.id == app.id }) { c.apps[i].url = resolved }
            }
        }
        AppLauncher.open(app) { [weak self] ok in
            if !ok { self?.handleMissing(app, in: id) }
            completion()
        }
    }

    private func handleMissing(_ app: AppReference, in id: UUID) {
        let alert = NSAlert()
        alert.messageText = "“\(app.displayName)” can’t be found."
        alert.informativeText = "It may have been moved or deleted. You can remove it from this collection."
        alert.addButton(withTitle: "Remove from Collection")
        alert.addButton(withTitle: "Cancel")
        NSApp.activate()
        if alert.runModal() == .alertFirstButtonReturn {
            removeApp(app.id, from: id)
            saveNow()
        }
    }

    // MARK: Persistence

    private func scheduleSave() {
        hasUnsavedChanges = true
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    @discardableResult
    private func saveNow() -> WidgetPublisher.Outcome {
        guard !isPersistenceBlocked else { return .unchanged }
        do {
            try store.save(collections)
            hasUnsavedChanges = false
        } catch {
            // Changes stay marked unsaved, so the next edit or quit tries again.
            NSLog("AppStack: failed to save collections: \(error.localizedDescription)")
            if !headless, !hasReportedSaveFailure, isWindowVisible {
                hasReportedSaveFailure = true
                let reason = error.localizedDescription
                DispatchQueue.main.async { self.showSaveFailedAlert(reason: reason) }
            }
        }
        return publishWidget()
    }

    private func showSaveFailedAlert(reason: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "AppStack can’t save your collections."
        alert.informativeText = "Your latest changes aren’t saved yet. AppStack will try again with your next change. Check that there is free disk space and that you can write to \(store.directory.path).\n\n\(reason)"
        alert.addButton(withTitle: "OK")
        if let window { alert.beginSheetModal(for: window) } else { alert.runModal() }
    }

    @discardableResult
    private func publishWidget(force: Bool = false) -> WidgetPublisher.Outcome {
        guard !headless, !isPersistenceBlocked else { return .unchanged }
        return WidgetPublisher.publish(collections, force: force)
    }

    private func showRecoveryAlert(backup: URL) {
        let alert = NSAlert()
        alert.messageText = "AppStack couldn’t read its saved collections."
        alert.informativeText = "The original file was kept as “\(backup.lastPathComponent)” in \(backup.deletingLastPathComponent().path). A new collection was created."
        alert.addButton(withTitle: "Show in Finder")
        alert.addButton(withTitle: "OK")
        NSApp.activate()
        if alert.runModal() == .alertFirstButtonReturn {
            NSWorkspace.shared.activateFileViewerSelecting([backup])
        }
    }

    private func showUnavailableAlert(reason: String) {
        let alert = NSAlert()
        alert.alertStyle = .critical
        alert.messageText = "AppStack can’t read its saved collections."
        alert.informativeText = "The file was left untouched, and AppStack won’t save any changes until it can read it. Check the permissions of \(store.fileURL.path), then quit and reopen AppStack.\n\n\(reason)"
        alert.addButton(withTitle: "Show in Finder")
        alert.addButton(withTitle: "OK")
        NSApp.activate()
        if alert.runModal() == .alertFirstButtonReturn {
            NSWorkspace.shared.activateFileViewerSelecting([store.fileURL])
        }
    }

    // MARK: Window

    /// Shows the AppStack window. The app appears in the Dock only while this window is open.
    func showWindow() {
        if window == nil {
            let host = NSHostingController(rootView: SettingsView(model: self))
            let window = NSWindow(contentViewController: host)
            window.title = "AppStack"
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.isReleasedWhenClosed = false
            window.setContentSize(NSSize(width: 640, height: 460))
            window.center()
            window.setFrameAutosaveName("AppStackWindow")
            self.window = window
        }
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }
}

/// Runs an action at most once, whichever caller comes first.
@MainActor
final class RunOnce {
    private var action: (@MainActor () -> Void)?
    init(_ action: @escaping @MainActor () -> Void) { self.action = action }
    func run() {
        let action = self.action
        self.action = nil
        action?()
    }
}

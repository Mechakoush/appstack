import Foundation
import Testing
@testable import AppStack

private func ref(_ id: String, path: String? = nil) -> AppReference {
    AppReference(bundleIdentifier: id, url: URL(fileURLWithPath: path ?? "/Applications/\(id).app"))
}

private func tempDir() throws -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("AppStackTests-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

/// Creates a minimal application bundle on disk.
private func makeFakeApp(in dir: URL, name: String, bundleID: String, version: String = "1.0") throws -> URL {
    let app = dir.appendingPathComponent("\(name).app")
    let contents = app.appendingPathComponent("Contents")
    try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
    let plist: [String: Any] = ["CFBundleIdentifier": bundleID, "CFBundleName": name, "CFBundlePackageType": "APPL",
                                "CFBundleShortVersionString": version, "CFBundleVersion": version]
    let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
    try data.write(to: contents.appendingPathComponent("Info.plist"))
    return app
}

struct CollectionModelTests {
    @Test func insertRejectsDuplicatesWithinCollection() {
        var c = AppCollection(name: "A")
        let inserted1 = c.insert(ref("com.apple.Safari"))
        #expect(inserted1)
        let inserted2 = c.insert(ref("com.apple.Safari"))
        #expect(!inserted2)
        #expect(c.apps.count == 1)
    }

    @Test func sameAppAllowedAcrossCollections() {
        var a = AppCollection(name: "A"), b = AppCollection(name: "B")
        let inserted3 = a.insert(ref("com.apple.Notes"))
        #expect(inserted3)
        let inserted4 = b.insert(ref("com.apple.Notes"))
        #expect(inserted4)
    }

    @Test func duplicateDetectedByPathWithoutBundleID() {
        var c = AppCollection(name: "A")
        c.insert(AppReference(bundleIdentifier: nil, url: URL(fileURLWithPath: "/Applications/X.app")))
        let inserted5 = c.insert(AppReference(bundleIdentifier: nil, url: URL(fileURLWithPath: "/Applications/X.app")))
        #expect(!inserted5)
    }

    @Test func removeKeepsOthers() {
        var c = AppCollection(name: "A", apps: ["a", "b"].map { ref($0) })
        let removed = c.remove(appID: c.apps[0].id)
        #expect(removed?.bundleIdentifier == "a")
        #expect(c.apps.map(\.bundleIdentifier) == ["b"])
    }

    @Test func normalizeRemovesDuplicates() {
        var c = AppCollection(name: "A", apps: [ref("com.a"), ref("com.b"), ref("com.a")])
        c.normalize()
        #expect(c.apps.map(\.bundleIdentifier) == ["com.a", "com.b"])
    }
}

struct StoreTests {
    @Test func firstLaunchIsEmpty() throws {
        #expect(CollectionStore(directory: try tempDir()).load() == .empty)
    }

    @Test func roundTripPreservesEverything() throws {
        let store = CollectionStore(directory: try tempDir())
        let collections = [
            AppCollection(name: "Work", apps: [ref("com.a"), ref("com.b")]),
            AppCollection(name: "Play"),
            AppCollection(name: "Tools", apps: [ref("com.c")]),
        ]
        try store.save(collections)
        #expect(store.load() == .loaded(collections))
    }

    @Test func corruptFileIsMovedAsideNotOverwritten() throws {
        let dir = try tempDir()
        let store = CollectionStore(directory: dir)
        let garbage = Data("{ not json".utf8)
        try garbage.write(to: store.fileURL)
        guard case .recovered(let backup) = store.load() else {
            Issue.record("expected recovery"); return
        }
        #expect(try Data(contentsOf: backup) == garbage)
        #expect(!FileManager.default.fileExists(atPath: store.fileURL.path))
        // Saving afterwards does not touch the backup.
        try store.save([AppCollection(name: "New")])
        #expect(try Data(contentsOf: backup) == garbage)
    }

    @Test func newerSchemaIsPreserved() throws {
        let dir = try tempDir()
        let store = CollectionStore(directory: dir)
        let data = try JSONEncoder().encode(StoreFile(schemaVersion: 99, collections: []))
        try data.write(to: store.fileURL)
        guard case .recovered(let backup) = store.load() else {
            Issue.record("expected recovery"); return
        }
        #expect(try Data(contentsOf: backup) == data)
    }

    @Test func loadsFilesFromPanelVersion() throws {
        // Written by v0.1/v0.2 (desktop panel fields); apps and names must survive.
        let id = UUID(), appID = UUID()
        let json = """
        {"schemaVersion":1,"collections":[{"id":"\(id.uuidString)","name":"Old","layout":"grid",
        "apps":[{"id":"\(appID.uuidString)","bundleIdentifier":"com.apple.Safari","url":"file:///Applications/Safari.app"}],
        "columns":4,"iconSize":36,"gap":7,"material":"glass","tintOpacity":0.15,"locked":false,
        "showsOnDesktop":false,"placement":{"x":0.5,"y":0.5}}]}
        """
        let store = CollectionStore(directory: try tempDir())
        try Data(json.utf8).write(to: store.fileURL)
        guard case .loaded(let collections) = store.load() else {
            Issue.record("expected load"); return
        }
        #expect(collections.first?.id == id)
        #expect(collections.first?.name == "Old")
        #expect(collections.first?.apps.first?.id == appID)
        #expect(collections.first?.apps.first?.bundleIdentifier == "com.apple.Safari")
    }

    /// Regression: when an unreadable file could not be moved aside, `load()` used to return `.empty`,
    /// and the app then saved a fresh collection over the user's only copy.
    @Test(.enabled(if: getuid() != 0, "root ignores directory permissions"))
    func unreadableFileThatCannotBeBackedUpIsLeftIntact() throws {
        let dir = try tempDir()
        let store = CollectionStore(directory: dir)
        let garbage = Data("{ not json".utf8)
        try garbage.write(to: store.fileURL)
        try lockDirectory(dir)            // renaming inside a read-only folder fails
        defer { unlockDirectory(dir) }

        guard case .unavailable = store.load() else {
            Issue.record("expected .unavailable"); return
        }
        #expect(try Data(contentsOf: store.fileURL) == garbage)
        #expect(try FileManager.default.contentsOfDirectory(atPath: dir.path) == ["collections.json"])
    }

    @Test(.enabled(if: getuid() != 0, "root ignores directory permissions"))
    func newerFileThatCannotBeBackedUpIsLeftIntact() throws {
        let dir = try tempDir()
        let store = CollectionStore(directory: dir)
        let data = try JSONEncoder().encode(StoreFile(schemaVersion: 99, collections: []))
        try data.write(to: store.fileURL)
        try lockDirectory(dir)
        defer { unlockDirectory(dir) }
        guard case .unavailable = store.load() else {
            Issue.record("expected .unavailable"); return
        }
        #expect(try Data(contentsOf: store.fileURL) == data)
    }

    @Test func fileIsVersioned() throws {
        let store = CollectionStore(directory: try tempDir())
        try store.save([])
        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: store.fileURL)) as? [String: Any]
        #expect(json?["schemaVersion"] as? Int == StoreFile.currentVersion)
    }
}

struct AppValidationTests {
    @Test func acceptsAppBundle() throws {
        let app = try makeFakeApp(in: try tempDir(), name: "Fake", bundleID: "com.example.fake")
        let reference = AppLauncher.reference(for: app)
        #expect(reference?.bundleIdentifier == "com.example.fake")
        #expect(reference?.displayName == "Fake")
    }

    @Test func rejectsNonApps() throws {
        let dir = try tempDir()
        let file = dir.appendingPathComponent("notes.txt")
        try Data("x".utf8).write(to: file)
        #expect(AppLauncher.reference(for: file) == nil)
        #expect(AppLauncher.reference(for: dir) == nil)
        // A plain file merely named .app is not a bundle.
        let fakeFile = dir.appendingPathComponent("Fake.app")
        try Data("x".utf8).write(to: fakeFile)
        #expect(AppLauncher.reference(for: fakeFile) == nil)
        #expect(AppLauncher.reference(for: URL(string: "https://example.com/App.app")!) == nil)
    }

    @Test func validationDoesNotModifyOriginal() throws {
        let app = try makeFakeApp(in: try tempDir(), name: "Fake", bundleID: "com.example.fake")
        let before = try FileManager.default.attributesOfItem(atPath: app.path)[.modificationDate] as? Date
        _ = AppLauncher.reference(for: app)
        let after = try FileManager.default.attributesOfItem(atPath: app.path)[.modificationDate] as? Date
        #expect(before == after)
    }

    @Test func missingAppResolvesByBundleIDOrNil() {
        let gone = AppReference(bundleIdentifier: "com.example.does-not-exist-\(UUID())",
                                url: URL(fileURLWithPath: "/Applications/Nope-\(UUID()).app"))
        #expect(AppLauncher.resolve(gone) == nil)
        let finder = AppReference(bundleIdentifier: "com.apple.finder",
                                  url: URL(fileURLWithPath: "/Applications/Moved-\(UUID()).app"))
        #expect(AppLauncher.resolve(finder) != nil)
    }
}

private func lockDirectory(_ dir: URL) throws {
    try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: dir.path)
}

private func unlockDirectory(_ dir: URL) {
    try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: dir.path)
}

@MainActor
struct AppModelTests {
    /// Regression for the data-loss bug: the model must never save over a file it could not read.
    @Test(.enabled(if: getuid() != 0, "root ignores directory permissions"))
    func modelDoesNotOverwriteUnreadableFile() throws {
        let dir = try tempDir()
        let store = CollectionStore(directory: dir)
        let garbage = Data("{ not json".utf8)
        try garbage.write(to: store.fileURL)
        try lockDirectory(dir)
        let model = AppModel(store: store, headless: true)
        model.start()
        #expect(model.isPersistenceBlocked)
        model.newCollection()             // user edits in this state...
        model.stop()                      // ...and quits, which saves
        // Even once the folder is writable again, the original bytes are still there.
        unlockDirectory(dir)
        #expect(try Data(contentsOf: store.fileURL) == garbage)
    }

    @Test func modelRecoversCorruptFileAndKeepsBackup() throws {
        let dir = try tempDir()
        let store = CollectionStore(directory: dir)
        let garbage = Data("{ not json".utf8)
        try garbage.write(to: store.fileURL)
        let model = AppModel(store: store, headless: true)
        model.start()
        #expect(!model.isPersistenceBlocked)
        model.stop()
        let backups = try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasPrefix("collections.corrupt-") }
        #expect(backups.count == 1)
        #expect(try Data(contentsOf: dir.appendingPathComponent(backups[0])) == garbage)
        #expect(store.load() != .empty)   // a fresh, readable file was saved alongside
    }

    @Test func addAppsRejectsInvalidAndDuplicates() throws {
        let model = AppModel(store: CollectionStore(directory: try tempDir()), headless: true)
        let a = model.newCollection(), b = model.newCollection()
        let dir = try tempDir()
        let x = try makeFakeApp(in: dir, name: "X", bundleID: "com.example.x")
        let y = try makeFakeApp(in: dir, name: "Y", bundleID: "com.example.y")
        #expect(model.addApps([x, y, dir.appendingPathComponent("missing.txt")], to: a) == 2)
        #expect(model.addApps([x], to: a) == 0)
        #expect(model.addApps([x], to: b) == 1)   // same app allowed in another collection
    }

    @Test func reorderAndRemove() throws {
        let model = AppModel(store: CollectionStore(directory: try tempDir()), headless: true)
        let a = model.newCollection()
        let dir = try tempDir()
        let apps = try ["X", "Y", "Z"].map { try makeFakeApp(in: dir, name: $0, bundleID: "com.example.\($0)") }
        model.addApps(apps, to: a)
        model.moveApps(in: a, from: IndexSet(integer: 0), to: 3)   // X to the end
        #expect(model.collection(a)?.apps.map(\.displayName) == ["Y", "Z", "X"])
        let z = try #require(model.collection(a)?.apps[1].id)
        model.removeApp(z, from: a)
        #expect(model.collection(a)?.apps.map(\.displayName) == ["Y", "X"])
    }

    @Test func deleteCollectionLeavesOthers() throws {
        let model = AppModel(store: CollectionStore(directory: try tempDir()), headless: true)
        let a = model.newCollection(), b = model.newCollection(), c = model.newCollection()
        model.deleteCollection(b)
        #expect(model.collections.map(\.id) == [a, c])
        #expect(Set(model.collections.map(\.name)).count == 2)
    }
}

struct WidgetSharedTests {
    @Test func openURLRoundTrip() throws {
        let c = UUID(), a = UUID()
        let url = WidgetShared.openURL(collection: c, app: a)
        #expect(url.scheme == "appstack")
        let parsed = try #require(WidgetShared.parseOpenURL(url))
        #expect(parsed.collection == c)
        #expect(parsed.app == a)
    }

    @Test func rejectsForeignOrMalformedURLs() {
        #expect(WidgetShared.parseOpenURL(URL(string: "https://example.com/open?collection=x")!) == nil)
        #expect(WidgetShared.parseOpenURL(URL(string: "appstack://open?collection=nope&app=nope")!) == nil)
        #expect(WidgetShared.parseOpenURL(URL(string: "appstack://delete?collection=\(UUID())&app=\(UUID())")!) == nil)
    }

    @Test func iconFileNamesAreSafeAndCollisionFree() {
        let a = WidgetShared.iconFileName(for: ["com.example.a-b", "/Applications/A.app"])
        let b = WidgetShared.iconFileName(for: ["com.example.a_b", "/Applications/A.app"])
        #expect(a != b)   // the old sanitizing scheme mapped both to the same file
        // Part boundaries matter.
        #expect(WidgetShared.iconFileName(for: ["ab", "c"]) != WidgetShared.iconFileName(for: ["a", "bc"]))
        #expect(WidgetShared.iconFileName(for: ["x"]) == WidgetShared.iconFileName(for: ["x"]))
        for name in [a, b, WidgetShared.iconFileName(for: ["", "/Applications/My App.app", "ü/../"])] {
            #expect(WidgetShared.isIconFileName(name))
            #expect(!name.contains("/") && !name.contains(" "))
        }
        #expect(!WidgetShared.isIconFileName("com.apple.Safari.png"))
    }

    /// Regression: in wide widgets the icons were sized by height and packed to the left.
    @Test func iconsAreSpreadEvenlyForEveryCount() {
        let spacing: CGFloat = 8
        for (size, columns, rows) in [(CGSize(width: 150, height: 150), 2, 2),   // small
                                      (CGSize(width: 330, height: 150), 4, 2),   // medium
                                      (CGSize(width: 330, height: 330), 4, 4),   // large
                                      (CGSize(width: 700, height: 330), 8, 4)] { // extra large
            for count in 1...(columns * rows) {
                let layout = WidgetShared.iconLayout(count: count, in: size, maxColumns: columns,
                                                     maxRows: rows, spacing: spacing)
                #expect(layout.centers.count == count)
                #expect(layout.icon > 0)
                let half = layout.icon / 2
                // Every icon is fully inside the widget.
                for c in layout.centers {
                    #expect(c.x - half >= -0.001 && c.x + half <= size.width + 0.001)
                    #expect(c.y - half >= -0.001 && c.y + half <= size.height + 0.001)
                }
                // Rows are horizontally centered with equal gaps, and the rows are centered vertically.
                let rowsByY = Dictionary(grouping: layout.centers, by: { ($0.y * 1000).rounded() })
                let ys = rowsByY.keys.sorted()
                for y in ys {
                    let xs = rowsByY[y]!.map(\.x).sorted()
                    #expect(abs((xs.first! - half) - (size.width - xs.last! - half)) < 0.001)
                    for (a, b) in zip(xs, xs.dropFirst()) {
                        #expect(b - a >= layout.icon + spacing - 0.001)
                        #expect(abs((b - a) - (xs[1] - xs[0])) < 0.001)
                    }
                }
                let top = ys.first! / 1000 - half, bottom = size.height - (ys.last! / 1000 + half)
                #expect(abs(top - bottom) < 0.01)
                // Balanced rows: no row differs from another by more than one icon.
                let counts = rowsByY.values.map(\.count)
                #expect(counts.max()! - counts.min()! <= 1)
            }
        }
        #expect(WidgetShared.iconLayout(count: 0, in: CGSize(width: 100, height: 100),
                                        maxColumns: 2, maxRows: 2, spacing: 8).centers.isEmpty)
    }

    @Test func snapshotRoundTrip() throws {
        let snap = WidgetSnapshot(collections: [
            .init(id: UUID(), name: "Work", apps: [.init(id: UUID(), name: "Safari", icon: "com.apple.Safari.png")]),
        ])
        let data = try JSONEncoder().encode(snap)
        #expect(try JSONDecoder().decode(WidgetSnapshot.self, from: data) == snap)
    }
}

@MainActor
struct WidgetIconTests {
    @Test func iconNameChangesWhenAppIsUpdated() throws {
        let dir = try tempDir()
        let url = try makeFakeApp(in: dir, name: "X", bundleID: "com.example.x", version: "1.0")
        let app = try #require(AppLauncher.reference(for: url))
        let before = WidgetPublisher.iconFileName(for: app, at: url)
        #expect(WidgetPublisher.iconFileName(for: app, at: url) == before)   // stable while unchanged
        _ = try makeFakeApp(in: dir, name: "X", bundleID: "com.example.x", version: "2.0")
        #expect(WidgetPublisher.iconFileName(for: app, at: url) != before)
    }

    @Test func sameBundleIDAtDifferentPathsGetsDifferentIcons() throws {
        let one = try makeFakeApp(in: try tempDir(), name: "X", bundleID: "com.example.x")
        let two = try makeFakeApp(in: try tempDir(), name: "X", bundleID: "com.example.x")
        let app = try #require(AppLauncher.reference(for: one))
        #expect(WidgetPublisher.iconFileName(for: app, at: one) != WidgetPublisher.iconFileName(for: app, at: two))
    }

    @Test func orphanIconsAreRemoved() throws {
        let dir = try tempDir()
        let keep = WidgetShared.iconFileName(for: ["keep"])
        let files = [keep, WidgetShared.iconFileName(for: ["old"]), "com.apple.Safari.png", ".tmp-write"]
        for f in files { try Data("x".utf8).write(to: dir.appendingPathComponent(f)) }
        WidgetPublisher.removeOrphanIcons(in: dir, keeping: [keep])
        #expect(try FileManager.default.contentsOfDirectory(atPath: dir.path) == [keep])
    }
}

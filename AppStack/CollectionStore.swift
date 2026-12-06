import Foundation

/// Reads and writes collections as versioned JSON in Application Support/AppStack.
struct CollectionStore {
    enum LoadResult: Equatable {
        /// No file yet (first launch).
        case empty
        case loaded([AppCollection])
        /// File was unreadable; it was moved aside to `backup` and never overwritten.
        case recovered(backup: URL)
        /// File exists but could neither be read nor moved aside. It was left untouched and
        /// callers must not save over it (that would destroy the only copy of the user's data).
        case unavailable(reason: String)
    }

    let directory: URL
    var fileURL: URL { directory.appendingPathComponent("collections.json") }

    static var defaultDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("AppStack", isDirectory: true)
    }

    init(directory: URL = CollectionStore.defaultDirectory) {
        self.directory = directory
    }

    func load() -> LoadResult {
        let fm = FileManager.default
        guard fm.fileExists(atPath: fileURL.path) else { return .empty }
        let file: StoreFile
        do {
            file = try JSONDecoder().decode(StoreFile.self, from: Data(contentsOf: fileURL))
        } catch {
            return preserve(reason: "corrupt", cause: error)
        }
        guard file.schemaVersion <= StoreFile.currentVersion else {
            // Written by a newer AppStack: keep it intact and start fresh in memory.
            return preserve(reason: "newer", cause: nil)
        }
        return .loaded(file.collections.map { var c = $0; c.normalize(); return c })
    }

    /// Moves an unusable file aside. If even that fails, reports `.unavailable` so nothing is overwritten.
    private func preserve(reason: String, cause: Error?) -> LoadResult {
        do {
            return .recovered(backup: try moveAside(reason: reason))
        } catch {
            let detail = [cause, error].compactMap { $0?.localizedDescription }.joined(separator: " ")
            NSLog("AppStack: cannot read or back up \(fileURL.path): \(detail)")
            return .unavailable(reason: detail)
        }
    }

    func save(_ collections: [AppCollection]) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(StoreFile(schemaVersion: StoreFile.currentVersion, collections: collections))
        try data.write(to: fileURL, options: .atomic)
    }

    /// Renames the current file to a unique backup name so it is never overwritten.
    private func moveAside(reason: String) throws -> URL {
        let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
        var backup = directory.appendingPathComponent("collections.\(reason)-\(stamp).json")
        var n = 1
        while FileManager.default.fileExists(atPath: backup.path) {
            backup = directory.appendingPathComponent("collections.\(reason)-\(stamp)-\(n).json")
            n += 1
        }
        try FileManager.default.moveItem(at: fileURL, to: backup)
        return backup
    }
}

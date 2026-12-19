import Foundation
import MacToolsCore

/// Keeps the history on disk: `history.json` and a folder of saved files in
/// ~/Library/Application Support/MacTools/Clipboard. Writes happen off the
/// main thread, a moment after the last change.
@MainActor
final class ClipboardStore {
    nonisolated let folder: URL
    nonisolated let files: URL
    private var historyURL: URL { folder.appending(path: "history.json") }
    private var pending: Task<Void, Never>?
    private let log = Log.logger("clipboard")

    init(folder: URL? = nil) {
        let base = folder ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appending(path: "MacTools/Clipboard", directoryHint: .isDirectory)
        self.folder = base
        files = base.appending(path: "Files", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: files, withIntermediateDirectories: true)
    }

    func load() -> ClipHistory {
        guard let data = try? Data(contentsOf: historyURL) else { return ClipHistory() }
        guard let history = try? JSONDecoder().decode(ClipHistory.self, from: data) else {
            log.error("Unreadable clipboard history, starting a new one")
            return ClipHistory()
        }
        return history
    }

    nonisolated func url(for name: String) -> URL {
        files.appending(path: name)
    }

    /// Saves the history about a second from now; another change before then waits longer.
    func save(_ history: ClipHistory) {
        pending?.cancel()
        let url = historyURL
        pending = Task.detached(priority: .utility) {
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            Self.write(history, to: url)
        }
    }

    /// Saves now, when MacTools quits.
    func saveNow(_ history: ClipHistory) {
        pending?.cancel()
        pending = nil
        Self.write(history, to: historyURL)
    }

    nonisolated private static func write(_ history: ClipHistory, to url: URL) {
        guard let data = try? JSONEncoder().encode(history) else { return }
        try? data.write(to: url, options: .atomic)
    }

    /// Deletes the saved files of items that are gone.
    func deleteFiles(of items: [ClipItem]) {
        let urls = items.flatMap(\.fileNames).map(url(for:))
        guard !urls.isEmpty else { return }
        Task.detached(priority: .utility) {
            for url in urls { try? FileManager.default.removeItem(at: url) }
        }
    }

    /// Bytes on disk in `folder` and everything in it.
    nonisolated static func size(of folder: URL) -> Int64 {
        let keys: [URLResourceKey] = [.totalFileAllocatedSizeKey, .fileAllocatedSizeKey]
        guard let files = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: keys) else { return 0 }
        var total: Int64 = 0
        for case let url as URL in files {
            let values = try? url.resourceValues(forKeys: Set(keys))
            total += Int64(values?.totalFileAllocatedSize ?? values?.fileAllocatedSize ?? 0)
        }
        return total
    }

    /// Files no item points to, left by a crash: removed at launch.
    func removeStrays(keeping history: ClipHistory) {
        let used = Set(history.items.flatMap(\.fileNames))
        let folder = files
        Task.detached(priority: .background) {
            let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
            for name in names where !used.contains(name) {
                try? FileManager.default.removeItem(at: folder.appending(path: name))
            }
        }
    }
}

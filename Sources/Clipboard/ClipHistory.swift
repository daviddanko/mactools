import Foundation

/// One thing copied: text (perhaps with its formatting), an image, or files.
/// Images and formatting are kept in files next to the history; their names
/// are here.
public struct ClipItem: Codable, Sendable, Equatable, Identifiable {
    public enum Kind: String, Codable, Sendable {
        case text, image, files
    }

    public var id: UUID
    public var kind: Kind
    /// The text, or for files their paths, one per line.
    public var text: String
    /// Saved files, by name: the PNG of an image, RTF and HTML of formatted text.
    public var imageFile: String?
    public var rtfFile: String?
    public var htmlFile: String?
    /// An image's size in pixels.
    public var width: Int?
    public var height: Int?
    /// Equal digests are the same content: copying it again moves it up.
    public var digest: String
    /// When it was last copied, or used from the history.
    public var date: Date
    /// The app it was copied from.
    public var app: String?

    public init(id: UUID = UUID(), kind: Kind, text: String, imageFile: String? = nil, rtfFile: String? = nil, htmlFile: String? = nil, width: Int? = nil, height: Int? = nil, digest: String, date: Date, app: String? = nil) {
        self.id = id
        self.kind = kind
        self.text = text
        self.imageFile = imageFile
        self.rtfFile = rtfFile
        self.htmlFile = htmlFile
        self.width = width
        self.height = height
        self.digest = digest
        self.date = date
        self.app = app
    }

    /// Every saved file of this item.
    public var fileNames: [String] {
        [imageFile, rtfFile, htmlFile].compactMap { $0 }
    }

    public var hasFormatting: Bool {
        rtfFile != nil || htmlFile != nil
    }

    /// For files: their paths.
    public var paths: [String] {
        kind == .files ? text.split(separator: "\n").map(String.init) : []
    }

    /// What a row shows: the text on one line, the image's size, or the files' names.
    public var title: String {
        switch kind {
        case .text:
            let line = text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.first { !$0.isEmpty } ?? ""
            return line.isEmpty ? "Spaces" : String(line.prefix(300))
        case .image:
            if let width, let height { return "Image · \(width) × \(height)" }
            return "Image"
        case .files:
            let names = paths.map { ($0 as NSString).lastPathComponent }
            return names.count == 1 ? names[0] : "\(names.count) files: " + names.joined(separator: ", ")
        }
    }
}

/// The history, newest first.
public struct ClipHistory: Codable, Sendable, Equatable {
    /// Beyond this many items the oldest go, whatever their age.
    public static let maxItems = 5000

    public private(set) var items: [ClipItem]

    public init(items: [ClipItem] = []) {
        self.items = items
    }

    /// Puts a new copy on top. The same content copied again moves the item
    /// it already has to the top, so the new one's files aren't needed.
    /// Returns the items dropped, whose files can go.
    @discardableResult
    public mutating func add(_ item: ClipItem) -> [ClipItem] {
        if let i = items.firstIndex(where: { $0.digest == item.digest && $0.kind == item.kind }) {
            var existing = items.remove(at: i)
            existing.date = item.date
            existing.app = item.app ?? existing.app
            items.insert(existing, at: 0)
            return existing.id == item.id ? [] : [item]
        }
        items.insert(item, at: 0)
        guard items.count > Self.maxItems else { return [] }
        let dropped = Array(items[Self.maxItems...])
        items.removeLast(items.count - Self.maxItems)
        return dropped
    }

    /// Moves an item to the top, as if just copied.
    public mutating func touch(_ id: UUID, at date: Date) {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        var item = items.remove(at: i)
        item.date = date
        items.insert(item, at: 0)
    }

    @discardableResult
    public mutating func remove(_ id: UUID) -> ClipItem? {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return nil }
        return items.remove(at: i)
    }

    /// Drops the items last used before `cutoff`; returns them.
    @discardableResult
    public mutating func prune(before cutoff: Date) -> [ClipItem] {
        let dropped = items.filter { $0.date < cutoff }
        guard !dropped.isEmpty else { return [] }
        items.removeAll { $0.date < cutoff }
        return dropped
    }

    @discardableResult
    public mutating func removeAll() -> [ClipItem] {
        let all = items
        items = []
        return all
    }

    /// The items matching every word of `query`, in order; all of them for
    /// an empty query. Case and accents don't matter. Images match "image"
    /// and the app they came from.
    public func search(_ query: String) -> [ClipItem] {
        let words = query.split(whereSeparator: \.isWhitespace).map(String.init)
        guard !words.isEmpty else { return items }
        return items.filter { item in
            let haystack = item.kind == .image ? "image \(item.app ?? "")" : item.text
            return words.allSatisfy { haystack.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
        }
    }
}

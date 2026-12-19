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
    /// Pinned items stay at the top of the list and are never dropped by age.
    public var pinned: Bool
    /// The words in an image, read in the background so a search finds them;
    /// nil until it has been read.
    public var imageText: String?

    public init(id: UUID = UUID(), kind: Kind, text: String, imageFile: String? = nil, rtfFile: String? = nil, htmlFile: String? = nil, width: Int? = nil, height: Int? = nil, digest: String, date: Date, app: String? = nil, pinned: Bool = false, imageText: String? = nil) {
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
        self.pinned = pinned
        self.imageText = imageText
    }

    private enum CodingKeys: String, CodingKey {
        case id, kind, text, imageFile, rtfFile, htmlFile, width, height, digest, date, app, pinned, imageText
    }

    /// Items saved before pinning and image text existed: not pinned, not read.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try c.decode(UUID.self, forKey: .id),
            kind: try c.decode(Kind.self, forKey: .kind),
            text: try c.decode(String.self, forKey: .text),
            imageFile: try c.decodeIfPresent(String.self, forKey: .imageFile),
            rtfFile: try c.decodeIfPresent(String.self, forKey: .rtfFile),
            htmlFile: try c.decodeIfPresent(String.self, forKey: .htmlFile),
            width: try c.decodeIfPresent(Int.self, forKey: .width),
            height: try c.decodeIfPresent(Int.self, forKey: .height),
            digest: try c.decode(String.self, forKey: .digest),
            date: try c.decode(Date.self, forKey: .date),
            app: try c.decodeIfPresent(String.self, forKey: .app),
            pinned: try c.decodeIfPresent(Bool.self, forKey: .pinned) ?? false,
            imageText: try c.decodeIfPresent(String.self, forKey: .imageText)
        )
    }

    /// Text that is just a colour, `#RGB`, `#RRGGBB` or `#RRGGBBAA`: its
    /// red, green, blue and alpha from 0 to 1.
    public var color: (red: Double, green: Double, blue: Double, alpha: Double)? {
        guard kind == .text else { return nil }
        let s = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard s.hasPrefix("#") else { return nil }
        let hex = s.dropFirst()
        guard [3, 6, 8].contains(hex.count), hex.allSatisfy(\.isHexDigit), var value = UInt64(hex, radix: 16) else { return nil }
        if hex.count == 3 {
            let r = (value >> 8) & 0xF, g = (value >> 4) & 0xF, b = value & 0xF
            value = (r * 17) << 16 | (g * 17) << 8 | (b * 17)
        }
        if hex.count != 8 { value = value << 8 | 0xFF }
        return (Double((value >> 24) & 0xFF) / 255, Double((value >> 16) & 0xFF) / 255, Double((value >> 8) & 0xFF) / 255, Double(value & 0xFF) / 255)
    }

    /// Text that is just one web link.
    public var link: URL? {
        guard kind == .text else { return nil }
        let s = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard s.hasPrefix("http://") || s.hasPrefix("https://"), !s.contains(where: \.isWhitespace) else { return nil }
        return URL(string: s)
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
        var dropped: [ClipItem] = []
        while items.count > Self.maxItems, let i = items.lastIndex(where: { !$0.pinned }) {
            dropped.append(items.remove(at: i))
        }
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

    public mutating func setPinned(_ id: UUID, _ pinned: Bool) {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        items[i].pinned = pinned
    }

    public mutating func setImageText(_ id: UUID, _ text: String) {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        items[i].imageText = text
    }

    /// Drops the items last used before `cutoff`, pinned ones aside; returns them.
    @discardableResult
    public mutating func prune(before cutoff: Date) -> [ClipItem] {
        let old = { (item: ClipItem) in item.date < cutoff && !item.pinned }
        let dropped = items.filter(old)
        guard !dropped.isEmpty else { return [] }
        items.removeAll(where: old)
        return dropped
    }

    /// Clears everything but the pinned items; returns what went.
    @discardableResult
    public mutating func removeAll() -> [ClipItem] {
        let dropped = items.filter { !$0.pinned }
        items.removeAll { !$0.pinned }
        return dropped
    }

    public var pinnedCount: Int {
        items.filter(\.pinned).count
    }

    /// The items matching every word of `query`, pinned ones first, then
    /// newest first; all of them for an empty query. Case and accents don't
    /// matter. Images match "image", the app they came from and the words in them.
    public func search(_ query: String) -> [ClipItem] {
        let words = Self.words(query)
        let matches = words.isEmpty ? items : items.filter { item in
            let haystack = item.kind == .image ? "image \(item.app ?? "") \(item.imageText ?? "")" : item.text
            return words.allSatisfy { haystack.range(of: $0, options: Self.matching) != nil }
        }
        return matches.filter(\.pinned) + matches.filter { !$0.pinned }
    }

    public static let matching: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]

    public static func words(_ query: String) -> [String] {
        query.split(whereSeparator: \.isWhitespace).map(String.init)
    }
}

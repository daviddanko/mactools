import AppKit
import ImageIO
import SwiftUI

/// What a row's right-click menu (or a double-click) does with an item.
enum ClipAction: Equatable {
    case paste, pastePlain, copy, copyImageText, pin(Bool), openLink, reveal, delete
}

/// The history panel: a search line, the list, and the opened item on the
/// right. Typing goes to the search from the panel itself (see
/// `ClipboardPanel`), so there is no text field to focus. It follows Light or
/// Dark Mode, as Settings does.
struct ClipboardView: View {
    let model: ClipboardModel
    let thumbnails: Thumbnails
    let onAction: @MainActor (ClipItem, ClipAction) -> Void
    let onClose: @MainActor () -> Void

    static let listWidth: CGFloat = 440
    static let previewWidth: CGFloat = 460
    static let height: CGFloat = 540

    /// As Settings: light or dark grey over the glass, so it reads on any
    /// wallpaper; solid with Reduce Transparency on.
    static let fill = Color(nsColor: NSColor(name: nil) { appearance in
        let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let alpha: CGFloat = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency ? 1 : 0.88
        return dark
            ? NSColor(srgbRed: 0.115, green: 0.115, blue: 0.125, alpha: alpha)
            : NSColor(srgbRed: 0.955, green: 0.955, blue: 0.96, alpha: alpha)
    })

    var body: some View {
        HStack(spacing: 0) {
            list
                .frame(width: Self.listWidth)
            if let item = model.preview {
                Rectangle()
                    .fill(Color.primary.opacity(0.08))
                    .frame(width: 0.5)
                ItemPane(item: item, words: model.words, thumbnails: thumbnails)
                    .frame(width: Self.previewWidth - 0.5)
            }
        }
        .frame(height: Self.height)
        .font(.system(size: 13))
        .foregroundStyle(Color.primary.opacity(0.92))
        .background(Self.fill)
    }

    private var list: some View {
        VStack(spacing: 0) {
            searchLine
            Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 0.5)
            if model.results.isEmpty {
                Text(model.history.items.isEmpty ? "Nothing copied yet." : "No matches.")
                    .foregroundStyle(Color.primary.opacity(0.45))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(DragArea())
            } else {
                rows
            }
        }
    }

    private var searchLine: some View {
        HStack(spacing: 10) {
            CloseDot(action: onClose)
                .padding(.trailing, -4)
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Color.primary.opacity(0.5))
            if model.query.isEmpty {
                Text("Type to search")
                    .foregroundStyle(Color.primary.opacity(0.4))
            } else {
                Text(model.query)
                    .lineLimit(1)
                    .truncationMode(.head)
                Rectangle()
                    .fill(Color.accentColor)
                    .frame(width: 1.5, height: 17)
                    .padding(.leading, -8)
            }
            Spacer(minLength: 0)
            if !model.pasteAllowed {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.orange)
                    .help("Copies only: allow MacTools in Settings → Clipboard to paste straight into apps.")
            }
        }
        .font(.system(size: 15))
        .padding(.leading, 10)
        .padding(.trailing, 16)
        .frame(height: 50)
        .background(DragArea())
    }

    private var rows: some View {
        let model = model
        let words = model.words
        return ScrollViewReader { proxy in
            ScrollView(.vertical) {
                LazyVStack(spacing: 2) {
                    ForEach(Array(model.results.enumerated()), id: \.element.id) { index, item in
                        ClipRow(
                            item: item,
                            number: index < 9 ? index + 1 : nil,
                            selected: item.id == model.selectedID,
                            hovered: item.id == model.hoveredID,
                            words: words,
                            thumbnails: thumbnails
                        )
                        .id(item.id)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            if NSApp.currentEvent?.clickCount ?? 1 >= 2 {
                                onAction(item, item.kind == .text ? .pastePlain : .paste)
                            } else {
                                model.click(item.id)
                            }
                        }
                        .onHover { inside in
                            if inside { model.hover(item.id) } else if model.hoveredID == item.id { model.hover(nil) }
                        }
                        .onDrag { thumbnails.dragProvider(for: item) }
                        .contextMenu { menu(for: item) }
                    }
                }
                .padding(6)
            }
            .scrollBounceBehavior(.basedOnSize)
            .onChange(of: model.selectedID) { _, id in
                if let id { proxy.scrollTo(id) }
            }
        }
    }

    @ViewBuilder
    private func menu(for item: ClipItem) -> some View {
        Button { onAction(item, .paste) } label: { Label("Paste", systemImage: "doc.on.clipboard") }
        if item.kind == .text {
            Button { onAction(item, .pastePlain) } label: { Label("Paste as Plain Text", systemImage: "textformat") }
        }
        Button { onAction(item, .copy) } label: { Label("Copy", systemImage: "doc.on.doc") }
        if item.kind == .image, let text = item.imageText, !text.isEmpty {
            Button { onAction(item, .copyImageText) } label: { Label("Copy Text in Image", systemImage: "text.viewfinder") }
        }
        Divider()
        if item.pinned {
            Button { onAction(item, .pin(false)) } label: { Label("Unpin", systemImage: "pin.slash") }
        } else {
            Button { onAction(item, .pin(true)) } label: { Label("Pin", systemImage: "pin") }
        }
        if item.link != nil {
            Button { onAction(item, .openLink) } label: { Label("Open Link", systemImage: "safari") }
        }
        if item.kind == .files {
            Button { onAction(item, .reveal) } label: { Label("Show in Finder", systemImage: "folder") }
        }
        Divider()
        Button(role: .destructive) { onAction(item, .delete) } label: { Label("Delete", systemImage: "trash") }
    }
}

struct ClipRow: View {
    let item: ClipItem
    let number: Int?
    let selected: Bool
    let hovered: Bool
    let words: [String]
    let thumbnails: Thumbnails

    var body: some View {
        HStack(spacing: 10) {
            icon
                .frame(width: 34, height: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(Highlight.text(item.kind == .text ? Self.excerpt(item.text, near: words) : item.title, words: words))
                    .lineLimit(item.kind == .text ? 2 : 1)
                    .truncationMode(.tail)
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(Color.primary.opacity(0.45))
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            if item.pinned {
                Image(systemName: "pin.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(Color.primary.opacity(0.45))
                    .rotationEffect(.degrees(45))
            }
            if let number {
                Text("⌘\(number)")
                    .font(.system(size: 11).monospacedDigit())
                    .foregroundStyle(Color.primary.opacity(selected ? 0.7 : 0.3))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.primary.opacity(selected ? 0.13 : hovered ? 0.06 : 0)))
    }

    private var subtitle: String {
        let when = item.date.formatted(.relative(presentation: .named, unitsStyle: .abbreviated))
        return [item.app, when].compactMap { $0 }.joined(separator: " · ")
    }

    @ViewBuilder
    private var icon: some View {
        switch item.kind {
        case .image:
            if let image = item.imageFile.flatMap({ thumbnails.thumbnail($0) }) {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .frame(width: 34, height: 34)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            } else {
                Symbol(name: "photo")
            }
        case .files:
            Image(nsImage: thumbnails.icon(item.paths.first ?? "/"))
                .resizable()
                .scaledToFit()
        case .text:
            if let color = item.color {
                Swatch(color: color, size: 22)
                    .frame(width: 34, height: 34)
                    .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color.primary.opacity(0.07)))
            } else {
                Symbol(name: item.link != nil ? "link" : "text.alignleft")
            }
        }
    }

    /// The text for a row: from the start, or while searching from just
    /// before the first match, so the match is in the two lines shown.
    nonisolated static func excerpt(_ text: String, near words: [String] = []) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "Spaces" }
        var start = trimmed.startIndex
        let head = trimmed.prefix(100_000)
        if let first = words.compactMap({ head.range(of: $0, options: ClipHistory.matching)?.lowerBound }).min(),
           trimmed.distance(from: trimmed.startIndex, to: first) > 60 {
            start = trimmed.index(first, offsetBy: -30)
        }
        let short = String(trimmed[start...].prefix(400)).replacingOccurrences(of: "\t", with: " ")
        return start == trimmed.startIndex ? short : "…" + short.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// Lights up the search's words in a piece of text.
enum Highlight {
    /// No more than this many matches are lit, so a one-letter search over a
    /// long text stays quick.
    static let maxMatches = 200

    static func text(_ s: String, words: [String]) -> AttributedString {
        var attributed = AttributedString(s)
        var lit = 0
        for word in words where !word.isEmpty {
            var from = s.startIndex
            while lit < maxMatches, from < s.endIndex,
                  let range = s.range(of: word, options: ClipHistory.matching, range: from..<s.endIndex) {
                if let r = Range(range, in: attributed) {
                    attributed[r].foregroundColor = .accentColor
                    attributed[r].inlinePresentationIntent = .stronglyEmphasized
                }
                lit += 1
                from = range.upperBound
            }
        }
        return attributed
    }
}

private struct Symbol: View {
    let name: String

    var body: some View {
        Image(systemName: name)
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(Color.primary.opacity(0.6))
            .frame(width: 34, height: 34)
            .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color.primary.opacity(0.07)))
    }
}

/// A copied colour, on a checkerboard-free circle with a hairline edge.
private struct Swatch: View {
    let color: (red: Double, green: Double, blue: Double, alpha: Double)
    let size: CGFloat

    var body: some View {
        Circle()
            .fill(Color(.sRGB, red: color.red, green: color.green, blue: color.blue, opacity: color.alpha))
            .overlay(Circle().strokeBorder(Color.primary.opacity(0.2), lineWidth: 0.5))
            .frame(width: size, height: size)
    }
}

/// The opened item, whole: an image as big as fits, all of a text (or a
/// colour as a big swatch), or the list of files; with what it is, the app
/// and when it was copied underneath.
struct ItemPane: View {
    let item: ClipItem
    let words: [String]
    let thumbnails: Thumbnails

    /// Room for an image inside the pane's padding, above the caption.
    static let imageBox = CGSize(width: ClipboardView.previewWidth - 36, height: ClipboardView.height - 90)
    /// Longer text is cut here: laying out more makes the pane slow to open.
    static let maxText = 20_000

    var body: some View {
        VStack(spacing: 12) {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            VStack(spacing: 3) {
                Text(caption)
                    .font(.system(size: 12, weight: .medium))
                Text([item.app, item.date.formatted(date: .abbreviated, time: .shortened)].compactMap { $0 }.joined(separator: " · "))
                    .font(.system(size: 11))
                    .foregroundStyle(Color.primary.opacity(0.45))
            }
            .lineLimit(1)
        }
        .padding(18)
        .background(DragArea())
    }

    @ViewBuilder
    private var content: some View {
        switch item.kind {
        case .image:
            if let image = item.imageFile.flatMap({ thumbnails.full($0, fitting: Self.imageBox) }) {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            } else {
                gone("The image is gone.")
            }
        case .text:
            if let color = item.color {
                Swatch(color: color, size: 150)
            } else {
                ScrollView(.vertical) {
                    Text(Highlight.text(shownText, words: words))
                        .font(looksLikeCode ? .system(size: 12, design: .monospaced) : .system(size: 13))
                        .lineSpacing(2)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        case .files:
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(item.paths.prefix(200).enumerated()), id: \.offset) { _, path in
                        HStack(spacing: 8) {
                            Image(nsImage: thumbnails.icon(path))
                                .resizable()
                                .scaledToFit()
                                .frame(width: 28, height: 28)
                            VStack(alignment: .leading, spacing: 1) {
                                Text((path as NSString).lastPathComponent)
                                    .lineLimit(1)
                                Text((path as NSString).deletingLastPathComponent.replacingOccurrences(of: NSHomeDirectory(), with: "~"))
                                    .font(.system(size: 11))
                                    .foregroundStyle(Color.primary.opacity(0.45))
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private func gone(_ text: String) -> some View {
        Text(text).foregroundStyle(Color.primary.opacity(0.45))
    }

    private var shownText: String {
        item.text.count > Self.maxText ? String(item.text.prefix(Self.maxText)) + "\n…" : item.text
    }

    /// Code reads better in a fixed-width font: braces, tags or indented lines.
    private var looksLikeCode: Bool {
        let sample = item.text.prefix(4000)
        if sample.contains("{") && sample.contains("}") { return true }
        if sample.contains("</") || sample.contains("=>") || sample.contains("();") { return true }
        return sample.split(separator: "\n").contains { $0.hasPrefix("    ") || $0.hasPrefix("\t") }
    }

    private var caption: String {
        switch item.kind {
        case .image:
            return item.title
        case .files:
            return item.paths.count == 1 ? "1 file" : "\(item.paths.count) files"
        case .text:
            if item.color != nil { return item.text.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() }
            let characters = item.text.count
            let lines = item.text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).count
            let chars = characters == 1 ? "1 character" : "\(characters.formatted()) characters"
            return lines > 1 ? "\(chars) · \(lines.formatted()) lines" : chars
        }
    }
}

/// A quiet grey close button, at the top left where macOS puts it.
private struct CloseDot: View {
    let action: @MainActor () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 7, weight: .bold))
                .foregroundStyle(Color.primary.opacity(0.75))
                .frame(width: 16, height: 16)
                .background(Circle().fill(Color.primary.opacity(0.15)))
                .frame(width: 26, height: 26)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Empty space that drags the panel.
private struct DragArea: View {
    var body: some View {
        Color.clear
            .contentShape(Rectangle())
            .gesture(WindowDragGesture())
    }
}

/// Small images for the rows and the full image for the pane, read once.
@MainActor
final class Thumbnails {
    private let url: @Sendable (String) -> URL
    private let small = NSCache<NSString, NSImage>()
    private let large = NSCache<NSString, NSImage>()
    private let icons = NSCache<NSString, NSImage>()

    init(url: @escaping @Sendable (String) -> URL) {
        self.url = url
        large.countLimit = 4
        small.countLimit = 300
    }

    /// The row's square: the middle of the image, its short side sharp at
    /// 2x, so a long thin image isn't a few pixels stretched to fill it.
    func thumbnail(_ name: String) -> NSImage? {
        if let image = small.object(forKey: name as NSString) { return image }
        guard let source = CGImageSourceCreateWithURL(url(name) as CFURL, nil),
              let size = Self.pixelSize(source) else { return nil }
        let (width, height) = size
        let long = max(width, height), short = max(min(width, height), 1)
        let side = 34.0 * Self.scale
        let maxPixel = min(Double(long), (side * Double(long) / Double(short)).rounded(.up), 4096)
        guard let cg = Self.decode(source, maxPixel: maxPixel) else { return nil }
        let square = min(cg.width, cg.height)
        let crop = CGRect(x: (cg.width - square) / 2, y: (cg.height - square) / 2, width: square, height: square)
        let cropped = cg.cropping(to: crop) ?? cg
        let image = NSImage(cgImage: cropped, size: CGSize(width: cropped.width, height: cropped.height))
        small.setObject(image, forKey: name as NSString)
        return image
    }

    /// The whole image, decoded at the size it's shown (in points, sharp at
    /// the screen's scale) instead of drawn down from full size on the fly.
    func full(_ name: String, fitting box: CGSize) -> NSImage? {
        if let image = large.object(forKey: name as NSString) { return image }
        guard let source = CGImageSourceCreateWithURL(url(name) as CFURL, nil),
              let size = Self.pixelSize(source) else { return nil }
        let (width, height) = size
        let fit = min(box.width * Self.scale / Double(width), box.height * Self.scale / Double(height), 1)
        let maxPixel = (Double(max(width, height)) * fit).rounded(.up)
        guard let cg = Self.decode(source, maxPixel: maxPixel) else { return nil }
        let points = CGSize(width: Double(cg.width) / Self.scale, height: Double(cg.height) / Self.scale)
        let image = NSImage(cgImage: cg, size: points)
        large.setObject(image, forKey: name as NSString)
        return image
    }

    /// The sharpest screen's pixels per point.
    private static var scale: Double {
        Double(NSScreen.screens.map(\.backingScaleFactor).max() ?? 2)
    }

    private static func pixelSize(_ source: CGImageSource) -> (Int, Int)? {
        guard let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              var width = props[kCGImagePropertyPixelWidth] as? Int,
              var height = props[kCGImagePropertyPixelHeight] as? Int,
              width > 0, height > 0 else { return nil }
        // Orientations 5–8 turn the image a quarter.
        if let orientation = props[kCGImagePropertyOrientation] as? Int, orientation >= 5 { swap(&width, &height) }
        return (width, height)
    }

    private static func decode(_ source: CGImageSource, maxPixel: Double) -> CGImage? {
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: max(Int(maxPixel), 1),
        ] as CFDictionary
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options)
    }

    /// What dragging a row out of the panel carries: the text, the image
    /// file or the first of the files.
    func dragProvider(for item: ClipItem) -> NSItemProvider {
        switch item.kind {
        case .text:
            return NSItemProvider(object: item.text as NSString)
        case .image:
            guard let name = item.imageFile, let provider = NSItemProvider(contentsOf: url(name)) else { return NSItemProvider() }
            provider.suggestedName = "Image"
            return provider
        case .files:
            guard let path = item.paths.first else { return NSItemProvider() }
            return NSItemProvider(contentsOf: URL(fileURLWithPath: path)) ?? NSItemProvider()
        }
    }

    func icon(_ path: String) -> NSImage {
        if let image = icons.object(forKey: path as NSString) { return image }
        let image = NSWorkspace.shared.icon(forFile: path)
        icons.setObject(image, forKey: path as NSString)
        return image
    }

    func forget(_ names: [String]) {
        for name in names {
            small.removeObject(forKey: name as NSString)
            large.removeObject(forKey: name as NSString)
        }
    }
}

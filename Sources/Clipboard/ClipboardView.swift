import AppKit
import ImageIO
import SwiftUI

/// The history panel: a search line, the list, a line of keys at the
/// bottom, and an image pane on the right while an image is open. Typing
/// goes to the search from the panel itself (see `ClipboardPanel`), so there
/// is no text field to focus.
struct ClipboardView: View {
    let model: ClipboardModel
    let thumbnails: Thumbnails
    let onPaste: @MainActor (ClipItem, _ alternate: Bool) -> Void
    let onClose: @MainActor () -> Void

    static let listWidth: CGFloat = 440
    static let previewWidth: CGFloat = 460
    static let height: CGFloat = 540

    /// As Settings in Dark Mode: dark grey over the glass, so it reads on any
    /// wallpaper; solid with Reduce Transparency on.
    static let fill = Color(nsColor: NSColor(name: nil) { _ in
        NSColor(srgbRed: 0.115, green: 0.115, blue: 0.125, alpha: NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency ? 1 : 0.88)
    })

    var body: some View {
        HStack(spacing: 0) {
            list
                .frame(width: Self.listWidth)
            if let item = model.preview {
                Rectangle()
                    .fill(Color.white.opacity(0.08))
                    .frame(width: 0.5)
                ImagePane(item: item, thumbnails: thumbnails)
                    .frame(width: Self.previewWidth - 0.5)
            }
        }
        .frame(height: Self.height)
        .font(.system(size: 13))
        .foregroundStyle(Color.white.opacity(0.92))
        .background(Self.fill)
        .environment(\.colorScheme, .dark)
    }

    private var list: some View {
        VStack(spacing: 0) {
            searchLine
            Rectangle().fill(Color.white.opacity(0.08)).frame(height: 0.5)
            if model.results.isEmpty {
                Text(model.history.items.isEmpty ? "Nothing copied yet." : "No matches.")
                    .foregroundStyle(Color.white.opacity(0.45))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                rows
            }
            Rectangle().fill(Color.white.opacity(0.08)).frame(height: 0.5)
            keysLine
        }
    }

    private var searchLine: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Color.white.opacity(0.5))
            if model.query.isEmpty {
                Text("Type to search")
                    .foregroundStyle(Color.white.opacity(0.4))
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
            Text("\(model.results.count)")
                .font(.system(size: 11.5).monospacedDigit())
                .foregroundStyle(Color.white.opacity(0.4))
            CloseDot(action: onClose)
        }
        .font(.system(size: 15))
        .padding(.leading, 16)
        .padding(.trailing, 12)
        .frame(height: 50)
        .background(DragArea())
    }

    private var rows: some View {
        let model = model
        return ScrollViewReader { proxy in
            ScrollView(.vertical) {
                LazyVStack(spacing: 2) {
                    ForEach(Array(model.results.enumerated()), id: \.element.id) { index, item in
                        ClipRow(item: item, number: index < 9 ? index + 1 : nil, selected: item.id == model.selectedID, thumbnails: thumbnails)
                            .id(item.id)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                if NSApp.currentEvent?.clickCount ?? 1 >= 2 {
                                    onPaste(item, false)
                                } else {
                                    model.click(item.id)
                                }
                            }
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

    private var keysLine: some View {
        HStack(spacing: 14) {
            KeyHint(keys: "↩", label: model.preferPlainText ? "Paste as text" : "Paste")
            KeyHint(keys: "⇧↩", label: model.preferPlainText ? "With formatting" : "As plain text")
            KeyHint(keys: "⌘⌫", label: "Delete")
            Spacer(minLength: 0)
            if !model.pasteAllowed {
                Label("Copies only", systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(Color.orange)
                    .help("Allow MacTools in Settings → Clipboard to paste straight into apps.")
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 32)
        .background(DragArea())
    }
}

struct ClipRow: View {
    let item: ClipItem
    let number: Int?
    let selected: Bool
    let thumbnails: Thumbnails

    var body: some View {
        HStack(spacing: 10) {
            icon
                .frame(width: 34, height: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.kind == .text ? Self.excerpt(item.text) : item.title)
                    .lineLimit(item.kind == .text ? 2 : 1)
                    .truncationMode(.tail)
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(Color.white.opacity(0.45))
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            if let number {
                Text("⌘\(number)")
                    .font(.system(size: 11).monospacedDigit())
                    .foregroundStyle(Color.white.opacity(selected ? 0.7 : 0.3))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(selected ? Color.white.opacity(0.14) : Color.clear))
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
            Symbol(name: item.text.hasPrefix("http://") || item.text.hasPrefix("https://") ? "link" : "text.alignleft")
        }
    }

    static func excerpt(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let short = String(trimmed.prefix(400))
        return short.isEmpty ? "Spaces" : short.replacingOccurrences(of: "\t", with: " ")
    }
}

private struct Symbol: View {
    let name: String

    var body: some View {
        Image(systemName: name)
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(Color.white.opacity(0.6))
            .frame(width: 34, height: 34)
            .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color.white.opacity(0.07)))
    }
}

/// The opened image, as big as fits, with its size, app and when it was copied.
struct ImagePane: View {
    let item: ClipItem
    let thumbnails: Thumbnails

    var body: some View {
        VStack(spacing: 12) {
            if let image = item.imageFile.flatMap({ thumbnails.full($0) }) {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Text("The image is gone.")
                    .foregroundStyle(Color.white.opacity(0.45))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            VStack(spacing: 3) {
                Text(item.title)
                    .font(.system(size: 12, weight: .medium))
                Text([item.app, item.date.formatted(date: .abbreviated, time: .shortened)].compactMap { $0 }.joined(separator: " · "))
                    .font(.system(size: 11))
                    .foregroundStyle(Color.white.opacity(0.45))
            }
        }
        .padding(18)
        .background(DragArea())
    }
}

private struct KeyHint: View {
    let keys: String
    let label: String

    var body: some View {
        HStack(spacing: 4) {
            Text(keys)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.6))
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(Color.white.opacity(0.4))
        }
    }
}

/// A quiet grey close button, as in Settings.
private struct CloseDot: View {
    let action: @MainActor () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 7, weight: .bold))
                .foregroundStyle(Color.white.opacity(0.8))
                .frame(width: 16, height: 16)
                .background(Circle().fill(Color.white.opacity(0.18)))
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

    func thumbnail(_ name: String) -> NSImage? {
        if let image = small.object(forKey: name as NSString) { return image }
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 96,
        ] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(url(name) as CFURL, nil),
              let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else { return nil }
        let image = NSImage(cgImage: cg, size: CGSize(width: cg.width, height: cg.height))
        small.setObject(image, forKey: name as NSString)
        return image
    }

    func full(_ name: String) -> NSImage? {
        if let image = large.object(forKey: name as NSString) { return image }
        guard let image = NSImage(contentsOf: url(name)) else { return nil }
        large.setObject(image, forKey: name as NSString)
        return image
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

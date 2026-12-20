import AppKit
import MacToolsCore
import ScreenCaptureKit
import SwiftUI

/// After a snap, the other half of the screen shows the other windows on it,
/// as pictures, as Windows' Snap Assist does: click one (or pick it with the
/// arrows and Return) and it fills that half. Esc cancels the snap: the
/// panel closes and the snapped window goes back where it was. A click
/// anywhere else or another snap only closes it. The panel takes the keys without making MacTools
/// the active app, as the clipboard history does.
@MainActor
final class SnapAssist {
    static let maxWindows = 12
    static let gap: CGFloat = 14
    static let padding: CGFloat = 22
    static let header: CGFloat = 34
    /// Room under a card's picture for its name, and around it.
    static let label: CGFloat = 24
    static let cardInset: CGFloat = 6

    private let model = SnapAssistModel()
    private var panel: SnapAssistPanel?
    private var onPick: ((SwitcherWindow) -> Void)?
    private var onCancel: (() -> Void)?
    private var thumbnails: Task<Void, Never>?

    func offer(_ windows: [SwitcherWindow], in rect: CGRect, onPick: @escaping (SwitcherWindow) -> Void, onCancel: @escaping () -> Void) {
        let frame = rect.insetBy(dx: 10, dy: 10)
        self.onPick = onPick
        self.onCancel = onCancel
        model.windows = windows
        model.thumbnails = [:]
        model.selected = 0
        layOut(in: frame.size)
        let panel = panel ?? makePanel()
        self.panel = panel
        panel.setFrame(frame, display: true)
        panel.makeKeyAndOrderFront(nil)
        loadThumbnails(for: windows, width: model.card.width)
    }

    var isOpen: Bool { panel?.isVisible == true }

    func close() {
        thumbnails?.cancel()
        thumbnails = nil
        onPick = nil
        onCancel = nil
        guard let panel, panel.isVisible else { return }
        panel.orderOut(nil)
    }

    private func pick(_ index: Int) {
        guard model.windows.indices.contains(index) else { return }
        let window = model.windows[index]
        let onPick = onPick
        close()
        onPick?(window)
    }

    /// Columns and card size, so the cards are as large as fit.
    private func layOut(in size: CGSize) {
        let box = CGSize(width: size.width - Self.padding * 2, height: size.height - Self.padding * 2 - Self.header)
        let count = max(model.windows.count, 1)
        let columns = SnapLogic.columns(count: count, in: box)
        let rows = (count + columns - 1) / columns
        let cell = 2 * Self.cardInset
        let fromWidth = (box.width - CGFloat(columns - 1) * Self.gap) / CGFloat(columns) - cell
        let fromHeight = ((box.height - CGFloat(rows - 1) * Self.gap) / CGFloat(rows) - cell - Self.label) * 1.6
        let width = max(80, min(fromWidth, fromHeight, 380))
        model.columns = columns
        model.card = CGSize(width: width.rounded(.down), height: (width / 1.6).rounded(.down))
    }

    private func handle(_ keyCode: UInt16) -> Bool {
        let count = model.windows.count
        guard count > 0 else { return false }
        let columns = model.columns
        switch keyCode {
        case 123: model.selected = max(model.selected - 1, 0)
        case 124, 48: model.selected = min(model.selected + 1, count - 1)
        case 126: if model.selected - columns >= 0 { model.selected -= columns }
        case 125: if model.selected + columns < count { model.selected += columns }
        case 36, 76: pick(model.selected)
        case 53:
            let onCancel = onCancel
            close()
            onCancel?()
        default: return false
        }
        return true
    }

    private func makePanel() -> SnapAssistPanel {
        let panel = SnapAssistPanel()
        let view = SnapAssistView(model: model) { [weak self] index in self?.pick(index) }
        let host = NSHostingView(rootView: view)
        let bounds = CGRect(origin: .zero, size: CGSize(width: 600, height: 400))
        let glass = NSGlassEffectView(frame: bounds)
        glass.cornerRadius = 22
        glass.autoresizingMask = [.width, .height]
        host.frame = bounds
        host.autoresizingMask = [.width, .height]
        glass.contentView = host
        let shape = NSView(frame: bounds)
        shape.wantsLayer = true
        shape.layer?.cornerRadius = 22
        shape.layer?.cornerCurve = .continuous
        shape.layer?.masksToBounds = true
        shape.addSubview(glass)
        panel.contentView = shape
        panel.onKey = { [weak self] key in self?.handle(key) ?? false }
        panel.onResign = { [weak self] in self?.close() }
        return panel
    }

    /// Pictures of the windows, with the Screen Recording access screenshots
    /// use; without it the cards show the apps' icons.
    private func loadThumbnails(for windows: [SwitcherWindow], width: CGFloat) {
        thumbnails?.cancel()
        guard CGPreflightScreenCaptureAccess() else { return }
        let ids = windows.map(\.id)
        let scale = NSScreen.screens.map(\.backingScaleFactor).max() ?? 2
        thumbnails = Task { [weak self] in
            guard let content = try? await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true) else { return }
            for id in ids {
                guard !Task.isCancelled else { return }
                guard let window = content.windows.first(where: { $0.windowID == id }), window.frame.width > 0 else { continue }
                let configuration = SCStreamConfiguration()
                let fit = min(1, width * scale / window.frame.width)
                configuration.width = max(Int(window.frame.width * fit), 1)
                configuration.height = max(Int(window.frame.height * fit), 1)
                configuration.showsCursor = false
                configuration.ignoreShadowsSingleWindow = true
                let filter = SCContentFilter(desktopIndependentWindow: window)
                guard let image = try? await SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration),
                      !Task.isCancelled else { continue }
                self?.model.thumbnails[id] = NSImage(cgImage: image, size: CGSize(width: image.width, height: image.height))
            }
        }
    }
}

@MainActor
@Observable
final class SnapAssistModel {
    var windows: [SwitcherWindow] = []
    var thumbnails: [CGWindowID: NSImage] = [:]
    var selected = 0
    var columns = 1
    /// A card's picture.
    var card = CGSize(width: 240, height: 150)
}

/// Takes the keys while MacTools stays in the background; closes when
/// another window becomes key.
final class SnapAssistPanel: NSPanel {
    var onKey: (@MainActor (UInt16) -> Bool)?
    var onResign: (@MainActor () -> Void)?

    init() {
        super.init(contentRect: CGRect(x: 0, y: 0, width: 600, height: 400), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = .floating
        isFloatingPanel = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .transient]
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, event.modifierFlags.intersection([.command, .control, .option]).isEmpty,
           onKey?(event.keyCode) == true {
            return
        }
        super.sendEvent(event)
    }

    override func resignKey() {
        super.resignKey()
        onResign?()
    }
}

/// The cards: each window's picture (or its app's icon) with the app's icon
/// and the window's title under it; the selected one ringed in the accent colour.
struct SnapAssistView: View {
    let model: SnapAssistModel
    let onPick: @MainActor (Int) -> Void

    /// As the clipboard history and Settings: light or dark grey over the glass.
    static let fill = Color(nsColor: NSColor(name: nil) { appearance in
        let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let alpha: CGFloat = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency ? 1 : 0.7
        return dark
            ? NSColor(srgbRed: 0.115, green: 0.115, blue: 0.125, alpha: alpha)
            : NSColor(srgbRed: 0.955, green: 0.955, blue: 0.96, alpha: alpha)
    })

    var body: some View {
        let card = model.card
        let columns = Array(repeating: GridItem(.fixed(card.width + 2 * SnapAssist.cardInset), spacing: SnapAssist.gap), count: model.columns)
        VStack(spacing: 0) {
            Text("Choose a window for this half")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.primary.opacity(0.6))
                .frame(height: SnapAssist.header, alignment: .top)
            Spacer(minLength: 0)
            LazyVGrid(columns: columns, spacing: SnapAssist.gap) {
                ForEach(Array(model.windows.enumerated()), id: \.element.id) { index, window in
                    cardView(window, index: index, size: card)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(SnapAssist.padding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(Color.primary.opacity(0.92))
        .background(Self.fill)
    }

    private func cardView(_ window: SwitcherWindow, index: Int, size: CGSize) -> some View {
        let selected = index == model.selected
        return VStack(spacing: 6) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.primary.opacity(0.06))
                if let image = model.thumbnails[window.id] {
                    Image(nsImage: image)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .padding(4)
                } else if let icon = window.icon {
                    Image(nsImage: icon)
                        .resizable()
                        .scaledToFit()
                        .frame(width: min(64, size.height * 0.5), height: min(64, size.height * 0.5))
                }
            }
            .frame(width: size.width, height: size.height)
            HStack(spacing: 5) {
                if let icon = window.icon {
                    Image(nsImage: icon)
                        .resizable()
                        .frame(width: 16, height: 16)
                }
                Text(window.title.isEmpty ? window.app : window.title)
                    .font(.system(size: 12))
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .frame(maxWidth: size.width, minHeight: SnapAssist.label - 6)
        }
        .padding(SnapAssist.cardInset)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(selected ? Color.accentColor.opacity(0.18) : Color.clear))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(selected ? Color.accentColor : Color.clear, lineWidth: 2))
        .contentShape(Rectangle())
        .onHover { inside in
            if inside { model.selected = index }
        }
        .onTapGesture { onPick(index) }
    }
}

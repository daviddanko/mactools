import AppKit
import MacToolsCore
import SwiftUI

/// The clipboard history: remembers what you copy and shows it in a panel
/// (⇧⌘V by default) to search and paste from.
@MainActor
public final class ClipboardController {
    private var settings: ClipboardSettings
    private let store: ClipboardStore
    private let watcher = ClipboardWatcher()
    private let model = ClipboardModel()
    private let thumbnails: Thumbnails
    private var history: ClipHistory
    private var panel: ClipboardPanel?
    private var pruneTimer: Timer?
    private var askedForAccess = false
    private let log = Log.logger("clipboard")

    public init(settings: ClipboardSettings) {
        self.settings = settings.clamped()
        let store = ClipboardStore()
        self.store = store
        history = store.load()
        thumbnails = Thumbnails { store.url(for: $0) }
        store.removeStrays(keeping: history)
        watcher.onCopy = { [weak self] copied in self?.copied(copied) }
        model.onPreviewChange = { [weak self] in self?.fitPanel(animate: true) }
        apply(settings)
    }

    public var isVisible: Bool { panel?.isVisible ?? false }

    /// How many items the history holds, for Settings.
    public var count: Int { history.items.count }

    /// Pressing keys in other apps is allowed, so ⌘V can be pressed for you.
    public var pasteAllowed: Bool { Paster.allowed }

    public func apply(_ next: ClipboardSettings) {
        let next = next.clamped()
        settings = next
        model.preferPlainText = next.preferPlainText
        if next.enabled {
            watcher.start()
            prune()
            if pruneTimer == nil {
                let timer = Timer(timeInterval: 3600, repeats: true) { [weak self] _ in
                    MainActor.assumeIsolated { self?.prune() }
                }
                RunLoop.main.add(timer, forMode: .common)
                pruneTimer = timer
            }
        } else {
            watcher.stop()
            pruneTimer?.invalidate()
            pruneTimer = nil
            close()
        }
    }

    /// The shortcut: opens the panel, or closes it when it's open.
    public func toggle() {
        guard settings.enabled else { return }
        if isVisible { close() } else { show() }
    }

    public func clear() {
        let dropped = history.removeAll()
        changed(dropping: dropped)
        log.notice("Clipboard history cleared")
    }

    /// When MacTools quits.
    public func saveNow() {
        store.saveNow(history)
    }

    // MARK: - Copies

    private func copied(_ copied: Copied) {
        let id = UUID()
        let date = Date()
        let folder = store.files
        Task.detached(priority: .userInitiated) { [weak self] in
            guard let item = copied.item(id: id, date: date, folder: folder) else { return }
            await self?.add(item)
        }
    }

    private func add(_ item: ClipItem) {
        guard settings.enabled else {
            store.deleteFiles(of: [item])
            return
        }
        let dropped = history.add(item)
        changed(dropping: dropped)
    }

    private func prune() {
        let dropped = history.prune(before: settings.cutoff(now: Date()))
        if !dropped.isEmpty {
            log.notice("Dropped \(dropped.count, privacy: .public) clipboard items older than \(self.settings.keepMonths, privacy: .public) months")
            changed(dropping: dropped)
        }
    }

    private func changed(dropping dropped: [ClipItem]) {
        store.deleteFiles(of: dropped)
        thumbnails.forget(dropped.flatMap(\.fileNames))
        store.save(history)
        model.setHistory(history)
    }

    // MARK: - Panel

    private func show() {
        prune()
        model.setHistory(history)
        model.reset()
        model.pasteAllowed = Paster.allowed
        let panel = panel ?? makePanel()
        self.panel = panel
        fitPanel(animate: false)
        center(panel, on: ActiveScreen.current())
        panel.makeKeyAndOrderFront(nil)
        log.info("Clipboard history opened")
    }

    private func close() {
        guard let panel, panel.isVisible else { return }
        panel.orderOut(nil)
        model.closePreview()
    }

    private func makePanel() -> ClipboardPanel {
        let view = ClipboardView(
            model: model,
            thumbnails: thumbnails,
            onPaste: { [weak self] item, alternate in self?.paste(item, alternate: alternate) },
            onClose: { [weak self] in self?.close() }
        )
        let host = NSHostingView(rootView: view)
        let size = CGSize(width: ClipboardView.listWidth, height: ClipboardView.height)
        let panel = ClipboardPanel(size: size)
        let bounds = CGRect(origin: .zero, size: size)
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
        panel.onKey = { [weak self] key in self?.handle(key) }
        panel.onResign = { [weak self] in self?.close() }
        return panel
    }

    private func handle(_ key: ClipboardPanel.Key) {
        switch key {
        case .up: model.move(by: -1)
        case .down: model.move(by: 1)
        case .paste(let alternate):
            if let item = model.selected { paste(item, alternate: alternate) }
        case .pasteNumber(let n):
            if let item = model.result(at: n - 1) { paste(item, alternate: false) }
        case .delete:
            if let item = model.selected, let removed = history.remove(item.id) { changed(dropping: [removed]) }
        case .backspace: model.deleteBackward()
        case .escape:
            // An open image doesn't hold Esc back: it closes the whole panel.
            if model.preview == nil, !model.query.isEmpty { model.clearQuery() } else { close() }
        case .close: close()
        case .space:
            if model.query.isEmpty, model.selected?.kind == .image { model.togglePreview() } else { model.type(" ") }
        case .text(let text): model.type(text)
        }
    }

    /// Return pastes with formatting unless plain text is preferred; ⇧Return the other way.
    private func paste(_ item: ClipItem, alternate: Bool) {
        let plain = settings.preferPlainText != alternate
        let store = store
        Paster.write(item, plain: plain, files: { store.url(for: $0) })
        watcher.ignoreCurrentChange()
        if settings.moveToTop {
            history.touch(item.id, at: Date())
            changed(dropping: [])
        }
        close()
        guard Paster.allowed else {
            log.notice("Clipboard item copied; pressing ⌘V needs access")
            if !askedForAccess {
                askedForAccess = true
                Paster.requestAccess()
            }
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(60))
            Paster.pressPaste()
        }
    }

    /// The list alone, or wider with the image pane; the panel's left edge
    /// stays unless the wider panel would leave the screen.
    private func fitPanel(animate: Bool) {
        guard let panel else { return }
        let width = ClipboardView.listWidth + (model.preview == nil ? 0 : ClipboardView.previewWidth)
        var frame = panel.frame
        guard abs(frame.width - width) > 0.5 else { return }
        frame.size.width = width
        if let visible = panel.screen?.visibleFrame, frame.maxX > visible.maxX - 12 {
            frame.origin.x = max(visible.minX + 12, visible.maxX - 12 - width)
        }
        let motion = !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        panel.setFrame(frame, display: true, animate: animate && motion && panel.isVisible)
    }

    private func center(_ panel: NSPanel, on screen: NSScreen?) {
        guard let visible = screen?.visibleFrame else {
            panel.center()
            return
        }
        let size = panel.frame.size
        // A little above the middle, as Spotlight sits.
        let y = visible.midY - size.height / 2 + visible.height * 0.08
        panel.setFrameOrigin(CGPoint(x: visible.midX - ClipboardView.listWidth / 2, y: min(y, visible.maxY - size.height - 12)))
    }
}

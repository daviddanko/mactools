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
    /// An image's text is being read; the next waits for it.
    private var readingImage = false
    private var measuring: Task<Void, Never>?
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
        measure()
    }

    public var isVisible: Bool { panel?.isVisible ?? false }

    /// How many items the history holds, for Settings.
    public var count: Int { history.items.count }

    /// How much disk the history takes, for Settings: measured in the
    /// background a moment after each change.
    public private(set) var bytes: Int64 = 0

    /// Pressing keys in other apps is allowed, so ⌘V can be pressed for you.
    public var pasteAllowed: Bool { Paster.allowed }

    public func apply(_ next: ClipboardSettings) {
        let next = next.clamped()
        settings = next
        model.preferPlainText = next.preferPlainText
        if next.enabled {
            watcher.start()
            prune()
            readNextImage()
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
        measure()
        readNextImage()
    }

    /// Sizes the history's folder a couple of seconds after the last change.
    private func measure() {
        measuring?.cancel()
        let folder = store.folder
        measuring = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            let bytes = await Task.detached(priority: .background) { ClipboardStore.size(of: folder) }.value
            self?.bytes = bytes
        }
    }

    // MARK: - Text in images

    /// Reads the newest image whose text isn't read yet, then the next, one
    /// at a time in the background; images copied before this existed are
    /// read too, newest first.
    private func readNextImage() {
        guard !readingImage, settings.enabled,
              let item = history.items.first(where: { $0.kind == .image && $0.imageText == nil && $0.imageFile != nil }),
              let name = item.imageFile else { return }
        readingImage = true
        let id = item.id
        let url = store.url(for: name)
        Task.detached(priority: .background) { [weak self] in
            let text = ImageText.recognize(at: url)
            await self?.finishReading(id, text: text)
        }
    }

    private func finishReading(_ id: UUID, text: String) {
        readingImage = false
        history.setImageText(id, text)
        store.save(history)
        model.setHistory(history)
        readNextImage()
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

    /// In text mode, letting go of the mouse copies what's selected. It
    /// goes through the responder chain to the selectable text, as ⌘C
    /// would, and isn't added to the history (it's already in there).
    private func copySelection() {
        guard model.textMode else { return }
        let before = NSPasteboard.general.changeCount
        NSApp.sendAction(#selector(NSText.copy(_:)), to: nil, from: nil)
        guard NSPasteboard.general.changeCount != before,
              NSPasteboard.general.string(forType: .string)?.isEmpty == false else { return }
        watcher.ignoreCurrentChange()
        model.showCopied()
    }

    /// Dragging selects text in text mode instead of moving the panel.
    private func toggleTextMode() {
        model.toggleTextMode()
        panel?.isMovableByWindowBackground = !model.textMode
    }

    private func close() {
        guard let panel, panel.isVisible else { return }
        panel.orderOut(nil)
        panel.isMovableByWindowBackground = true
        model.closePreview()
    }

    private func makePanel() -> ClipboardPanel {
        let view = ClipboardView(
            model: model,
            thumbnails: thumbnails,
            onAction: { [weak self] item, action in self?.perform(action, on: item) },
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
        panel.onMouseUp = { [weak self] in self?.copySelection() }
        panel.onOption = { [weak self] held in self?.model.optionHeld = held }
        panel.onRightClick = { [weak self] event in self?.showMenu(for: event) ?? false }
        return panel
    }

    private func handle(_ key: ClipboardPanel.Key) {
        switch key {
        case .up: model.move(by: -1)
        case .down: model.move(by: 1)
        case .paste(let alternate):
            if let item = model.selected { paste(item, alternate: alternate) }
        case .backspace: model.deleteBackward()
        case .deleteWord: model.deleteWord()
        case .escape:
            // An open image doesn't hold Esc back: it closes the whole panel.
            if model.textMode { toggleTextMode() } else if model.preview == nil, !model.query.isEmpty { model.clearQuery() } else { close() }
        case .textMode: toggleTextMode()
        case .close: close()
        case .space:
            if model.query.isEmpty { model.togglePreview() } else { model.type(" ") }
        case .text(let text): model.type(text)
        }
    }

    /// The menu for the row under the mouse. It's an AppKit menu rather than
    /// SwiftUI's so Delete can be red: text and icon, highlighted or not.
    private func showMenu(for event: NSEvent) -> Bool {
        guard let id = model.hoveredID, let item = model.results.first(where: { $0.id == id }),
              let view = event.window?.contentView else { return false }
        model.select(id)
        let menu = ClipMenu { [weak self] action in self?.perform(action, on: item) }
        menu.add("Paste", "doc.on.clipboard", .paste)
        if item.kind == .text { menu.add("Paste as Plain Text", "textformat", .pastePlain) }
        menu.add("Copy", "doc.on.doc", .copy)
        if item.kind == .image, let text = item.imageText, !text.isEmpty {
            menu.add("Copy Text in Image", "text.viewfinder", .copyImageText)
        }
        menu.addSeparator()
        if item.pinned {
            menu.add("Unpin", "pin.slash", .pin(false))
        } else {
            menu.add("Pin", "pin", .pin(true))
        }
        if item.link != nil { menu.add("Open Link", "safari", .openLink) }
        if item.kind == .files { menu.add("Show in Finder", "folder", .reveal) }
        menu.addSeparator()
        menu.add("Delete", "trash", .delete, color: .systemRed)
        menu.popUp(positioning: nil, at: view.convert(event.locationInWindow, from: nil), in: view)
        return true
    }

    /// A row's right-click menu, or a double-click (which pastes text as plain text).
    private func perform(_ action: ClipAction, on item: ClipItem) {
        switch action {
        case .paste: paste(item, alternate: false)
        case .pastePlain: paste(item, plain: true)
        case .copy:
            write(item, plain: settings.preferPlainText && item.kind == .text)
            close()
        case .copyImageText:
            guard let text = item.imageText, !text.isEmpty else { return }
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
            close()
        case .pin(let on):
            history.setPinned(item.id, on)
            changed(dropping: [])
        case .openLink:
            if let url = item.link { NSWorkspace.shared.open(url) }
            close()
        case .reveal:
            NSWorkspace.shared.activateFileViewerSelecting(item.paths.map { URL(fileURLWithPath: $0) })
            close()
        case .delete:
            delete(item)
        }
    }

    private func delete(_ item: ClipItem) {
        if let removed = history.remove(item.id) { changed(dropping: [removed]) }
    }

    /// Return pastes with formatting unless plain text is preferred; ⇧Return the other way.
    private func paste(_ item: ClipItem, alternate: Bool) {
        paste(item, plain: settings.preferPlainText != alternate)
    }

    /// Puts the item on the clipboard (as a copy MacTools made, so it isn't
    /// added again) and moves it up if that's set.
    private func write(_ item: ClipItem, plain: Bool) {
        let store = store
        Paster.write(item, plain: plain, files: { store.url(for: $0) })
        watcher.ignoreCurrentChange()
        if settings.moveToTop {
            history.touch(item.id, at: Date())
            changed(dropping: [])
        }
    }

    private func paste(_ item: ClipItem, plain: Bool) {
        write(item, plain: plain)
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

/// A menu whose items each run one `ClipAction`.
@MainActor
private final class ClipMenu: NSMenu {
    private let run: @MainActor (ClipAction) -> Void
    private var actions: [ClipAction] = []

    init(run: @escaping @MainActor (ClipAction) -> Void) {
        self.run = run
        super.init(title: "")
        autoenablesItems = false
    }

    required init(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func add(_ title: String, _ symbol: String, _ action: ClipAction, color: NSColor? = nil) {
        let item = NSMenuItem(title: title, action: #selector(choose(_:)), keyEquivalent: "")
        item.target = self
        item.tag = actions.count
        actions.append(action)
        var image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        if let color {
            item.attributedTitle = NSAttributedString(string: title, attributes: [
                .foregroundColor: color,
                .font: NSFont.menuFont(ofSize: 0),
            ])
            image = image?.withSymbolConfiguration(.init(paletteColors: [color]))
        }
        item.image = image
        addItem(item)
    }

    func addSeparator() {
        addItem(.separator())
    }

    @objc private func choose(_ sender: NSMenuItem) {
        run(actions[sender.tag])
    }
}

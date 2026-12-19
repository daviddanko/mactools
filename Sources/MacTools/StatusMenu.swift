import AppKit
import MacToolsCore

/// The menu bar icon's menu, built afresh each time it opens so its ticks
/// always match Settings: Capture with its shortcut, the extras to switch on
/// and off (Reverse Scrolling names the mouse it's for), a warning when a
/// permission is missing, then Settings, hiding the icon and Quit.
@MainActor
final class StatusMenu: NSObject, NSMenuDelegate {
    /// What the menu shows, read from the app each time it opens.
    struct State {
        var settings: AppSettings
        /// The mouse Reverse Scrolling applies to now, if one is connected.
        var mouse: MouseSetting?
        /// An extra is on but MacTools isn't allowed yet.
        var needsAccess: Bool
    }

    enum Extra: Int {
        case windowSwitcher, smoothScroll, reverseScroll, spaceScroll, middleClick
    }

    private let item: NSStatusItem
    private var shortcut: Shortcut
    private var problem: String?
    private let state: @MainActor () -> State
    private let onCapture: @MainActor () -> Void
    private let onSettings: @MainActor () -> Void
    private let onToggle: @MainActor (Extra) -> Void
    private let onOpenAccess: @MainActor () -> Void
    private let onHide: @MainActor () -> Void

    init(
        shortcut: Shortcut,
        shortcutProblem: String?,
        iconVisible: Bool,
        state: @escaping @MainActor () -> State,
        onCapture: @escaping @MainActor () -> Void,
        onSettings: @escaping @MainActor () -> Void,
        onToggle: @escaping @MainActor (Extra) -> Void,
        onOpenAccess: @escaping @MainActor () -> Void,
        onHide: @escaping @MainActor () -> Void
    ) {
        self.shortcut = shortcut
        self.problem = shortcutProblem
        self.state = state
        self.onCapture = onCapture
        self.onSettings = onSettings
        self.onToggle = onToggle
        self.onOpenAccess = onOpenAccess
        self.onHide = onHide
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()

        item.button?.image = LogoMark.menuBarImage()
        item.isVisible = iconVisible
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        item.menu = menu
        rebuild()
    }

    func update(shortcut: Shortcut, problem: String?) {
        self.shortcut = shortcut
        self.problem = problem
    }

    var isIconVisible: Bool {
        get { item.isVisible }
        set { item.isVisible = newValue }
    }

    nonisolated func menuNeedsUpdate(_ menu: NSMenu) {
        MainActor.assumeIsolated { self.rebuild() }
    }

    // MARK: - Building

    private func rebuild() {
        guard let menu = item.menu else { return }
        let now = state()
        let s = now.settings
        menu.removeAllItems()

        menu.addItem(captureItem())
        if let problem {
            let warning = Self.item(problem, symbol: "exclamationmark.triangle", action: nil)
            warning.isEnabled = false
            menu.addItem(warning)
        }

        menu.addItem(.separator())
        menu.addItem(.sectionHeader(title: "Extras"))
        menu.addItem(toggle("⌘Tab Shows Every Window", symbol: "rectangle.stack", on: s.windowSwitcher, extra: .windowSwitcher))
        menu.addItem(toggle("Smooth Scrolling", symbol: "scroll", on: s.smoothScroll, extra: .smoothScroll))
        if let mouse = now.mouse {
            let reverse = toggle("Reverse Scrolling", symbol: "arrow.up.arrow.down", on: mouse.reverse, extra: .reverseScroll)
            reverse.subtitle = mouse.name
            menu.addItem(reverse)
        }
        menu.addItem(toggle("⌃ + Scroll Switches Spaces", symbol: "rectangle.split.3x1", on: s.spaceScroll, extra: .spaceScroll))
        menu.addItem(toggle("Three-Finger Middle Click", symbol: "hand.tap", on: s.middleClick, extra: .middleClick))
        if now.needsAccess {
            let access = Self.item("Allow MacTools to Use Extras…", symbol: "exclamationmark.triangle.fill", action: #selector(openAccess(_:)))
            access.target = self
            access.subtitle = "Some extras are on but can't work yet."
            menu.addItem(access)
        }

        menu.addItem(.separator())
        let settings = Self.item("Settings…", symbol: "gearshape", action: #selector(openSettings(_:)))
        settings.keyEquivalent = ","
        settings.target = self
        menu.addItem(settings)
        let hide = Self.item("Hide Menu Bar Icon", symbol: "eye.slash", action: #selector(hideIcon(_:)))
        hide.target = self
        menu.addItem(hide)
        let quit = Self.item("Quit MacTools", symbol: "power", action: #selector(NSApplication.terminate(_:)))
        quit.keyEquivalent = "q"
        quit.target = NSApp
        menu.addItem(quit)
    }

    /// Capture, with the shortcut on the right as a key equivalent when it
    /// can be shown as one (a letter, digit or symbol key); otherwise in the title.
    private func captureItem() -> NSMenuItem {
        let key = KeyNames.name(for: shortcut.keyCode)
        let showsKey = key.count == 1
        let capture = Self.item(showsKey ? "Capture" : "Capture (\(shortcut.displayString))", symbol: "camera.viewfinder", action: #selector(capture(_:)))
        capture.target = self
        if showsKey {
            capture.keyEquivalent = key.lowercased()
            capture.keyEquivalentModifierMask = Self.flags(shortcut.modifiers)
        }
        return capture
    }

    private func toggle(_ title: String, symbol: String, on: Bool, extra: Extra) -> NSMenuItem {
        let toggle = Self.item(title, symbol: symbol, action: #selector(toggleExtra(_:)))
        toggle.target = self
        toggle.state = on ? .on : .off
        toggle.tag = extra.rawValue
        return toggle
    }

    private static func item(_ title: String, symbol: String, action: Selector?) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        return item
    }

    private static func flags(_ modifiers: ShortcutModifiers) -> NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        if modifiers.contains(.command) { flags.insert(.command) }
        if modifiers.contains(.control) { flags.insert(.control) }
        if modifiers.contains(.option) { flags.insert(.option) }
        if modifiers.contains(.shift) { flags.insert(.shift) }
        return flags
    }

    // MARK: - Actions

    @objc private func capture(_ sender: NSMenuItem) {
        let onCapture = self.onCapture
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(300))
            onCapture()
        }
    }

    @objc private func toggleExtra(_ sender: NSMenuItem) {
        guard let extra = Extra(rawValue: sender.tag) else { return }
        onToggle(extra)
    }

    @objc private func openAccess(_ sender: NSMenuItem) {
        onOpenAccess()
    }

    @objc private func openSettings(_ sender: NSMenuItem) {
        let onSettings = self.onSettings
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(150))
            onSettings()
        }
    }

    @objc private func hideIcon(_ sender: NSMenuItem) {
        let shortcut = self.shortcut
        let onHide = self.onHide
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(200))
            let alert = NSAlert()
            alert.messageText = "Hide the menu bar icon?"
            alert.informativeText = "MacTools keeps running and \(shortcut.displayString) still works. To bring the icon back, open MacTools again from Applications or Spotlight, or turn it on in Settings → General."
            alert.addButton(withTitle: "Hide")
            alert.addButton(withTitle: "Cancel")
            NSApp.activate()
            let response = alert.runModal()
            NSApp.hide(nil)
            guard response == .alertFirstButtonReturn, let self else { return }
            self.isIconVisible = false
            onHide()
        }
    }
}

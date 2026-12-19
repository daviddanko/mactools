import AppKit
import MacToolsCore

/// The menu bar icon's menu, kept to the minimum: Capture with its shortcut,
/// Settings and Quit. Everything to adjust is in Settings. A warning line
/// shows only while the capture shortcut can't be used.
@MainActor
final class StatusMenu: NSObject {
    private let item: NSStatusItem
    private let onCapture: @MainActor () -> Void
    private let onSettings: @MainActor () -> Void
    private let captureItem: NSMenuItem
    private let problemItem: NSMenuItem

    init(
        shortcut: Shortcut,
        shortcutProblem: String?,
        iconVisible: Bool,
        onCapture: @escaping @MainActor () -> Void,
        onSettings: @escaping @MainActor () -> Void
    ) {
        self.onCapture = onCapture
        self.onSettings = onSettings
        captureItem = Self.item("Capture", symbol: "camera.viewfinder", action: nil)
        problemItem = Self.item("", symbol: "exclamationmark.triangle", action: nil)
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()

        item.button?.image = LogoMark.menuBarImage()
        item.isVisible = iconVisible

        let menu = NSMenu()
        menu.autoenablesItems = false
        captureItem.action = #selector(capture(_:))
        captureItem.target = self
        menu.addItem(captureItem)
        problemItem.isEnabled = false
        menu.addItem(problemItem)
        menu.addItem(.separator())
        let settings = Self.item("Settings…", symbol: "gearshape", action: #selector(openSettings(_:)))
        settings.keyEquivalent = ","
        settings.target = self
        menu.addItem(settings)
        let quit = Self.item("Quit MacTools", symbol: "power", action: #selector(NSApplication.terminate(_:)))
        quit.keyEquivalent = "q"
        quit.target = NSApp
        menu.addItem(quit)
        item.menu = menu
        update(shortcut: shortcut, problem: shortcutProblem)
    }

    /// Shows the shortcut on the right as a key equivalent when it can be one
    /// (a letter, digit or symbol key), otherwise in the title.
    func update(shortcut: Shortcut, problem: String?) {
        let key = KeyNames.name(for: shortcut.keyCode)
        if key.count == 1 {
            captureItem.title = "Capture"
            captureItem.keyEquivalent = key.lowercased()
            captureItem.keyEquivalentModifierMask = Self.flags(shortcut.modifiers)
        } else {
            captureItem.title = "Capture (\(shortcut.displayString))"
            captureItem.keyEquivalent = ""
        }
        problemItem.title = problem ?? ""
        problemItem.isHidden = problem == nil
    }

    var isIconVisible: Bool {
        get { item.isVisible }
        set { item.isVisible = newValue }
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

    @objc private func capture(_ sender: NSMenuItem) {
        let onCapture = self.onCapture
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(300))
            onCapture()
        }
    }

    @objc private func openSettings(_ sender: NSMenuItem) {
        let onSettings = self.onSettings
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(150))
            onSettings()
        }
    }
}

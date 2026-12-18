import AppKit
import MacToolsCore

@MainActor
final class StatusMenu: NSObject {
    private let item: NSStatusItem
    private var shortcut: Shortcut
    private let onCapture: @MainActor () -> Void
    private let onSettings: @MainActor () -> Void
    private let onHide: @MainActor () -> Void
    private let captureItem: NSMenuItem
    private let problemItem: NSMenuItem

    init(
        build: BuildInfo,
        shortcut: Shortcut,
        shortcutProblem: String?,
        iconVisible: Bool,
        onCapture: @escaping @MainActor () -> Void,
        onSettings: @escaping @MainActor () -> Void,
        onHide: @escaping @MainActor () -> Void
    ) {
        self.shortcut = shortcut
        self.onCapture = onCapture
        self.onSettings = onSettings
        self.onHide = onHide
        captureItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        problemItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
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
        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(openSettings(_:)), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)
        let hide = NSMenuItem(title: "Hide Menu Bar Icon", action: #selector(hideIcon(_:)), keyEquivalent: "")
        hide.target = self
        menu.addItem(hide)
        menu.addItem(.separator())
        let version = NSMenuItem(title: "MacTools \(build.displayString)", action: nil, keyEquivalent: "")
        version.isEnabled = false
        menu.addItem(version)
        let quit = NSMenuItem(title: "Quit MacTools", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        menu.addItem(quit)
        item.menu = menu
        update(shortcut: shortcut, problem: shortcutProblem)
    }

    func update(shortcut: Shortcut, problem: String?) {
        self.shortcut = shortcut
        captureItem.title = "Capture \(shortcut.displayString)"
        problemItem.title = problem ?? ""
        problemItem.isHidden = problem == nil
    }

    @objc private func openSettings(_ sender: NSMenuItem) {
        let onSettings = self.onSettings
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(150))
            onSettings()
        }
    }

    var isIconVisible: Bool {
        get { item.isVisible }
        set { item.isVisible = newValue }
    }

    @objc private func capture(_ sender: NSMenuItem) {
        let onCapture = self.onCapture
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(300))
            onCapture()
        }
    }

    @objc private func hideIcon(_ sender: NSMenuItem) {
        let shortcut = self.shortcut
        let onHide = self.onHide
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(200))
            let alert = NSAlert()
            alert.messageText = "Hide the menu bar icon?"
            alert.informativeText = "MacTools keeps running and \(shortcut.displayString) still works. To bring the icon back, open MacTools again from Applications or Spotlight."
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

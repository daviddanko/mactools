import AppKit
import CaptureAPI
import CarbonHotkey
import Clipboard
import MacToolsCore
import Gestures
import NotchPreview
import ScreenCaptureKitCapture
import SettingsWindow
import StandardTools
import ToolAPI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private static let screenRecordingPane = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!

    private let log = Log.logger("app")
    private(set) var settings = AppSettings.defaults
    private var flow: CaptureFlow?
    private var capturer: ScreenCaptureKitCapturer?
    private var settingsWindow: SettingsWindowController?
    private let installCleanup = InstallCleanup()
    private let hotkeys = CarbonHotkeyRegistrar(number: 1)
    private let clipboardHotkey = CarbonHotkeyRegistrar(number: 2)
    private var clipboard: ClipboardController?
    private var statusMenu: StatusMenu?
    private let settingsSlot = SettingsSlot.app(store: UserDefaultsSettingsStore())
    private var permissionGuide: PermissionGuideController?
    private let input = InputTap()
    private let mice = MouseWatcher()

    func applicationDidFinishLaunching(_ notification: Notification) {
        let me = ProcessInfo.processInfo.processIdentifier
        let others = NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "")
            .filter { $0.processIdentifier != me && !$0.isTerminated }
            .map(\.processIdentifier)
        if !others.isEmpty {
            log.notice("Waiting for \(others.count, privacy: .public) other copy to quit")
            Task { @MainActor [weak self] in
                var waited = 0
                while others.contains(where: { NSRunningApplication(processIdentifier: $0)?.isTerminated == false }), waited < 50 {
                    try? await Task.sleep(for: .milliseconds(100))
                    waited += 1
                }
                self?.start()
            }
            return
        }
        start()
    }

    private func start() {
        NSApp.mainMenu = MainMenu.make()
        let build = BuildInfo.current
        log.notice("MacTools \(build.displayString, privacy: .public) starting")
        settings = settingsSlot.load(AppSettings.self).clamped()

        let capturer = ScreenCaptureKitCapturer(excludingBundleID: Bundle.main.bundleIdentifier ?? "io.github.daviddanko.mactools")
        let flow = CaptureFlow(
            capturer: capturer,
            presenter: NotchPresenter(),
            tools: try! ToolRegistry([BrushTool(), ArrowTool(), RectangleTool(), RedactTool()]),
            settings: { [weak self] in self?.settings ?? .defaults },
            editorSlot: SettingsSlot.editor(store: UserDefaultsSettingsStore()),
            openSettings: { _ = NSWorkspace.shared.open(Self.screenRecordingPane) }
        )
        self.flow = flow
        self.capturer = capturer

        let problem = registerShortcut(settings.shortcut, flow: flow)
        statusMenu = StatusMenu(
            shortcut: settings.shortcut,
            shortcutProblem: problem,
            iconVisible: settings.showMenuBarIcon,
            onCapture: { [weak flow] in flow?.shortcutPressed() },
            onSettings: { [weak self] in self?.showSettings() }
        )
        let settingsWindow = SettingsWindowController(model: SettingsModel(host: self, loginItem: SystemLoginItem(), build: build))
        settingsWindow.othersOpen = { [weak flow, weak self] in (flow?.isEditorOpen ?? false) || (self?.permissionGuide?.isVisible ?? false) }
        flow.othersOpen = { [weak settingsWindow] in settingsWindow?.isVisible ?? false }
        self.settingsWindow = settingsWindow
        let guide = PermissionGuideController(
            isAllowed: { [weak self] in self?.screenRecordingAllowed ?? false },
            openSettings: { [weak self] in self?.openScreenRecordingSettings() },
            relaunch: { [weak self] in self?.relaunch() }
        )
        guide.othersOpen = { [weak flow, weak settingsWindow] in (flow?.isEditorOpen ?? false) || (settingsWindow?.isVisible ?? false) }
        self.permissionGuide = guide
        installCleanup.run { [weak self] in
            guard let self, !self.screenRecordingAllowed else { return }
            guide.show()
        }
        clipboard = ClipboardController(settings: settings.clipboard)
        registerClipboardShortcut()
        mice.onChange = { [weak self] in self?.miceChanged() }
        mice.start()
        input.apply(features(settings), prompt: false)
        if !settings.showMenuBarIcon {
            log.notice("Menu bar icon hidden; open MacTools again to show it")
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        clipboard?.saveNow()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !settings.showMenuBarIcon {
            statusMenu?.isIconVisible = true
            setMenuBarIconShown(true)
        }
        showSettings()
        return false
    }

    /// A mouse came or went: remember a new one, and scroll the way the one
    /// in use now is set to.
    private func miceChanged() {
        let next = settings.remembering(mice.connected.map { (id: $0.id, name: $0.name) })
        if next != settings {
            settings = next
            settingsSlot.save(next)
        }
        input.apply(features(settings), prompt: false)
        settingsWindow?.refresh()
    }

    private func showSettings() {
        settingsWindow?.show()
    }

    private func setMenuBarIconShown(_ shown: Bool) {
        settings.showMenuBarIcon = shown
        settingsSlot.save(settings)
        log.notice("Menu bar icon \(shown ? "shown" : "hidden", privacy: .public)")
    }

    @discardableResult
    private func registerShortcut(_ shortcut: Shortcut, flow: CaptureFlow) -> String? {
        do {
            try hotkeys.register(shortcut) { [weak flow] in
                flow?.shortcutPressed()
            }
            log.notice("Shortcut \(shortcut.displayString, privacy: .public) registered")
            return nil
        } catch {
            let message = Self.message(for: error, shortcut: shortcut)
            log.error("\(message, privacy: .public)")
            return message
        }
    }

    /// ⇧⌘V (or the shortcut set) while the clipboard history is on.
    @discardableResult
    private func registerClipboardShortcut() -> ShortcutProblem? {
        let clip = settings.clipboard
        guard clip.enabled else {
            clipboardHotkey.unregister()
            return nil
        }
        do {
            try clipboardHotkey.register(clip.shortcut) { [weak self] in self?.clipboard?.toggle() }
            log.notice("Clipboard shortcut \(clip.shortcut.displayString, privacy: .public) registered")
            return nil
        } catch {
            log.error("Clipboard: \(Self.message(for: error, shortcut: clip.shortcut), privacy: .public)")
            return Self.problem(error)
        }
    }

    static func problem(_ error: Error) -> ShortcutProblem {
        switch error as? HotkeyError {
        case .alreadyInUse: .inUse
        case .invalidShortcut: .invalid
        default: .failed
        }
    }

    static func message(for error: Error, shortcut: Shortcut) -> String {
        switch error as? HotkeyError {
        case .alreadyInUse:
            return "Shortcut \(shortcut.displayString) unavailable: already used by another app"
        case .invalidShortcut:
            return "Shortcut \(shortcut.displayString) needs ⌘, ⌃ or ⌥"
        case .failed(let status):
            return "Shortcut \(shortcut.displayString) unavailable (error \(status))"
        case nil:
            return "Shortcut \(shortcut.displayString) unavailable"
        }
    }
}

extension AppDelegate: SettingsHost {
    func apply(_ settings: AppSettings) {
        let previous = self.settings
        let next = settings.clamped()
        self.settings = next
        settingsSlot.save(next)
        statusMenu?.isIconVisible = next.showMenuBarIcon
        if previous.frost != next.frost { log.notice("Frost \(next.frost, privacy: .public)") }
        if previous.previewSeconds != next.previewSeconds { log.notice("Preview \(next.previewSeconds, privacy: .public) s") }
        if previous.showMenuBarIcon != next.showMenuBarIcon { log.notice("Menu bar icon \(next.showMenuBarIcon ? "shown" : "hidden", privacy: .public)") }
        if features(previous) != features(next) {
            let reverse = features(next).reversedMice.sorted().joined(separator: " ")
            log.notice("Extras: middle click \(next.middleClick, privacy: .public), Spaces scroll \(next.spaceScroll, privacy: .public), switcher \(next.windowSwitcher, privacy: .public), smooth scroll \(next.smoothScroll, privacy: .public), speed \(next.scrollSpeed, privacy: .public), reverse \(reverse, privacy: .public)")
            input.apply(features(next), prompt: true)
        }
        if previous.clipboard != next.clipboard {
            let c = next.clipboard
            log.notice("Clipboard: on \(c.enabled, privacy: .public), to top \(c.moveToTop, privacy: .public), plain \(c.preferPlainText, privacy: .public), keep \(c.keepMonths, privacy: .public) months")
            clipboard?.apply(c)
            if previous.clipboard.enabled != c.enabled { registerClipboardShortcut() }
        }
        if previous.launchAtLogin != next.launchAtLogin { log.notice("Launch at login \(next.launchAtLogin ? "on" : "off", privacy: .public)") }
    }

    func suspendShortcut(_ kind: ShortcutKind) {
        switch kind {
        case .capture: hotkeys.unregister()
        case .clipboard: clipboardHotkey.unregister()
        }
        log.notice("Shortcut paused while recording")
    }

    func resumeShortcut(_ kind: ShortcutKind) {
        switch kind {
        case .capture:
            guard let flow else { return }
            let problem = registerShortcut(settings.shortcut, flow: flow)
            statusMenu?.update(shortcut: settings.shortcut, problem: problem)
        case .clipboard:
            registerClipboardShortcut()
        }
    }

    func setShortcut(_ shortcut: Shortcut, for kind: ShortcutKind) -> ShortcutProblem? {
        if kind == .clipboard {
            do {
                try clipboardHotkey.register(shortcut) { [weak self] in self?.clipboard?.toggle() }
                log.notice("Clipboard shortcut \(shortcut.displayString, privacy: .public) registered")
                return nil
            } catch {
                log.error("Clipboard: \(Self.message(for: error, shortcut: shortcut), privacy: .public)")
                resumeShortcut(.clipboard)
                return Self.problem(error)
            }
        }
        guard let flow else { return .failed }
        do {
            try hotkeys.register(shortcut) { [weak flow] in
                flow?.shortcutPressed()
            }
            log.notice("Shortcut \(shortcut.displayString, privacy: .public) registered")
            statusMenu?.update(shortcut: shortcut, problem: nil)
            return nil
        } catch {
            log.error("\(Self.message(for: error, shortcut: shortcut), privacy: .public)")
            resumeShortcut(.capture)
            return Self.problem(error)
        }
    }

    var screenRecordingAllowed: Bool {
        capturer?.permission == .granted
    }

    func openScreenRecordingSettings() {
        capturer?.requestPermissionOnce()
        _ = NSWorkspace.shared.open(Self.screenRecordingPane)
    }

    func relaunch() {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        log.notice("Relaunching")
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration) { _, error in
            let failed = error != nil
            Task { @MainActor in
                if failed {
                    Log.logger("app").error("Relaunch failed")
                    return
                }
                NSApp.terminate(nil)
            }
        }
    }

    var accessibilityAllowed: Bool {
        input.isInstalled || (!AccessibilityAccess.usesProtectionOverride && AccessibilityAccess.granted)
    }

    func openAccessibilitySettings() {
        _ = NSWorkspace.shared.open(AccessibilityAccess.settingsPane)
    }

    var connectedMice: [String] {
        mice.connected.map(\.id)
    }

    var clipboardCount: Int {
        clipboard?.count ?? 0
    }

    var clipboardBytes: Int64 {
        clipboard?.bytes ?? 0
    }

    func clearClipboardHistory() {
        clipboard?.clear()
    }

    var pasteAllowed: Bool {
        clipboard?.pasteAllowed ?? true
    }

    func features(_ s: AppSettings) -> InputTap.Features {
        InputTap.Features(
            middleClick: s.middleClick,
            spaceScroll: s.spaceScroll,
            windowSwitcher: s.windowSwitcher,
            smoothScroll: s.smoothScroll,
            finderCut: s.finderCut,
            sideButtons: s.sideButtons,
            snapHalves: s.snapHalves,
            snapAssist: s.snapAssist,
            snapKeys: s.snapKeys,
            reversedMice: s.reversedMice(connected: connectedMice),
            reverseUnknown: s.reversesScroll(connected: connectedMice),
            scrollSpeed: s.scrollSpeed
        )
    }
}

import AppKit
import MacToolsCore

/// Settings and the screen recording guide: a titled window whose title bar
/// is see-through and holds only macOS's own window buttons, over a page that
/// fills the window, as System Settings does. It follows Light or Dark Mode.
@MainActor
final class SettingsPanel: NSWindow {
    var model: SettingsModel?
    var onClose: (@MainActor () -> Void)?

    init(size: CGSize) {
        // Only closable: the yellow and green buttons show dimmed.
        super.init(contentRect: CGRect(origin: .zero, size: size), styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        titlebarSeparatorStyle = .none
        // An empty unified toolbar makes the title bar 52 pt tall, so the
        // buttons sit in the middle of the page's 52 pt header.
        toolbar = NSToolbar(identifier: "MacToolsSettings")
        toolbarStyle = .unified
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isMovableByWindowBackground = true
        isReleasedWhenClosed = false
        animationBehavior = .none
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
    }

    /// The red button, File → Close and ⌘W all go through the controller,
    /// which hides the window instead of closing it.
    override func performClose(_ sender: Any?) {
        onClose?()
    }

    /// The red button can come here without going through performClose.
    override func close() {
        guard let onClose else {
            super.close()
            return
        }
        onClose()
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    static func isCommandOnly(_ flags: NSEvent.ModifierFlags) -> Bool {
        flags.intersection([.command, .option, .control, .shift]) == .command
    }

    static func modifiers(_ flags: NSEvent.ModifierFlags) -> ShortcutModifiers {
        var result: ShortcutModifiers = []
        if flags.contains(.command) { result.insert(.command) }
        if flags.contains(.control) { result.insert(.control) }
        if flags.contains(.option) { result.insert(.option) }
        if flags.contains(.shift) { result.insert(.shift) }
        return result
    }

    override func sendEvent(_ event: NSEvent) {
        if let model, model.isRecording {
            switch event.type {
            case .keyDown:
                model.record(keyCode: event.keyCode, modifiers: Self.modifiers(event.modifierFlags), isModifierKey: false)
                return
            case .leftMouseDown, .rightMouseDown:
                model.cancelRecording()
            default:
                break
            }
        }
        super.sendEvent(event)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if let model, model.isRecording, event.type == .keyDown {
            model.record(keyCode: event.keyCode, modifiers: Self.modifiers(event.modifierFlags), isModifierKey: false)
            return true
        }
        if Self.isCommandOnly(event.modifierFlags) {
            switch event.charactersIgnoringModifiers?.lowercased() {
            case "w":
                onClose?()
                return true
            case "q":
                // While Settings is open MacTools is a Dock app in front, so
                // ⌘Q quits it, as in any other app.
                NSApp.terminate(nil)
                return true
            default:
                break
            }
        }
        return super.performKeyEquivalent(with: event)
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == ShortcutRecorder.escapeKeyCode {
            onClose?()
            return
        }
        super.keyDown(with: event)
    }

    override func cancelOperation(_ sender: Any?) {
        if model?.isRecording == true {
            model?.cancelRecording()
            return
        }
        onClose?()
    }

    override func resignKey() {
        super.resignKey()
        model?.cancelRecording()
    }
}

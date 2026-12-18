import AppKit
import MacToolsCore

@MainActor
final class SettingsPanel: NSWindow {
    var model: SettingsModel?
    var onClose: (@MainActor () -> Void)?

    init(size: CGSize) {
        super.init(contentRect: CGRect(origin: .zero, size: size), styleMask: [.borderless], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isMovableByWindowBackground = true
        isReleasedWhenClosed = false
        animationBehavior = .none
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        appearance = NSAppearance(named: .darkAqua)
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
        if Self.isCommandOnly(event.modifierFlags), event.charactersIgnoringModifiers?.lowercased() == "w" {
            onClose?()
            return true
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

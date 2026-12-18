import AppKit

@MainActor
final class EditorWindow: NSWindow {
    var onCommand: (@MainActor (EditorCommand) -> Bool)?
    var onOptionChanged: (@MainActor (Bool) -> Void)?
    var onResignKey: (@MainActor () -> Void)?

    init(frame: CGRect) {
        super.init(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .floating
        isMovableByWindowBackground = true
        collectionBehavior = [.fullScreenAuxiliary, .moveToActiveSpace]
        animationBehavior = .none
        isReleasedWhenClosed = false
        appearance = NSAppearance(named: .darkAqua)
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .flagsChanged {
            onOptionChanged?(event.modifierFlags.contains(.option))
        }
        super.sendEvent(event)
    }

    override func resignKey() {
        super.resignKey()
        onResignKey?()
    }

    static func isCommandOnly(_ flags: NSEvent.ModifierFlags) -> Bool {
        flags.intersection([.command, .option, .control, .shift]) == .command
    }

    static func routesCommands(sheet: NSWindow?) -> Bool {
        sheet == nil
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard Self.routesCommands(sheet: attachedSheet) else {
            return super.performKeyEquivalent(with: event)
        }
        if let text = firstResponder as? NSTextView, Self.isCommandOnly(event.modifierFlags) {
            switch event.charactersIgnoringModifiers?.lowercased() {
            case "v":
                text.pasteAsPlainText(nil)
                return true
            case "x":
                text.cut(nil)
                return true
            case "a":
                text.selectAll(nil)
                return true
            default:
                break
            }
        }
        if event.modifierFlags.contains(.command), let command = Self.command(for: event), onCommand?(command) == true {
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    override func keyDown(with event: NSEvent) {
        guard Self.routesCommands(sheet: attachedSheet) else {
            super.keyDown(with: event)
            return
        }
        if let command = Self.command(for: event), onCommand?(command) == true {
            return
        }
        super.keyDown(with: event)
    }

    override func cancelOperation(_ sender: Any?) {
        guard Self.routesCommands(sheet: attachedSheet) else { return }
        _ = onCommand?(.escape)
    }

    static func command(for event: NSEvent) -> EditorCommand? {
        let flags = event.modifierFlags
        return EditorKeys.command(
            characters: event.charactersIgnoringModifiers ?? "",
            keyCode: event.keyCode,
            command: flags.contains(.command),
            shift: flags.contains(.shift),
            option: flags.contains(.option),
            control: flags.contains(.control)
        )
    }
}

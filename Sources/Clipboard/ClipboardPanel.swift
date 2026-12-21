import AppKit

/// A panel that takes the keyboard without making MacTools the active app:
/// the app you were in stays in front, so ⌘V lands there once the panel
/// goes. Keys are read here rather than by a text field: arrows move,
/// Return pastes, letters search.
@MainActor
final class ClipboardPanel: NSPanel {
    enum Key: Equatable {
        case up, down, paste(alternate: Bool), backspace, deleteWord
        case escape, close, space, deleteHovered, text(String)
    }

    var onKey: (@MainActor (Key) -> Void)?
    /// A right-click (or Control-click) in the panel; true if a menu was shown.
    var onRightClick: (@MainActor (NSEvent) -> Bool)?
    var onResign: (@MainActor () -> Void)?

    init(size: CGSize) {
        super.init(contentRect: CGRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = .floating
        isFloatingPanel = true
        hidesOnDeactivate = false
        isMovableByWindowBackground = true
        isReleasedWhenClosed = false
        animationBehavior = .none
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .transient]
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    /// Maps a key press to what it does in the panel, or nil to pass it on.
    static func key(keyCode: UInt16, flags: NSEvent.ModifierFlags, characters: String?) -> Key? {
        let mods = flags.intersection([.command, .option, .control, .shift])
        switch keyCode {
        case 126: return .up
        case 125: return .down
        case 36, 76: return .paste(alternate: mods.contains(.shift))
        case 53: return .escape
        case 51: return mods.contains(.command) || mods.contains(.option) ? .deleteWord : .backspace
        default: break
        }
        if mods.contains(.command) {
            if keyCode == 49 { return .deleteHovered }
            guard let c = characters?.lowercased() else { return nil }
            if c == "w" || c == "," { return .close }
            return nil
        }
        if mods.contains(.control) { return nil }
        guard let characters, !characters.isEmpty,
              characters.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) && !(0xF700...0xF8FF).contains($0.value) }) else { return nil }
        return characters == " " ? .space : .text(characters)
    }

    override func sendEvent(_ event: NSEvent) {
        let rightClick = event.type == .rightMouseDown
            || (event.type == .leftMouseDown && event.modifierFlags.contains(.control))
        if rightClick, onRightClick?(event) == true { return }
        if event.type == .keyDown, let key = Self.key(keyCode: event.keyCode, flags: event.modifierFlags, characters: event.characters) {
            onKey?(key)
            return
        }
        super.sendEvent(event)
    }

    override func resignKey() {
        super.resignKey()
        onResign?()
    }
}

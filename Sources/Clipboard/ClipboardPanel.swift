import AppKit

/// A panel that takes the keyboard without making MacTools the active app:
/// the app you were in stays in front, so ⌘V lands there once the panel
/// goes. Keys are read here rather than by a text field: arrows move,
/// Return pastes, letters search.
@MainActor
final class ClipboardPanel: NSPanel {
    enum Key: Equatable {
        case up, down, paste(alternate: Bool), backspace, deleteWord, textMode
        case escape, close, space, text(String)
    }

    var onKey: (@MainActor (Key) -> Void)?
    /// Option went down or up.
    var onOption: (@MainActor (Bool) -> Void)?
    /// A right-click (or Control-click) in the panel; true if a menu was shown.
    var onRightClick: (@MainActor (NSEvent) -> Bool)?
    /// A click or drag in the panel has ended.
    var onMouseUp: (@MainActor () -> Void)?
    var onResign: (@MainActor () -> Void)?

    /// Option went down with nothing else held, and no key or click since.
    private var optionAlone = false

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
        switch event.type {
        case .flagsChanged:
            // A tap of Option on its own (down and up, nothing in between)
            // switches text mode, so ⌥⌫ and ⌥-clicks don't.
            let mods = event.modifierFlags.intersection([.command, .option, .control, .shift])
            onOption?(mods.contains(.option))
            if mods == .option {
                optionAlone = true
            } else {
                if mods.isEmpty, optionAlone { onKey?(.textMode) }
                optionAlone = false
            }
        case .keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel:
            optionAlone = false
        default: break
        }
        if event.type == .keyDown, let key = Self.key(keyCode: event.keyCode, flags: event.modifierFlags, characters: event.characters) {
            onKey?(key)
            return
        }
        super.sendEvent(event)
        // A text selection may follow the drag in its own loop, so the
        // mouse-up never comes through here: mouse-down returns after it.
        if event.type == .leftMouseDown || event.type == .leftMouseUp { onMouseUp?() }
    }

    override func resignKey() {
        super.resignKey()
        onResign?()
    }
}

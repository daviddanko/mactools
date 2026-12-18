import CoreGraphics
import Foundation

/// Events MacTools posts itself. They carry a tag so MacTools's own event tap lets
/// them through untouched.
enum Synth {
    static let tag: Int64 = 0x436C_6970 // "Clip"

    static func middleClick() {
        let location = CGEvent(source: nil)?.location ?? .zero
        for type in [CGEventType.otherMouseDown, .otherMouseUp] {
            guard let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: location, mouseButton: .center) else { continue }
            event.setIntegerValueField(.eventSourceUserData, value: tag)
            event.post(tap: .cghidEventTap)
        }
    }

    /// Key down, a short hold, key up: the 15 ms hold the Hammerspoon script used,
    /// which the Spaces switch needs to register.
    @MainActor
    static func keyStroke(_ keyCode: CGKeyCode, flags: CGEventFlags, hold: TimeInterval = 0) {
        guard let down = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: true),
              let up = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: false) else { return }
        for event in [down, up] {
            event.flags = flags
            event.setIntegerValueField(.eventSourceUserData, value: tag)
        }
        down.post(tap: .cghidEventTap)
        if hold > 0 {
            nonisolated(unsafe) let up = up
            DispatchQueue.main.asyncAfter(deadline: .now() + hold) { up.post(tap: .cghidEventTap) }
        } else {
            up.post(tap: .cghidEventTap)
        }
    }
}

enum KeyCode {
    static let tab: CGKeyCode = 48
    static let escape: CGKeyCode = 53
    static let returnKey: CGKeyCode = 36
    static let left: CGKeyCode = 123
    static let right: CGKeyCode = 124
}

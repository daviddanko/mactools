import AppKit
import ApplicationServices
import CoreGraphics

/// ⌘X in Finder, as on Windows: the selected files are copied (MacTools
/// presses ⌘C for Finder) and remembered as cut; the next ⌘V in Finder
/// becomes ⌥⌘V, Finder's own Move Item Here. Anything copied in between
/// cancels the cut, and ⌘X while typing (renaming a file, the search
/// field) cuts text as usual.
@MainActor
final class FinderCut {
    static let finder = "com.apple.finder"
    /// The pasteboard's change count right after the cut; nil when nothing is cut.
    private var cutChange: Int?

    /// True when the key press was ⌘X or a ⌘V that moves, and is swallowed.
    func handle(_ event: CGEvent, flags: CGEventFlags) -> Bool {
        guard flags == .maskCommand else { return false }
        let key = CGKeyCode(event.getIntegerValueField(.keyboardEventKeycode))
        guard key == KeyCode.x || key == KeyCode.v,
              let app = NSWorkspace.shared.frontmostApplication, app.bundleIdentifier == Self.finder,
              !Self.typing(in: app.processIdentifier) else { return false }
        if key == KeyCode.x {
            if event.getIntegerValueField(.keyboardEventAutorepeat) == 0 { cut() }
            return true
        }
        guard let cut = cutChange else { return false }
        cutChange = nil
        guard cut == NSPasteboard.general.changeCount else { return false }
        Synth.keyStroke(KeyCode.v, flags: [.maskCommand, .maskAlternate])
        return true
    }

    /// Presses ⌘C for Finder and notes the pasteboard once Finder has
    /// written the files to it; nothing is cut if no file was selected.
    private func cut() {
        cutChange = nil
        let before = NSPasteboard.general.changeCount
        Synth.keyStroke(KeyCode.c, flags: .maskCommand)
        Task { @MainActor [weak self] in
            for _ in 0..<20 {
                try? await Task.sleep(for: .milliseconds(25))
                let pasteboard = NSPasteboard.general
                guard pasteboard.changeCount != before else { continue }
                if pasteboard.canReadObject(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) {
                    self?.cutChange = pasteboard.changeCount
                }
                return
            }
        }
    }

    /// Whether Finder's focus is in a text field. A Finder too busy to answer
    /// counts as typing, so the key goes to it unchanged.
    static func typing(in pid: pid_t) -> Bool {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.15)
        var value: CFTypeRef?
        switch AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &value) {
        case .success: break
        case .noValue, .attributeUnsupported: return false
        default: return true
        }
        guard let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return false }
        let element = unsafeBitCast(value, to: AXUIElement.self)
        var role: CFTypeRef?
        AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &role)
        return ["AXTextField", "AXTextArea", "AXComboBox", "AXSearchField"].contains(role as? String ?? "")
    }
}

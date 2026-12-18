import Foundation
import Testing
@testable import MacToolsCore

@Suite struct ShortcutTests {
    @Test func defaultIsCommandShift2() {
        #expect(Shortcut.defaultCapture.displayString == "⇧⌘2")
    }

    @Test func modifierOrderFollowsApple() {
        #expect(Shortcut(keyCode: 19, modifiers: [.command, .option, .control, .shift]).displayString == "⌃⌥⇧⌘2")
    }

    @Test func needsCommandControlOrOption() {
        #expect(Shortcut(keyCode: 19, modifiers: [.shift]).isValid == false)
        #expect(Shortcut(keyCode: 19, modifiers: []).isValid == false)
        #expect(Shortcut(keyCode: 19, modifiers: [.option, .shift]).isValid)
        #expect(Shortcut(keyCode: 19, modifiers: [.control]).isValid)
    }

    @Test func keyNames() {
        #expect(KeyNames.name(for: 0) == "A")
        #expect(KeyNames.name(for: 49) == "Space")
        #expect(KeyNames.name(for: 122) == "F1")
        #expect(KeyNames.name(for: 999) == "Key 999")
    }

    @Test func codableRoundTrip() throws {
        let s = Shortcut(keyCode: 21, modifiers: [.control, .option])
        #expect(try JSONDecoder().decode(Shortcut.self, from: JSONEncoder().encode(s)) == s)
    }
}

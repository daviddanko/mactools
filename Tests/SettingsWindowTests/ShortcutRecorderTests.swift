import MacToolsCore
import Testing
@testable import SettingsWindow

@Suite struct ShortcutRecorderTests {
    @Test func outcomes() {
        #expect(ShortcutRecorder.outcome(keyCode: 53, modifiers: [], isModifierKey: false) == .cancel)
        #expect(ShortcutRecorder.outcome(keyCode: 56, modifiers: [.shift], isModifierKey: true) == .ignore)
        #expect(ShortcutRecorder.outcome(keyCode: 19, modifiers: [.shift], isModifierKey: false) == .rejected)
        #expect(ShortcutRecorder.outcome(keyCode: 19, modifiers: [.command, .shift], isModifierKey: false) == .candidate(.defaultCapture))
        #expect(ShortcutRecorder.outcome(keyCode: 53, modifiers: [.command], isModifierKey: false) == .candidate(Shortcut(keyCode: 53, modifiers: [.command])))
    }
}

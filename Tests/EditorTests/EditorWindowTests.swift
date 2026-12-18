import AppKit
import Testing
@testable import Editor

@Suite struct EditorWindowTests {
    @Test @MainActor func commandsWaitWhileASheetIsUp() {
        #expect(EditorWindow.routesCommands(sheet: nil))
        #expect(!EditorWindow.routesCommands(sheet: NSWindow()))
    }

    @Test @MainActor func capsLockDoesNotBlockCommandKeys() {
        #expect(EditorWindow.isCommandOnly([.command]))
        #expect(EditorWindow.isCommandOnly([.command, .capsLock]))
        #expect(EditorWindow.isCommandOnly([.command, .function, .numericPad]))
        #expect(!EditorWindow.isCommandOnly([.command, .shift]))
        #expect(!EditorWindow.isCommandOnly([.command, .option]))
        #expect(!EditorWindow.isCommandOnly([.capsLock]))
    }
}

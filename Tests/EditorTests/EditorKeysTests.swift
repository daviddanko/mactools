import MacToolsCore
import Testing
@testable import Editor

@Suite struct EditorKeysTests {
    @Test func keys() {
        #expect(EditorKeys.command(characters: "c", keyCode: 8, command: true, shift: false, option: false, control: false) == .copy)
        #expect(EditorKeys.command(characters: "w", keyCode: 13, command: true, shift: false, option: false, control: false) == .close)
        #expect(EditorKeys.command(characters: "z", keyCode: 6, command: true, shift: false, option: false, control: false) == .undo)
        #expect(EditorKeys.command(characters: "z", keyCode: 6, command: true, shift: true, option: false, control: false) == .redo)
        #expect(EditorKeys.command(characters: "\u{1b}", keyCode: 53, command: false, shift: false, option: false, control: false) == .escape)
        #expect(EditorKeys.command(characters: "B", keyCode: 11, command: false, shift: true, option: false, control: false) == .selectTool("b"))
        #expect(EditorKeys.command(characters: "q", keyCode: 12, command: true, shift: false, option: false, control: false) == nil)
        #expect(EditorKeys.command(characters: "c", keyCode: 8, command: true, shift: false, option: true, control: false) == .copy)
        #expect(EditorKeys.command(characters: "ç", keyCode: 8, command: true, shift: false, option: true, control: false) == .copy)
        #expect(EditorKeys.command(characters: "w", keyCode: 13, command: true, shift: false, option: true, control: false) == nil)
    }

    @Test func shiftTabIsSwallowed() {
        #expect(EditorKeys.command(characters: "\u{19}", keyCode: 48, command: false, shift: true, option: false, control: false) == .ignore)
        #expect(EditorKeys.command(characters: "\t", keyCode: 48, command: false, shift: false, option: false, control: false) == .ignore)
    }

    @Test func closeNeverCopies() {
        #expect(EditorKeys.command(characters: "w", keyCode: 13, command: true, shift: false, option: false, control: false) != .copy)
    }

    @Test func digitsDoNothing() {
        #expect(EditorKeys.command(characters: "3", keyCode: 20, command: false, shift: false, option: false, control: false) == nil)
    }

    @Test func commandSSaves() {
        #expect(EditorKeys.command(characters: "s", keyCode: 1, command: true, shift: false, option: false, control: false) == .save)
        #expect(EditorKeys.command(characters: "s", keyCode: 1, command: true, shift: true, option: false, control: false) == nil)
    }
}

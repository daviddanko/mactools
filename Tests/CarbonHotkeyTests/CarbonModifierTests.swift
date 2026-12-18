import CaptureAPI
import Carbon
import MacToolsCore
import Testing
@testable import CarbonHotkey

@Suite struct CarbonModifierTests {
    @Test func commandShift() {
        #expect(CarbonHotkeyRegistrar.carbonModifiers([.command, .shift]) == UInt32(cmdKey | shiftKey))
    }

    @Test func controlOption() {
        #expect(CarbonHotkeyRegistrar.carbonModifiers([.control, .option]) == UInt32(controlKey | optionKey))
    }

    @Test func none() {
        #expect(CarbonHotkeyRegistrar.carbonModifiers([]) == 0)
    }

    @Test @MainActor func rejectsInvalidShortcut() {
        #expect(throws: HotkeyError.invalidShortcut) {
            try CarbonHotkeyRegistrar().register(Shortcut(keyCode: 19, modifiers: [.shift])) {}
        }
    }
}

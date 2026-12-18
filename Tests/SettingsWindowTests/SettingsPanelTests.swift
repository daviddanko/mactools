import AppKit
import Testing
@testable import SettingsWindow

@Suite struct SettingsPanelTests {
    @Test @MainActor func capsLockDoesNotBlockCommandW() {
        #expect(SettingsPanel.isCommandOnly([.command]))
        #expect(SettingsPanel.isCommandOnly([.command, .capsLock]))
        #expect(SettingsPanel.isCommandOnly([.command, .function, .numericPad]))
        #expect(!SettingsPanel.isCommandOnly([.command, .shift]))
        #expect(!SettingsPanel.isCommandOnly([.command, .option]))
        #expect(!SettingsPanel.isCommandOnly([.capsLock]))
    }
}

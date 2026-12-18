import Foundation
import Testing
@testable import MacToolsCore

@Suite struct AppSettingsTests {
    @Test func appDefaults() {
        #expect(AppSettings.defaults == AppSettings(shortcut: .defaultCapture, launchAtLogin: false, background: .frosted, frost: 5, dim: 5, previewSeconds: 5))
    }

    @Test func clampsOutOfRangeValues() {
        var s = AppSettings.defaults
        s.frost = 40
        s.dim = -3
        s.previewSeconds = 0
        #expect(s.clamped().frost == 10)
        #expect(s.clamped().dim == 0)
        #expect(s.clamped().previewSeconds == 2)
    }

    @Test @MainActor func appSlotUsesKey() {
        let store = InMemorySettingsStore()
        SettingsSlot.app(store: store).save(AppSettings.defaults)
        #expect(store.keys == ["app.settings"])
    }

    @Test @MainActor func appSettingsRoundTrip() {
        let store = InMemorySettingsStore()
        var s = AppSettings.defaults
        s.background = .dimmed
        s.shortcut = Shortcut(keyCode: 21, modifiers: [.control, .option])
        SettingsSlot.app(store: store).save(s)
        #expect(SettingsSlot.app(store: store).load(AppSettings.self) == s)
    }

    @Test func schemaOneMigratesWithIconShown() throws {
        let v1 = #"{"shortcut":{"keyCode":21,"modifiers":6},"launchAtLogin":true,"background":"dimmed","frost":1,"previewSeconds":3}"#
        let migrated = try #require(AppSettings.migrate(fromVersion: 1, data: Data(v1.utf8)))
        #expect(migrated == AppSettings(shortcut: Shortcut(keyCode: 21, modifiers: [.control, .option]), launchAtLogin: true, background: .dimmed, frost: 3, dim: 5, previewSeconds: 3, showMenuBarIcon: true))
    }

    @Test func schemaTwoMigratesAndDropsTheEscSetting() throws {
        let v2 = #"{"shortcut":{"keyCode":21,"modifiers":6},"launchAtLogin":false,"background":"frosted","frost":4,"previewSeconds":6,"showMenuBarIcon":false,"escapeAction":"copy"}"#
        let migrated = try #require(AppSettings.migrate(fromVersion: 2, data: Data(v2.utf8)))
        #expect(migrated.frost == 10)
        #expect(migrated.dim == AppSettings.defaultDim)
        #expect(migrated.previewSeconds == 6)
        #expect(!migrated.showMenuBarIcon)
    }

    @Test(arguments: [(0, 0), (1, 3), (2, 7), (3, 10), (4, 10), (16, 10)])
    func oldFrostScalesToTen(_ old: Int, _ new: Int) {
        #expect(AppSettings.frost(fromOldScale: old) == new)
    }

    @Test func settingsFromBeforeTheExtrasLoadWithThemOff() throws {
        let v3 = #"{"shortcut":{"keyCode":21,"modifiers":6},"launchAtLogin":true,"background":"dimmed","frost":7,"dim":3,"previewSeconds":3,"showMenuBarIcon":false}"#
        let decoded = try JSONDecoder().decode(AppSettings.self, from: Data(v3.utf8))
        #expect(!decoded.showMenuBarIcon && decoded.dim == 3)
        #expect(!decoded.middleClick && !decoded.spaceScroll && !decoded.windowSwitcher)
    }

    @Test func extrasRoundTrip() throws {
        var s = AppSettings.defaults
        s.middleClick = true
        s.windowSwitcher = true
        let back = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(s))
        #expect(back == s)
    }

    @Test func defaultsShowIcon() {
        #expect(AppSettings.defaults.showMenuBarIcon)
    }

    @Test @MainActor func schemaOneStoredValueLoadsMigrated() throws {
        let store = InMemorySettingsStore()
        let payload = Data(#"{"shortcut":{"keyCode":19,"modifiers":9},"launchAtLogin":false,"background":"frosted","frost":2,"previewSeconds":8}"#.utf8)
        store.set(try JSONSerialization.data(withJSONObject: ["version": 1, "payload": payload.base64EncodedString()] as [String: Any]), forKey: "app.settings")
        let loaded = SettingsSlot.app(store: store).load(AppSettings.self)
        #expect(loaded.frost == 7)
        #expect(loaded.previewSeconds == 8)
        #expect(loaded.showMenuBarIcon)
    }
}

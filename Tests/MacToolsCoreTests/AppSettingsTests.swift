import Foundation
import Testing
@testable import MacToolsCore

@Suite struct AppSettingsTests {
    @Test func appDefaults() {
        #expect(AppSettings.defaults == AppSettings(shortcut: .defaultCapture, launchAtLogin: false, frost: 5, previewSeconds: 5))
    }

    @Test func clampsOutOfRangeValues() {
        var s = AppSettings.defaults
        s.frost = 40
        s.previewSeconds = 0
        #expect(s.clamped().frost == 10)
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
        s.frost = 8
        s.shortcut = Shortcut(keyCode: 21, modifiers: [.control, .option])
        SettingsSlot.app(store: store).save(s)
        #expect(SettingsSlot.app(store: store).load(AppSettings.self) == s)
    }

    @Test func schemaOneMigratesWithIconShown() throws {
        let v1 = #"{"shortcut":{"keyCode":21,"modifiers":6},"launchAtLogin":true,"background":"dimmed","frost":1,"previewSeconds":3}"#
        let migrated = try #require(AppSettings.migrate(fromVersion: 1, data: Data(v1.utf8)))
        #expect(migrated == AppSettings(shortcut: Shortcut(keyCode: 21, modifiers: [.control, .option]), launchAtLogin: true, frost: 3, previewSeconds: 3, showMenuBarIcon: true))
    }

    @Test func schemaTwoMigratesAndDropsTheEscSetting() throws {
        let v2 = #"{"shortcut":{"keyCode":21,"modifiers":6},"launchAtLogin":false,"background":"frosted","frost":4,"previewSeconds":6,"showMenuBarIcon":false,"escapeAction":"copy"}"#
        let migrated = try #require(AppSettings.migrate(fromVersion: 2, data: Data(v2.utf8)))
        #expect(migrated.frost == 10)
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
        #expect(!decoded.showMenuBarIcon && decoded.frost == 7)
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

    @Test func newMiceAreRememberedOnceNotReversed() {
        var s = AppSettings.defaults.remembering([(id: "046D:B034", name: "MX Master 3S")])
        s.mice[0].reverse = true
        s = s.remembering([(id: "046D:B034", name: "MX Master 3S"), (id: "1532:0084", name: "DeathAdder")])
        #expect(s.mice == [
            MouseSetting(id: "046D:B034", name: "MX Master 3S", reverse: true),
            MouseSetting(id: "1532:0084", name: "DeathAdder", reverse: false),
        ])
    }

    @Test func theNewestConnectedMouseDecides() {
        var s = AppSettings.defaults
        s.mice = [MouseSetting(id: "A", name: "A", reverse: true), MouseSetting(id: "B", name: "B", reverse: false)]
        #expect(s.reversesScroll(connected: ["A"]))
        #expect(!s.reversesScroll(connected: ["A", "B"]))
        #expect(s.reversesScroll(connected: ["B", "A"]))
        #expect(!s.reversesScroll(connected: []))
        #expect(!s.reversesScroll(connected: ["unknown"]))
    }

    @Test func eachConnectedMouseKeepsItsOwnSetting() {
        var s = AppSettings.defaults
        s.mice = [
            MouseSetting(id: "A", name: "A", reverse: true),
            MouseSetting(id: "B", name: "B", reverse: false),
            MouseSetting(id: "C", name: "C", reverse: true, hidden: true),
        ]
        #expect(s.reversedMice(connected: ["A", "B", "C"]) == ["A"])
        #expect(s.reversedMice(connected: ["B", "C"]).isEmpty)
    }

    @Test func aHiddenDeviceNeverDecides() throws {
        var s = AppSettings.defaults
        s.mice = [
            MouseSetting(id: "M", name: "Mouse", reverse: true),
            MouseSetting(id: "K", name: "Keyboard", reverse: false, hidden: true),
        ]
        #expect(s.reversesScroll(connected: ["M", "K"]), "the keyboard came last but is hidden")
        #expect(!s.reversesScroll(connected: ["K"]))
        s.mice[1].reverse = true
        s.mice[0].reverse = false
        #expect(!s.anyExtra, "reverse on a hidden device needs nothing")
        #expect(s.mouseInUse(connected: ["M", "K"])?.id == "M")
        #expect(s.mouseInUse(connected: ["K"]) == nil)
        let old = try JSONDecoder().decode(MouseSetting.self, from: Data(#"{"id":"A","name":"A","reverse":true}"#.utf8))
        #expect(!old.hidden && old.reverses)
    }

    @Test func scrollSettingsRoundTripAndDefaultOff() throws {
        #expect(!AppSettings.defaults.smoothScroll && AppSettings.defaults.mice.isEmpty)
        var s = AppSettings.defaults
        s.smoothScroll = true
        s.mice = [MouseSetting(id: "046D:B034", name: "MX", reverse: true)]
        let back = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(s))
        #expect(back == s)
        #expect(back.anyExtra)
    }

    @Test func finderCutIsOffByDefaultAndCountsAsAnExtra() throws {
        #expect(!AppSettings.defaults.finderCut)
        var s = AppSettings.defaults
        s.finderCut = true
        #expect(s.anyExtra)
        let back = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(s))
        #expect(back.finderCut)
    }

    @Test func sideButtonsAreOffByDefaultAndCountAsAnExtra() throws {
        #expect(!AppSettings.defaults.sideButtons)
        var s = AppSettings.defaults
        s.sideButtons = true
        #expect(s.anyExtra)
        let back = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(s))
        #expect(back.sideButtons)
    }

    @Test func snappingIsOffByDefaultWithSuggestionsAndOptionCommand() throws {
        let d = AppSettings.defaults
        #expect(!d.snapHalves && d.snapAssist && d.snapKeys == .commandOption)
        var s = d
        s.snapHalves = true
        s.snapKeys = .controlOption
        #expect(s.anyExtra)
        let back = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(s))
        #expect(back.snapHalves && back.snapKeys == .controlOption)
    }

    @Test func scrollSpeedDefaultsToFiveAndIsClamped() throws {
        #expect(AppSettings.defaults.scrollSpeed == 5)
        var s = AppSettings.defaults
        s.scrollSpeed = 99
        #expect(s.clamped().scrollSpeed == 10)
        s.scrollSpeed = 0
        #expect(s.clamped().scrollSpeed == 1)
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(AppSettings.defaults)) as! [String: Any]
        json["wheelSpeed"] = nil
        json["scrollSpeed"] = 9 // the first build's coarser scale, not carried over
        let old = try JSONDecoder().decode(AppSettings.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(old.scrollSpeed == 5)
    }
}

@Suite struct ClipboardSettingsTests {
    @Test func defaults() {
        let c = AppSettings.defaults.clipboard
        #expect(c.enabled)
        #expect(c.shortcut == Shortcut(keyCode: 9, modifiers: [.command, .shift]))
        #expect(c.shortcut.displayString == "⇧⌘V")
        #expect(c.moveToTop)
        #expect(!c.preferPlainText)
        #expect(c.keepMonths == 3)
    }

    @Test func savedBeforeTheClipboardTurnsItOn() throws {
        let old = #"{"shortcut":{"keyCode":19,"modifiers":9},"launchAtLogin":false,"frost":5,"previewSeconds":5}"#
        let s = try JSONDecoder().decode(AppSettings.self, from: Data(old.utf8))
        #expect(s.clipboard == .defaults)
    }

    @Test func keepIsOneToTwelveMonths() {
        var s = AppSettings.defaults
        s.clipboard.keepMonths = 0
        #expect(s.clamped().clipboard.keepMonths == 1)
        s.clipboard.keepMonths = 30
        #expect(s.clamped().clipboard.keepMonths == 12)
    }

    @Test func cutoffIsMonthsBack() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let now = Date(timeIntervalSince1970: 1_780_000_000)
        let cutoff = ClipboardSettings(keepMonths: 3).cutoff(now: now, calendar: calendar)
        #expect(cutoff == calendar.date(byAdding: .month, value: -3, to: now))
    }
}

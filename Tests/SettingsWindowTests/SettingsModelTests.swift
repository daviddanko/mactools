import MacToolsCore
import Testing
@testable import SettingsWindow

@MainActor
final class FakeHost: SettingsHost {
    var settings: AppSettings
    var applied: [AppSettings] = []
    var suspends = 0
    var resumes = 0
    var tried: [Shortcut] = []
    var triedKinds: [ShortcutKind] = []
    var clipboardCount = 3
    var clipboardBytes: Int64 = 2_500_000
    var pasteAllowed = true
    var cleared = 0
    var problem: ShortcutProblem?
    var screenRecordingAllowed = true
    var accessibilityAllowed = true
    var connectedMice: [String] = []

    init(_ settings: AppSettings = .defaults) {
        self.settings = settings
    }

    func apply(_ settings: AppSettings) {
        self.settings = settings
        applied.append(settings)
    }

    func suspendShortcut(_ kind: ShortcutKind) {
        suspends += 1
    }

    func setShortcut(_ shortcut: Shortcut, for kind: ShortcutKind) -> ShortcutProblem? {
        tried.append(shortcut)
        triedKinds.append(kind)
        return problem
    }

    func resumeShortcut(_ kind: ShortcutKind) {
        resumes += 1
    }

    func clearClipboardHistory() {
        cleared += 1
        clipboardCount = 0
    }

    func openScreenRecordingSettings() {}

    func openAccessibilitySettings() {}
}

struct LoginFailure: Error {}

@MainActor
final class FakeLoginItem: LoginItem {
    var status: LoginItemStatus = .disabled
    var onEnable: LoginItemStatus = .enabled
    var throwsOnSet = false

    func setEnabled(_ enabled: Bool) throws {
        if throwsOnSet {
            throw LoginFailure()
        }
        status = enabled ? onEnable : .disabled
    }

    func openSystemSettings() {}
}

@MainActor
@Suite struct SettingsModelTests {
    let build = BuildInfo(version: "0.10.0", commit: "abc1234")

    func model(_ host: FakeHost, login: FakeLoginItem = FakeLoginItem()) -> SettingsModel {
        SettingsModel(host: host, loginItem: login, build: build)
    }

    @Test func recordingSuspendsAndSavesANewShortcut() {
        let host = FakeHost()
        let m = model(host)
        m.beginRecording()
        #expect(host.suspends == 1)
        #expect(m.isRecording)
        let wanted = Shortcut(keyCode: 21, modifiers: [.control, .option])
        m.record(keyCode: 21, modifiers: [.control, .option], isModifierKey: false)
        #expect(host.applied.last?.shortcut == wanted)
        #expect(m.settings.shortcut == wanted)
        #expect(!m.isRecording)
        #expect(m.shortcutError == nil)
    }

    @Test func recordsTheClipboardShortcutApart() {
        let host = FakeHost()
        let m = model(host)
        m.beginRecording(.clipboard)
        #expect(m.recording == .clipboard)
        m.record(keyCode: 9, modifiers: [.command, .option], isModifierKey: false)
        #expect(host.triedKinds == [.clipboard])
        #expect(m.settings.clipboard.shortcut == Shortcut(keyCode: 9, modifiers: [.command, .option]))
        #expect(m.settings.shortcut == .defaultCapture)
        #expect(!m.isRecording)
    }

    @Test func clipboardErrorShowsOnlyByItsShortcut() {
        let host = FakeHost()
        host.problem = .inUse
        let m = model(host)
        m.beginRecording(.clipboard)
        m.record(keyCode: 19, modifiers: [.command, .shift], isModifierKey: false)
        #expect(m.error(for: .clipboard) == "Already used by another app")
        #expect(m.error(for: .capture) == nil)
        #expect(m.settings.clipboard.shortcut == .defaultClipboard)
    }

    @Test func startingAnotherRecordingCancelsTheFirst() {
        let host = FakeHost()
        let m = model(host)
        m.beginRecording(.capture)
        m.beginRecording(.clipboard)
        #expect(host.resumes == 1)
        #expect(host.suspends == 2)
        #expect(m.recording == .clipboard)
    }

    @Test func clipboardSettingsReachTheHost() {
        let host = FakeHost()
        let m = model(host)
        m.setPreferPlainText(true)
        m.setMoveToTop(false)
        m.setKeepMonths(40)
        #expect(host.settings.clipboard.preferPlainText)
        #expect(!host.settings.clipboard.moveToTop)
        #expect(host.settings.clipboard.keepMonths == 12)
        m.clearClipboardHistory()
        #expect(host.cleared == 1)
        #expect(m.clipboardCount == 0)
    }

    @Test func clipboardWithoutPasteAccessWarns() {
        let host = FakeHost()
        host.pasteAllowed = false
        let m = model(host)
        #expect(m.clipboardNeedsAccess)
        m.setClipboardEnabled(false)
        #expect(!m.clipboardNeedsAccess)
    }

    @Test func rejectedKeepsRecording() {
        let host = FakeHost()
        let m = model(host)
        m.beginRecording()
        m.record(keyCode: 19, modifiers: [.shift], isModifierKey: false)
        #expect(m.isRecording)
        #expect(m.shortcutError == "Needs ⌘, ⌃ or ⌥")
        #expect(host.applied.isEmpty)
    }

    @Test func takenShortcutKeepsTheOld() {
        let host = FakeHost()
        host.problem = .inUse
        let m = model(host)
        m.beginRecording()
        m.record(keyCode: 21, modifiers: [.command], isModifierKey: false)
        #expect(m.shortcutError == "Already used by another app")
        #expect(m.settings.shortcut == .defaultCapture)
        #expect(host.applied.isEmpty)
        #expect(host.resumes == 0)
        #expect(!m.isRecording)
    }

    @Test func closingWhileRecordingRestoresTheShortcut() {
        let host = FakeHost()
        let m = model(host)
        m.beginRecording()
        m.windowClosed()
        #expect(host.resumes == 1)
        #expect(!m.isRecording)
        m.windowClosed()
        #expect(host.resumes == 1)
    }

    @Test func escCancels() {
        let host = FakeHost()
        let m = model(host)
        m.beginRecording()
        m.record(keyCode: 53, modifiers: [], isModifierKey: false)
        #expect(host.resumes == 1)
        #expect(!m.isRecording)
        #expect(host.tried.isEmpty)
    }

    @Test func loginTogglesShowTheRealStatus() {
        let login = FakeLoginItem()
        login.onEnable = .requiresApproval
        let m = model(FakeHost(), login: login)
        m.setLaunchAtLogin(true)
        #expect(m.loginStatus == .requiresApproval)
        #expect(!m.settings.launchAtLogin)

        let failing = FakeLoginItem()
        failing.throwsOnSet = true
        let f = model(FakeHost(), login: failing)
        f.setLaunchAtLogin(true)
        #expect(f.loginFailed)
        #expect(f.loginStatus == .disabled)
        f.refresh()
        #expect(!f.loginFailed)
    }

    @Test func valuesAreClamped() {
        var stored = AppSettings.defaults
        stored.frost = 40
        let host = FakeHost(stored)
        let m = model(host)
        #expect(m.settings.frost == 10)
        m.setPreviewSeconds(1)
        #expect(m.settings.previewSeconds == 2)
        #expect(host.applied.count == 1)
        m.setFrost(16)
        #expect(host.applied.count == 1)
    }

    @Test func menuBarIconFollowsTheToggle() {
        let host = FakeHost()
        let m = model(host)
        m.setShowMenuBarIcon(false)
        #expect(host.applied.last?.showMenuBarIcon == false)
        m.setShowMenuBarIcon(true)
        #expect(host.applied.last?.showMenuBarIcon == true)
    }

    @Test func footerSaysScreenRecording() {
        let host = FakeHost()
        #expect(model(host).footer == "MacTools 0.10.0 (abc1234) · Screen Recording: allowed")
        host.screenRecordingAllowed = false
        #expect(model(host).footer.hasSuffix("not allowed"))
    }
}

@MainActor
@Suite struct ExtrasSettingsTests {
    @Test func togglesReachTheHost() {
        let host = FakeHost()
        let model = SettingsModel(host: host, loginItem: FakeLoginItem(), build: BuildInfo(version: "1", commit: "abc1234"))
        model.setMiddleClick(true)
        model.setSpaceScroll(true)
        model.setWindowSwitcher(true)
        #expect(host.settings.middleClick && host.settings.spaceScroll && host.settings.windowSwitcher)
        #expect(!model.extrasNeedAccess)
    }

    @Test func extrasWithoutAccessAreFlagged() {
        let host = FakeHost()
        host.accessibilityAllowed = false
        let model = SettingsModel(host: host, loginItem: FakeLoginItem(), build: BuildInfo(version: "1", commit: "abc1234"))
        #expect(!model.extrasNeedAccess)
        model.setWindowSwitcher(true)
        #expect(model.extrasNeedAccess)
    }

    @Test func accessGainedWhenApplyingClearsTheFlag() {
        let host = FakeHost()
        host.accessibilityAllowed = false
        let model = SettingsModel(host: host, loginItem: FakeLoginItem(), build: BuildInfo(version: "1", commit: "abc1234"))
        host.accessibilityAllowed = true
        model.setMiddleClick(true)
        #expect(!model.extrasNeedAccess)
    }

    @Test func reverseIsPerMouseAndOnlyAwayMiceAreForgotten() {
        var stored = AppSettings.defaults
        stored.mice = [MouseSetting(id: "A", name: "A", reverse: false), MouseSetting(id: "B", name: "B", reverse: false)]
        let host = FakeHost(stored)
        host.connectedMice = ["A"]
        let model = SettingsModel(host: host, loginItem: FakeLoginItem(), build: BuildInfo(version: "1", commit: "abc1234"))
        model.setReverse(true, mouse: "B")
        #expect(host.settings.mice.map(\.reverse) == [false, true])
        model.forgetMouse("A")
        #expect(host.settings.mice.count == 2)
        model.forgetMouse("B")
        #expect(host.settings.mice.map(\.id) == ["A"])
    }

    @Test func miceHideAndShowAgain() {
        var stored = AppSettings.defaults
        stored.mice = [MouseSetting(id: "A", name: "A", reverse: false), MouseSetting(id: "B", name: "B", reverse: false)]
        let host = FakeHost(stored)
        let model = SettingsModel(host: host, loginItem: FakeLoginItem(), build: BuildInfo(version: "1", commit: "abc1234"))
        model.setHidden(true, mouse: "A")
        model.setHidden(true, mouse: "B")
        #expect(host.settings.mice.map(\.hidden) == [true, true])
        model.setHidden(false, mouse: "B")
        #expect(host.settings.mice.map(\.hidden) == [true, false])
        model.showAllMice()
        #expect(host.settings.mice.allSatisfy { !$0.hidden })
    }

    @Test func smoothScrollNeedsAccess() {
        let host = FakeHost()
        host.accessibilityAllowed = false
        let model = SettingsModel(host: host, loginItem: FakeLoginItem(), build: BuildInfo(version: "1", commit: "abc1234"))
        model.setSmoothScroll(true)
        #expect(host.settings.smoothScroll)
        #expect(model.extrasNeedAccess)
    }
}

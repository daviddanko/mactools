import AppKit
import MacToolsCore
import CoreGraphics
import os

/// One event tap for all the extras, installed only while at least one is on.
/// It replaces MiddleClick and the Hammerspoon script:
///  - middle click: a click with three fingers on the trackpad becomes a middle click
///    (a three-finger tap does too, from TouchMonitor);
///  - ⌃ + scroll moves one Space left or right, with the script's cooldowns;
///  - ⌘Tab opens the window switcher in place of the app switcher; moving
///    the mouse over one of its icons selects it;
///  - ⌘X then ⌘V moves files in Finder;
///  - a mouse's side buttons (4 and 5) go back and forward as ⌘[ and ⌘],
///    also on a mouse that types ⌃← and ⌃→ instead (`EventSender`);
///  - ⌥⌘← and ⌥⌘→ snap the front window to a half (`WindowSnapper`), and
///    dragging a snapped window away gives it its old size back;
///  - a mouse wheel scrolls smoothly, and the other way round for mice set to
///    reverse. Trackpad scrolling (continuous, with phases) is left alone.
/// macOS turns a tap off when a callback is slow; the callback turns it back on,
/// which is what the script's 10-second watcher was for.
@MainActor
public final class InputTap {
    public struct Features: Equatable, Sendable {
        public var middleClick = false
        public var spaceScroll = false
        public var windowSwitcher = false
        public var smoothScroll = false
        public var finderCut = false
        public var sideButtons = false
        public var snapHalves = false
        public var snapAssist = true
        public var snapKeys: SnapKeys = .commandOption
        /// The IDs of the connected mice set to reverse.
        public var reversedMice: Set<String> = []
        /// Whether to reverse a scroll that doesn't say which mouse made it.
        public var reverseUnknown = false
        /// How far one notch glides, 1–10.
        public var scrollSpeed = 5
        public init(middleClick: Bool = false, spaceScroll: Bool = false, windowSwitcher: Bool = false, smoothScroll: Bool = false, finderCut: Bool = false, sideButtons: Bool = false, snapHalves: Bool = false, snapAssist: Bool = true, snapKeys: SnapKeys = .commandOption, reversedMice: Set<String> = [], reverseUnknown: Bool = false, scrollSpeed: Int = 5) {
            self.middleClick = middleClick
            self.spaceScroll = spaceScroll
            self.windowSwitcher = windowSwitcher
            self.smoothScroll = smoothScroll
            self.finderCut = finderCut
            self.sideButtons = sideButtons
            self.snapHalves = snapHalves
            self.snapAssist = snapAssist
            self.snapKeys = snapKeys
            self.reversedMice = reversedMice
            self.reverseUnknown = reverseUnknown
            self.scrollSpeed = scrollSpeed
        }
        public var any: Bool { middleClick || spaceScroll || windowSwitcher || smoothScroll || finderCut || sideButtons || snapHalves || !reversedMice.isEmpty }
    }

    public private(set) var features = Features()
    public var isInstalled: Bool { port != nil }

    private let switcher = WindowSwitcher()
    private let smoother = SmoothScroller()
    private let finderCut = FinderCut()
    private let snapper = WindowSnapper()
    private let senders = EventSender()
    private var port: CFMachPort?
    private var source: CFRunLoopSource?
    private var gate = SpaceScrollGate()
    private var middleDown = false
    private var retry: Timer?
    private var refusalLogged = false
    private var wakeObserver: NSObjectProtocol?
    private let log = Log.logger("input")

    public init() {}

    /// Applies the features; asks for Accessibility the first time one needs it
    /// and keeps checking until it's granted.
    public func apply(_ next: Features, prompt: Bool) {
        let before = features
        features = next
        if next.middleClick { TouchMonitor.shared.start() } else { TouchMonitor.shared.stop() }
        if next.windowSwitcher { WindowHistory.shared.start() } else {
            switcher.cancel()
            WindowHistory.shared.stop()
        }
        snapper.keys = next.snapKeys
        snapper.assistOn = next.snapAssist
        if !next.snapHalves { snapper.cancel() }
        smoother.speed = next.scrollSpeed
        if !next.smoothScroll { smoother.stop() }
        guard next.any else {
            uninstall()
            return
        }
        if next.any { Self.noteMacMouseFix(log) }
        if install() { return }
        if prompt && next != before { AccessibilityAccess.request() }
        waitForAccess()
    }

    /// Mac Mouse Fix running too handles the wheel before MacTools sees it,
    /// which upsets ⌃ + scroll and smooth scrolling: say so in the log.
    private static func noteMacMouseFix(_ log: Logger) {
        let ids = ["com.nuebling.mac-mouse-fix", "com.nuebling.mac-mouse-fix.helper"]
        if ids.contains(where: { !NSRunningApplication.runningApplications(withBundleIdentifier: $0).isEmpty }) {
            log.notice("Mac Mouse Fix is running too; quit it so it doesn't take the wheel first")
        }
    }

    private func install() -> Bool {
        if port != nil { return true }
        // Before 27.3 AXIsProcessTrusted answers; from 27.3 only creating the tap does.
        if !AccessibilityAccess.usesProtectionOverride, !AccessibilityAccess.granted { return false }
        let types: [CGEventType] = [.leftMouseDown, .leftMouseUp, .leftMouseDragged, .otherMouseDown, .otherMouseUp, .mouseMoved, .scrollWheel, .keyDown, .flagsChanged]
        let mask = types.reduce(CGEventMask(0)) { $0 | (CGEventMask(1) << $1.rawValue) }
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: inputTapCallback,
            userInfo: refcon
        ) else {
            if !refusalLogged {
                refusalLogged = true
                log.error("Event tap refused")
            }
            return false
        }
        refusalLogged = false
        let source = CFMachPortCreateRunLoopSource(nil, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        self.port = port
        self.source = source
        retry?.invalidate()
        retry = nil
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { _ in
            TouchMonitor.shared.restart()
        }
        log.notice("Event tap on")
        return true
    }

    private func uninstall() {
        retry?.invalidate()
        retry = nil
        switcher.cancel()
        snapper.cancel()
        smoother.stop()
        if let wakeObserver { NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver) }
        wakeObserver = nil
        guard let port else { return }
        CGEvent.tapEnable(tap: port, enable: false)
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        CFMachPortInvalidate(port)
        self.port = nil
        source = nil
        log.notice("Event tap off")
    }

    /// Access is granted in System Settings while MacTools runs: look every
    /// two seconds, only while a feature waits for it.
    private func waitForAccess() {
        guard retry == nil else { return }
        retry = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.features.any else { return }
                _ = self.install()
            }
        }
    }

    /// True lets the event through (perhaps changed), false swallows it.
    fileprivate func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let port { CGEvent.tapEnable(tap: port, enable: true) }
            return true
        }
        if event.getIntegerValueField(.eventSourceUserData) == Synth.tag { return true }
        let flags = event.flags.intersection([.maskControl, .maskAlternate, .maskCommand, .maskShift])

        switch type {
        case .leftMouseDown, .leftMouseUp:
            if features.snapHalves { snapper.mouse(type, at: event.location) }
            if features.windowSwitcher && switcher.handleMouse(type, at: event.location) { return false }
            return handleClick(type, event)
        case .otherMouseDown, .otherMouseUp:
            return handleSideButton(type, event)
        case .leftMouseDragged:
            if features.snapHalves { snapper.mouse(type, at: event.location) }
            return true
        case .mouseMoved:
            if features.windowSwitcher { switcher.handleMove(at: event.location) }
            return true
        case .keyDown, .flagsChanged:
            if type == .keyDown && features.sideButtons && handleSideKey(event, flags: flags) { return false }
            if type == .keyDown && features.finderCut && finderCut.handle(event, flags: flags) { return false }
            if type == .keyDown && features.snapHalves && snapper.handle(event, flags: flags) { return false }
            if features.windowSwitcher && switcher.handle(type, event, flags: flags) { return false }
            return true
        case .scrollWheel where features.spaceScroll && flags == .maskControl:
            smoother.stop()
            let notch = event.getIntegerValueField(.scrollWheelEventIsContinuous) == 0
            let delta = Self.spaceDelta(event) * (notch && reverses(event) ? -1 : 1)
            if let step = gate.step(delta: delta, at: ProcessInfo.processInfo.systemUptime, notch: notch) {
                Synth.keyStroke(step == .left ? KeyCode.left : KeyCode.right, flags: [.maskControl, .maskSecondaryFn], hold: 0.015)
            }
            return false
        case .scrollWheel:
            return handleWheel(event, flags: flags)
        default:
            return true
        }
    }

    /// How far a ⌃ + scroll event goes, in lines (positive = up). A plain
    /// wheel notch has it in the fixed-point field; a glide another app makes
    /// of the notch (Mac Mouse Fix, a mouse's own driver) may come in many
    /// small steps or in pixels only, so those count too: such a glide gets
    /// the gate's slow cooldown, so one notch is still one Space.
    static func spaceDelta(_ event: CGEvent) -> Double {
        let fixed = event.getDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1)
        if abs(fixed) > SpaceScrollGate.drift { return fixed }
        let lines = event.getIntegerValueField(.scrollWheelEventDeltaAxis1)
        if lines != 0 { return Double(lines) }
        let points = event.getDoubleValueField(.scrollWheelEventPointDeltaAxis1)
        if abs(points) >= 2 { return points.sign == .minus ? -1 : 1 }
        return fixed
    }

    /// A mouse wheel's notches (not continuous, unlike a trackpad's or Magic
    /// Mouse's scrolling): reversed for a mouse set to reverse, then, with no
    /// modifier held, swallowed and replayed as a glide. With a modifier the
    /// notch passes as it is, so ⌘ + scroll zooms and ⇧ + scroll goes sideways
    /// as before.
    private func handleWheel(_ event: CGEvent, flags: CGEventFlags) -> Bool {
        guard event.getIntegerValueField(.scrollWheelEventIsContinuous) == 0 else { return true }
        if reverses(event) { Self.reverse(event) }
        guard features.smoothScroll, flags.isEmpty else { return true }
        let dy = event.getIntegerValueField(.scrollWheelEventDeltaAxis1)
        let dx = event.getIntegerValueField(.scrollWheelEventDeltaAxis2)
        guard dx != 0 || dy != 0 else { return true }
        smoother.add(dx: dx, dy: dy)
        return false
    }

    /// Whether the mouse that made this scroll is set to reverse.
    private func reverses(_ event: CGEvent) -> Bool {
        guard !features.reversedMice.isEmpty else { return false }
        guard let id = senders.device(event)?.id else { return features.reverseUnknown }
        return features.reversedMice.contains(id)
    }

    private static func reverse(_ event: CGEvent) {
        let axes: [(CGEventField, CGEventField, CGEventField)] = [
            (.scrollWheelEventDeltaAxis1, .scrollWheelEventFixedPtDeltaAxis1, .scrollWheelEventPointDeltaAxis1),
            (.scrollWheelEventDeltaAxis2, .scrollWheelEventFixedPtDeltaAxis2, .scrollWheelEventPointDeltaAxis2),
        ]
        for (lines, fixed, points) in axes {
            let l = event.getIntegerValueField(lines)
            let f = event.getDoubleValueField(fixed)
            let p = event.getIntegerValueField(points)
            event.setIntegerValueField(lines, value: -l)
            event.setDoubleValueField(fixed, value: -f)
            event.setIntegerValueField(points, value: -p)
        }
    }

    /// Button 4 (number 3) goes back, button 5 (number 4) forward: ⌘[ and ⌘]
    /// on the press, which browsers, Finder and most apps take as Back and
    /// Forward. Both the press and the release are swallowed, so nothing else
    /// (macOS, a mouse's own app) gets to turn them into a Space switch.
    private func handleSideButton(_ type: CGEventType, _ event: CGEvent) -> Bool {
        guard features.sideButtons else { return true }
        let key: CGKeyCode
        switch event.getIntegerValueField(.mouseEventButtonNumber) {
        case 3: key = KeyCode.leftBracket
        case 4: key = KeyCode.rightBracket
        default: return true
        }
        if type == .otherMouseDown { Synth.keyStroke(key, flags: .maskCommand) }
        return false
    }

    /// ⌃← and ⌃→ typed by a mouse's side buttons: back and forward too. True
    /// when the key was one of those, to be swallowed. A held button repeats
    /// the key, which counts once.
    private func handleSideKey(_ event: CGEvent, flags: CGEventFlags) -> Bool {
        guard flags == .maskControl else { return false }
        let key: CGKeyCode
        switch CGKeyCode(event.getIntegerValueField(.keyboardEventKeycode)) {
        case KeyCode.left: key = KeyCode.leftBracket
        case KeyCode.right: key = KeyCode.rightBracket
        default: return false
        }
        guard senders.device(event)?.isMouse == true else { return false }
        if event.getIntegerValueField(.keyboardEventAutorepeat) == 0 { Synth.keyStroke(key, flags: .maskCommand) }
        return true
    }

    /// Three-finger click to middle click.
    private func handleClick(_ type: CGEventType, _ event: CGEvent) -> Bool {
        switch type {
        case .leftMouseDown where features.middleClick && TouchMonitor.shared.fingers == 3:
            TouchMonitor.shared.markPressed()
            middleDown = true
            event.type = .otherMouseDown
            event.setIntegerValueField(.mouseEventButtonNumber, value: 2)
            return true
        case .leftMouseUp where middleDown:
            middleDown = false
            event.type = .otherMouseUp
            event.setIntegerValueField(.mouseEventButtonNumber, value: 2)
            return true
        default:
            return true
        }
    }
}

/// The tap's C callback. Its run loop source is on the main run loop, so it
/// always runs on the main thread.
private func inputTapCallback(_ proxy: CGEventTapProxy, _ type: CGEventType, _ event: CGEvent, _ refcon: UnsafeMutableRawPointer?) -> Unmanaged<CGEvent>? {
    guard let refcon else { return Unmanaged.passUnretained(event) }
    nonisolated(unsafe) let tapPointer = refcon
    nonisolated(unsafe) let tapEvent = event
    let pass = MainActor.assumeIsolated {
        Unmanaged<InputTap>.fromOpaque(tapPointer).takeUnretainedValue().handle(type, tapEvent)
    }
    return pass ? Unmanaged.passUnretained(event) : nil
}

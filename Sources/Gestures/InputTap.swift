import AppKit
import MacToolsCore
import CoreGraphics

/// One event tap for all the extras, installed only while at least one is on.
/// It replaces MiddleClick and the Hammerspoon script:
///  - middle click: a click with three fingers on the trackpad becomes a middle click
///    (a three-finger tap does too, from TouchMonitor);
///  - ⌃ + scroll moves one Space left or right, with the script's cooldowns;
///  - ⌘Tab opens the window switcher in place of the app switcher; moving
///    the mouse over one of its icons selects it.
/// macOS turns a tap off when a callback is slow; the callback turns it back on,
/// which is what the script's 10-second watcher was for.
@MainActor
public final class InputTap {
    public struct Features: Equatable, Sendable {
        public var middleClick = false
        public var spaceScroll = false
        public var windowSwitcher = false
        public init(middleClick: Bool = false, spaceScroll: Bool = false, windowSwitcher: Bool = false) {
            self.middleClick = middleClick
            self.spaceScroll = spaceScroll
            self.windowSwitcher = windowSwitcher
        }
        public var any: Bool { middleClick || spaceScroll || windowSwitcher }
    }

    public private(set) var features = Features()
    public var isInstalled: Bool { port != nil }

    private let switcher = WindowSwitcher()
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
        if !next.windowSwitcher { switcher.cancel() }
        guard next.any else {
            uninstall()
            return
        }
        if install() { return }
        if prompt && next != before { AccessibilityAccess.request() }
        waitForAccess()
    }

    private func install() -> Bool {
        if port != nil { return true }
        // Before 27.3 AXIsProcessTrusted answers; from 27.3 only creating the tap does.
        if !AccessibilityAccess.usesProtectionOverride, !AccessibilityAccess.granted { return false }
        let types: [CGEventType] = [.leftMouseDown, .leftMouseUp, .mouseMoved, .scrollWheel, .keyDown, .flagsChanged]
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
            if features.windowSwitcher && switcher.handleMouse(type, at: event.location) { return false }
            return handleClick(type, event)
        case .mouseMoved:
            if features.windowSwitcher { switcher.handleMove(at: event.location) }
            return true
        case .keyDown, .flagsChanged:
            if features.windowSwitcher && switcher.handle(type, event, flags: flags) { return false }
            return true
        case .scrollWheel where features.spaceScroll && flags == .maskControl:
            let delta = event.getDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1)
            if let step = gate.step(delta: delta, at: ProcessInfo.processInfo.systemUptime) {
                Synth.keyStroke(step == .left ? KeyCode.left : KeyCode.right, flags: [.maskControl, .maskSecondaryFn], hold: 0.015)
            }
            return false
        default:
            return true
        }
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

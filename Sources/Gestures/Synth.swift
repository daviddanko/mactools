import CoreGraphics
import Foundation

/// Events MacTools posts itself. They carry a tag so MacTools's own event tap lets
/// them through untouched.
enum Synth {
    static let tag: Int64 = 0x436C_6970 // "Clip"

    static func middleClick() {
        let location = CGEvent(source: nil)?.location ?? .zero
        for type in [CGEventType.otherMouseDown, .otherMouseUp] {
            guard let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: location, mouseButton: .center) else { continue }
            event.setIntegerValueField(.eventSourceUserData, value: tag)
            event.post(tap: .cghidEventTap)
        }
    }

    /// Key down, a short hold, key up: the 15 ms hold the Hammerspoon script used,
    /// which the Spaces switch needs to register.
    @MainActor
    static func keyStroke(_ keyCode: CGKeyCode, flags: CGEventFlags, hold: TimeInterval = 0) {
        guard let down = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: true),
              let up = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: false) else { return }
        for event in [down, up] {
            event.flags = flags
            event.setIntegerValueField(.eventSourceUserData, value: tag)
        }
        down.post(tap: .cghidEventTap)
        if hold > 0 {
            nonisolated(unsafe) let up = up
            DispatchQueue.main.asyncAfter(deadline: .now() + hold) { up.post(tap: .cghidEventTap) }
        } else {
            up.post(tap: .cghidEventTap)
        }
    }
}

enum KeyCode {
    static let tab: CGKeyCode = 48
    static let escape: CGKeyCode = 53
    static let returnKey: CGKeyCode = 36
    static let left: CGKeyCode = 123
    static let right: CGKeyCode = 124
    static let x: CGKeyCode = 7
    static let c: CGKeyCode = 8
    static let v: CGKeyCode = 9
    static let leftBracket: CGKeyCode = 33
    static let rightBracket: CGKeyCode = 30
}

/// Plays a `ScrollGlide` out as pixel scroll events, one per frame at 120 Hz,
/// while there's distance left.
@MainActor
final class SmoothScroller {
    private var glide = ScrollGlide()
    private var timer: Timer?
    private var lastFrame = 0.0

    var speed: Int {
        get { glide.speed }
        set { glide.speed = newValue }
    }

    func add(dx: Int64, dy: Int64) {
        let now = ProcessInfo.processInfo.systemUptime
        glide.add(dx: dx, dy: dy, at: now)
        guard timer == nil else { return }
        lastFrame = now
        tick()
        let timer = Timer(timeInterval: 1.0 / 120, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        glide.stop()
    }

    private func tick() {
        let now = ProcessInfo.processInfo.systemUptime
        let dt = min(max(now - lastFrame, 1.0 / 240), 0.05)
        lastFrame = now
        let frame = glide.step(dt)
        if !frame.isEmpty { Synth.scroll(frame) }
        if glide.isIdle { stop() }
    }
}

extension Synth {
    /// A continuous scroll, positive = up / left as a wheel turned up or left
    /// gives. Built field by field as Mac Mouse Fix builds its own: pixels in
    /// the point fields, whole lines in the line and fixed-point fields. Left
    /// to macOS (`CGEvent(scrollWheelEvent2Source:)`) the line fields came out
    /// so that VS Code scrolled far too far and Zen too little.
    static func scroll(_ frame: ScrollGlide.Frame) {
        guard let event = CGEvent(source: nil) else { return }
        event.type = .scrollWheel
        event.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
        event.setIntegerValueField(.scrollWheelEventDeltaAxis1, value: frame.linesY)
        event.setIntegerValueField(.scrollWheelEventPointDeltaAxis1, value: Int64(frame.y))
        event.setIntegerValueField(.scrollWheelEventFixedPtDeltaAxis1, value: frame.linesY << 16)
        event.setIntegerValueField(.scrollWheelEventDeltaAxis2, value: frame.linesX)
        event.setIntegerValueField(.scrollWheelEventPointDeltaAxis2, value: Int64(frame.x))
        event.setIntegerValueField(.scrollWheelEventFixedPtDeltaAxis2, value: frame.linesX << 16)
        event.setIntegerValueField(.eventSourceUserData, value: tag)
        event.post(tap: .cghidEventTap)
    }
}

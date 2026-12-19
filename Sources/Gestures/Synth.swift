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
        let step = glide.step(dt)
        if step.x != 0 || step.y != 0 { Synth.scroll(x: step.x, y: step.y) }
        if glide.isIdle { stop() }
    }
}

extension Synth {
    /// A scroll in pixels, positive = up / left as a wheel turned up or left gives.
    static func scroll(x: Int32, y: Int32) {
        guard let event = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: y, wheel2: x, wheel3: 0) else { return }
        event.setIntegerValueField(.eventSourceUserData, value: tag)
        event.post(tap: .cghidEventTap)
    }
}

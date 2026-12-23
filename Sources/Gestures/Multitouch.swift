import MacToolsCore
import CoreFoundation
import Darwin
import Foundation
import Synchronization

/// Fingers on every trackpad, read from the private MultitouchSupport framework
/// the way MiddleClick does. The framework is opened with dlopen, so MacTools
/// doesn't link against it, and nothing runs until the middle click is on.
/// Frames arrive on a framework thread only while fingers are on the pad.
public final class TouchMonitor: Sendable {
    public static let shared = TouchMonitor()

    private struct Device: @unchecked Sendable {
        let pointer: UnsafeMutableRawPointer
    }

    private struct State {
        var fingers = 0
        var tap = ThreeFingerTap()
        var devices: [Device] = []
    }

    private let state = Mutex(State())
    private let log = Log.logger("touch")

    /// How many fingers are on a trackpad right now.
    public var fingers: Int { state.withLock { $0.fingers } }

    /// A physical click happened with these fingers down: it already became a
    /// middle click, so the lift mustn't count as a tap too.
    public func markPressed() { state.withLock { $0.tap.pressed = true } }

    public var isRunning: Bool { state.withLock { !$0.devices.isEmpty } }

    public func start() {
        guard !isRunning, let api = MT.api else { return }
        // The list, and with it every device, is never released, on purpose. Were
        // the framework's own thread to drop the last reference after stop(), it
        // would stop the device a second time and crash. That costs a little
        // memory per wake.
        guard let list = api.createList()?.takeUnretainedValue() else { return }
        var started: [Device] = []
        for i in 0..<CFArrayGetCount(list) {
            guard let raw = CFArrayGetValueAtIndex(list, i) else { continue }
            let device = UnsafeMutableRawPointer(mutating: raw)
            api.register(device, { _, data, count, timestamp, _ in
                TouchMonitor.shared.frame(data, count: Int(count), time: timestamp)
                return 0
            })
            _ = api.start(device, 0)
            started.append(Device(pointer: device))
        }
        state.withLock { $0.devices = started }
        log.notice("Watching \(started.count, privacy: .public) trackpad(s)")
    }

    public func stop() {
        guard let api = MT.api else { return }
        let devices = state.withLock { s in
            defer { s = State() }
            return s.devices
        }
        for device in devices {
            api.unregister(device.pointer, nil)
            api.stop(device.pointer)
        }
    }

    /// Trackpads come and go (a Magic Trackpad connecting, waking from sleep):
    /// start over to pick up the current set.
    public func restart() {
        guard isRunning else { return }
        stop()
        start()
    }

    private func frame(_ data: UnsafeMutableRawPointer?, count: Int, time: Double) {
        var points: [ThreeFingerTap.Point] = []
        if let data, count > 0 {
            for i in 0..<count {
                let touch = data + i * MT.touchStride
                let phase = touch.load(fromByteOffset: MT.stateOffset, as: Int32.self)
                guard MT.touchingStates.contains(phase) else { continue }
                points.append(ThreeFingerTap.Point(
                    x: touch.load(fromByteOffset: MT.positionOffset, as: Float.self),
                    y: touch.load(fromByteOffset: MT.positionOffset + 4, as: Float.self)
                ))
            }
        }
        let tapped = state.withLock { s in
            s.fingers = points.count
            return s.tap.frame(points, at: time)
        }
        if tapped {
            DispatchQueue.main.async { Synth.middleClick() }
        }
    }
}

/// The parts of MultitouchSupport used, looked up at run time.
enum MT {
    typealias Callback = @convention(c) (UnsafeMutableRawPointer?, UnsafeMutableRawPointer?, Int32, Double, Int32) -> Int32

    struct API: @unchecked Sendable {
        let createList: @convention(c) () -> Unmanaged<CFArray>?
        let register: @convention(c) (UnsafeMutableRawPointer?, Callback?) -> Void
        let unregister: @convention(c) (UnsafeMutableRawPointer?, Callback?) -> Void
        let start: @convention(c) (UnsafeMutableRawPointer?, Int32) -> Int32
        let stop: @convention(c) (UnsafeMutableRawPointer?) -> Void
    }

    // MTTouch is 96 bytes: frame, timestamp, path index, state (offset 20),
    // finger and hand id, then the normalised position (offset 32, two floats).
    static let touchStride = 96
    static let stateOffset = 20
    static let positionOffset = 32
    /// makeTouch, touching: a finger that is on the pad, not hovering or lifting.
    static let touchingStates: Set<Int32> = [3, 4]

    static let api: API? = {
        guard let handle = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_LAZY) else {
            Log.logger("touch").error("MultitouchSupport unavailable")
            return nil
        }
        func sym<T>(_ name: String, _: T.Type) -> T? {
            dlsym(handle, name).map { unsafeBitCast($0, to: T.self) }
        }
        guard
            let createList = sym("MTDeviceCreateList", (@convention(c) () -> Unmanaged<CFArray>?).self),
            let register = sym("MTRegisterContactFrameCallback", (@convention(c) (UnsafeMutableRawPointer?, Callback?) -> Void).self),
            let unregister = sym("MTUnregisterContactFrameCallback", (@convention(c) (UnsafeMutableRawPointer?, Callback?) -> Void).self),
            let start = sym("MTDeviceStart", (@convention(c) (UnsafeMutableRawPointer?, Int32) -> Int32).self),
            let stop = sym("MTDeviceStop", (@convention(c) (UnsafeMutableRawPointer?) -> Void).self)
        else {
            Log.logger("touch").error("MultitouchSupport is missing a function")
            return nil
        }
        return API(createList: createList, register: register, unregister: unregister, start: start, stop: stop)
    }()
}

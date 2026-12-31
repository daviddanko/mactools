import Foundation
import IOKit
import IOKit.hid
import MacToolsCore

/// A mouse plugged in or paired right now.
public struct ConnectedMouse: Sendable, Equatable {
    /// Vendor and product ID in hex, `046D:B034`: the same mouse gets the same ID every time.
    public let id: String
    public let name: String

    /// The ID of a HID device in the registry, or nil when it has none.
    static func id(_ service: io_service_t) -> String? {
        func number(_ key: String) -> Int {
            (IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? NSNumber)?.intValue ?? 0
        }
        let vendor = number(kIOHIDVendorIDKey)
        let product = number(kIOHIDProductIDKey)
        guard vendor != 0 || product != 0 else { return nil }
        return String(format: "%04X:%04X", vendor, product)
    }
}

/// Keeps a list of the mice connected, oldest first, from the I/O Registry's
/// notices of devices coming and going. It reads only each device's name and
/// IDs, never its input, so it needs no permission. The built-in trackpad,
/// Magic Trackpad and Magic Mouse are left out: they scroll like a trackpad,
/// and macOS's own setting is the one for them.
@MainActor
public final class MouseWatcher {
    public private(set) var connected: [ConnectedMouse] = []
    public var onChange: (() -> Void)?

    private var port: IONotificationPortRef?
    private var added: io_iterator_t = 0
    private var removed: io_iterator_t = 0
    /// Registry entry → mouse, in the order they came; one mouse can have several entries.
    private var entries: [(entry: UInt64, mouse: ConnectedMouse)] = []
    private let log = Log.logger("mice")

    public init() {}

    public func start() {
        guard port == nil, let port = IONotificationPortCreate(kIOMainPortDefault) else { return }
        self.port = port
        IONotificationPortSetDispatchQueue(port, .main)
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        IOServiceAddMatchingNotification(port, kIOFirstMatchNotification, Self.matching(), mouseAddedCallback, refcon, &added)
        IOServiceAddMatchingNotification(port, kIOTerminatedNotification, Self.matching(), mouseRemovedCallback, refcon, &removed)
        drainAdded()
        drainRemoved()
    }

    private static func matching() -> CFMutableDictionary {
        let dict = IOServiceMatching(kIOHIDDeviceKey) as NSMutableDictionary
        dict[kIOHIDPrimaryUsagePageKey] = kHIDPage_GenericDesktop
        dict[kIOHIDPrimaryUsageKey] = kHIDUsage_GD_Mouse
        return dict as CFMutableDictionary
    }

    fileprivate func drainAdded() {
        var changed = false
        while true {
            let service = IOIteratorNext(added)
            if service == 0 { break }
            defer { IOObjectRelease(service) }
            guard let mouse = Self.mouse(service) else { continue }
            var entry: UInt64 = 0
            IORegistryEntryGetRegistryEntryID(service, &entry)
            guard !entries.contains(where: { $0.entry == entry }) else { continue }
            entries.append((entry, mouse))
            log.notice("Mouse connected: \(mouse.name, privacy: .public) \(mouse.id, privacy: .public)")
            changed = true
        }
        if changed { publish() }
    }

    fileprivate func drainRemoved() {
        var changed = false
        while true {
            let service = IOIteratorNext(removed)
            if service == 0 { break }
            defer { IOObjectRelease(service) }
            var entry: UInt64 = 0
            IORegistryEntryGetRegistryEntryID(service, &entry)
            if let i = entries.firstIndex(where: { $0.entry == entry }) {
                let name = entries[i].mouse.name
                log.notice("Mouse disconnected: \(name, privacy: .public)")
                entries.remove(at: i)
                changed = true
            }
        }
        if changed { publish() }
    }

    private func publish() {
        var list: [ConnectedMouse] = []
        for (_, mouse) in entries {
            list.removeAll { $0.id == mouse.id }
            list.append(mouse)
        }
        guard list != connected else { return }
        connected = list
        onChange?()
    }

    private static func mouse(_ service: io_service_t) -> ConnectedMouse? {
        func property(_ key: String) -> Any? {
            IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
        }
        if (property(kIOHIDBuiltInKey) as? Bool) == true { return nil }
        let name = (property(kIOHIDProductKey) as? String)?.trimmingCharacters(in: .whitespaces) ?? ""
        if name.contains("Trackpad") || name.contains("Magic Mouse") { return nil }
        guard let id = ConnectedMouse.id(service) else { return nil }
        return ConnectedMouse(id: id, name: name.isEmpty ? "Mouse" : name)
    }
}

/// The registry's callbacks arrive on the main queue (set above).
private func mouseAddedCallback(_ refcon: UnsafeMutableRawPointer?, _ iterator: io_iterator_t) {
    guard let refcon else { return }
    nonisolated(unsafe) let pointer = refcon
    MainActor.assumeIsolated {
        Unmanaged<MouseWatcher>.fromOpaque(pointer).takeUnretainedValue().drainAdded()
    }
}

private func mouseRemovedCallback(_ refcon: UnsafeMutableRawPointer?, _ iterator: io_iterator_t) {
    guard let refcon else { return }
    nonisolated(unsafe) let pointer = refcon
    MainActor.assumeIsolated {
        Unmanaged<MouseWatcher>.fromOpaque(pointer).takeUnretainedValue().drainRemoved()
    }
}

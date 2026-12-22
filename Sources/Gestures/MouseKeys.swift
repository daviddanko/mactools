import CoreGraphics
import Foundation
import IOKit
import IOKit.hid
import MacToolsCore

/// Tells whether a key press came from a mouse. Some mice (Trust Vyran) have
/// no real side buttons: they type ⌃← and ⌃→ as a keyboard would, which macOS
/// takes as moving one Space. The event carries the registry ID of the device
/// that sent it, and the registry says whether that device is a mouse, so the
/// same keys on a real keyboard are left alone.
@MainActor
final class MouseKeys {
    /// The sender's registry ID; the field has no public name.
    private static let senderField: UInt32 = 87
    /// Sender → is it a mouse. IDs aren't used again until a restart.
    private var known: [UInt64: Bool] = [:]
    private let log = Log.logger("mice")

    func sent(_ event: CGEvent) -> Bool {
        guard let field = CGEventField(rawValue: Self.senderField) else { return false }
        let sender = UInt64(bitPattern: event.getIntegerValueField(field))
        guard sender != 0 else { return false }
        if let answer = known[sender] { return answer }
        let usage = Self.primaryUsage(sender)
        let answer = usage.map { $0.page == kHIDPage_GenericDesktop && $0.usage == kHIDUsage_GD_Mouse } ?? false
        known[sender] = answer
        log.notice("⌃ + arrow from device \(sender, privacy: .public), usage \(usage.map { "\($0.page)/\($0.usage)" } ?? "not found", privacy: .public), mouse: \(answer, privacy: .public)")
        return answer
    }

    /// The main usage of the HID device the sender belongs to: the sender is
    /// the device's event service, so the device is itself or above it.
    private static func primaryUsage(_ sender: UInt64) -> (page: Int, usage: Int)? {
        var entry = IOServiceGetMatchingService(kIOMainPortDefault, IORegistryEntryIDMatching(sender))
        while entry != 0 {
            if IOObjectConformsTo(entry, kIOHIDDeviceKey) != 0 {
                defer { IOObjectRelease(entry) }
                guard let page = number(entry, kIOHIDPrimaryUsagePageKey), let usage = number(entry, kIOHIDPrimaryUsageKey) else { return nil }
                return (page, usage)
            }
            var parent: io_registry_entry_t = 0
            let result = IORegistryEntryGetParentEntry(entry, kIOServicePlane, &parent)
            IOObjectRelease(entry)
            guard result == KERN_SUCCESS else { return nil }
            entry = parent
        }
        return nil
    }

    private static func number(_ entry: io_registry_entry_t, _ key: String) -> Int? {
        (IORegistryEntryCreateCFProperty(entry, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? NSNumber)?.intValue
    }
}

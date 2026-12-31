import CoreGraphics
import Foundation
import IOKit
import IOKit.hid
import MacToolsCore

/// Tells which device an event came from: the event carries the registry ID of
/// the device that sent it. Two uses:
///  - each scroll follows the setting of the mouse that made it, whatever else
///    is connected;
///  - some mice (Trust Vyran) have no real side buttons: they type ⌃← and ⌃→
///    as a keyboard would, which macOS takes as moving one Space. Knowing the
///    sender is a mouse leaves the same keys on a real keyboard alone.
@MainActor
final class EventSender {
    struct Device {
        /// Vendor and product ID, as in `ConnectedMouse.id`.
        let id: String?
        let isMouse: Bool
    }

    /// The sender's registry ID; the field has no public name.
    private static let senderField: UInt32 = 87
    /// Sender → its device. IDs aren't used again until a restart.
    private var known: [UInt64: Device?] = [:]
    private let log = Log.logger("mice")

    /// The device that sent the event, or nil when the event or the registry
    /// doesn't say (an event another app made, for one).
    func device(_ event: CGEvent) -> Device? {
        guard let field = CGEventField(rawValue: Self.senderField) else { return nil }
        let sender = UInt64(bitPattern: event.getIntegerValueField(field))
        guard sender != 0 else { return nil }
        if let answer = known[sender] { return answer }
        let answer = Self.find(sender)
        known.updateValue(answer, forKey: sender)
        log.notice("Input from device \(sender, privacy: .public): \(answer.map { $0.id ?? "no ID" } ?? "not found", privacy: .public), mouse: \(answer?.isMouse ?? false, privacy: .public)")
        return answer
    }

    /// The HID device the sender belongs to: the sender is the device's event
    /// service, so the device is itself or above it.
    private static func find(_ sender: UInt64) -> Device? {
        var entry = IOServiceGetMatchingService(kIOMainPortDefault, IORegistryEntryIDMatching(sender))
        while entry != 0 {
            if IOObjectConformsTo(entry, kIOHIDDeviceKey) != 0 {
                defer { IOObjectRelease(entry) }
                let isMouse = number(entry, kIOHIDPrimaryUsagePageKey) == kHIDPage_GenericDesktop
                    && number(entry, kIOHIDPrimaryUsageKey) == kHIDUsage_GD_Mouse
                return Device(id: ConnectedMouse.id(entry), isMouse: isMouse)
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

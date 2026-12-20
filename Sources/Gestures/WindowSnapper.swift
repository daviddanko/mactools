import AppKit
import ApplicationServices
import MacToolsCore

/// ⌥⌘← and ⌥⌘→ (or the keys set in Settings), as ⊞← and ⊞→ on Windows: the
/// front window takes the left or right half of its screen; the other arrow
/// puts it back as it was; the same arrow again carries it to the next
/// screen. After a snap the other half offers the other windows on that
/// screen to fill it (`SnapAssist`); Esc there undoes the snap. Dragging a
/// snapped window away with the mouse gives it its old size back. Windows
/// are moved through Accessibility.
@MainActor
final class WindowSnapper {
    var keys: SnapKeys = .commandOption
    var assistOn = true

    /// Where a window was before MacTools snapped it, and where the snap left
    /// it: it's put back only while it's still where the snap left it.
    private var remembered: [CGWindowID: (original: CGRect, snapped: CGRect)] = [:]
    private let assist = SnapAssist()
    private let log = Log.logger("snap")

    /// A press on a window MacTools snapped, watched until the drag shows
    /// whether it moves the window.
    private struct Drag {
        let id: CGWindowID
        let pid: pid_t
        let start: CGRect
        let from: CGPoint
    }
    private var drag: Drag?

    /// True when the key press was a snap, and is swallowed.
    func handle(_ event: CGEvent, flags: CGEventFlags) -> Bool {
        guard flags == keys.flags else { return false }
        let side: SnapSide
        switch CGKeyCode(event.getIntegerValueField(.keyboardEventKeycode)) {
        case KeyCode.left: side = .left
        case KeyCode.right: side = .right
        default: return false
        }
        if event.getIntegerValueField(.keyboardEventAutorepeat) == 0 { snapFrontWindow(side) }
        return true
    }

    func cancel() {
        assist.close()
        drag = nil
    }

    /// Left button presses, drags and releases. Only a press on a snapped
    /// window is followed, and only for its first 40 points: a window drag
    /// moves the window at once, so a drag that hasn't by then selects text
    /// or the like.
    func mouse(_ type: CGEventType, at point: CGPoint) {
        switch type {
        case .leftMouseDown:
            drag = remembered.isEmpty ? nil : grab(at: point)
        case .leftMouseDragged:
            guard let drag else { return }
            guard let now = Self.bounds(of: drag.id) else {
                self.drag = nil
                return
            }
            if SnapLogic.isMove(from: drag.start, to: now) {
                self.drag = nil
                Task { @MainActor [weak self] in self?.unsnap(drag) }
            } else if now.size != drag.start.size || hypot(point.x - drag.from.x, point.y - drag.from.y) > 40 {
                self.drag = nil
            }
        default:
            drag = nil
        }
    }

    /// The snapped window under the cursor, if the press is on one that is
    /// still where the snap left it.
    private func grab(at point: CGPoint) -> Drag? {
        guard let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return nil }
        for entry in info {
            guard (entry[kCGWindowAlpha as String] as? Double ?? 1) > 0,
                  let dict = entry[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: dict as CFDictionary),
                  bounds.contains(point) else { continue }
            guard (entry[kCGWindowLayer as String] as? Int) == 0,
                  let id = entry[kCGWindowNumber as String] as? CGWindowID,
                  let pid = entry[kCGWindowOwnerPID as String] as? pid_t,
                  pid != ProcessInfo.processInfo.processIdentifier,
                  let memory = remembered[id], SnapLogic.close(bounds, memory.snapped) else { return nil }
            return Drag(id: id, pid: pid, start: bounds, from: point)
        }
        return nil
    }

    private static func bounds(of id: CGWindowID) -> CGRect? {
        guard let info = CGWindowListCopyWindowInfo(.optionIncludingWindow, id) as? [[String: Any]],
              let dict = info.first?[kCGWindowBounds as String] as? NSDictionary else { return nil }
        return CGRect(dictionaryRepresentation: dict as CFDictionary)
    }

    /// Out of the event tap's callback, so the tap isn't held up.
    private func unsnap(_ drag: Drag) {
        guard let memory = remembered[drag.id],
              let window = AXWindows.window(drag.pid, id: drag.id),
              let now = AXWindows.frame(of: window),
              let cursor = CGEvent(source: nil)?.location else { return }
        assist.close()
        AXWindows.setFrame(window, SnapLogic.unsnapped(memory.original.size, from: now, cursor: cursor), pid: drag.pid)
        remembered[drag.id] = nil
        log.info("Window \(drag.id) dragged off its half, old size back")
    }

    private func snapFrontWindow(_ side: SnapSide) {
        assist.close()
        // MacTools's own windows answer Accessibility on the main thread, which is busy here.
        guard let app = NSWorkspace.shared.frontmostApplication,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return }
        let pid = app.processIdentifier
        guard let window = AXWindows.focused(pid), !AXWindows.isFullScreen(window),
              let frame = AXWindows.frame(of: window) else { return }
        let screens = SnapScreen.all()
        guard let index = SnapScreen.index(for: frame, in: screens) else { return }
        let id = AXWindowID.of(window)
        let snapped = SnapLogic.side(of: frame, in: screens[index].visible)
        let memory = id.flatMap { remembered[$0] }
        let canRestore = memory.map { SnapLogic.close(frame, $0.snapped) } ?? false

        switch SnapLogic.move(pressed: side, snapped: snapped, canRestore: canRestore, screen: index, screens: screens.count) {
        case .none:
            return
        case .restore:
            guard let memory, let id else { return }
            AXWindows.setFrame(window, memory.original, pid: pid)
            remembered[id] = nil
            log.info("Restored window \(id)")
        case .snap(let to, let screenIndex):
            let screen = screens[screenIndex]
            let original: CGRect? = canRestore ? memory?.original : (snapped == nil ? frame : nil)
            AXWindows.setFrame(window, SnapLogic.half(to, of: screen.visible), pid: pid)
            let actual = AXWindows.frame(of: window) ?? SnapLogic.half(to, of: screen.visible)
            if let id {
                remembered[id] = original.map { (original: $0, snapped: actual) }
                log.info("Snapped window \(id) to the \(to == .left ? "left" : "right", privacy: .public) half of screen \(screenIndex)")
                if assistOn {
                    offer(to.other, on: screen, excluding: id) { [weak self] in
                        self?.undo(window, id: id, pid: pid, to: original ?? frame, snapped: actual)
                    }
                }
            }
        }
    }

    /// Shows the other windows on the screen in its other half, unless a
    /// window fills that half already.
    private func offer(_ side: SnapSide, on screen: SnapScreen, excluding id: CGWindowID, onCancel: @escaping () -> Void) {
        let half = SnapLogic.half(side, of: screen.visible)
        let (windows, taken) = Self.windows(on: screen, excluding: id, filling: half)
        guard !taken, !windows.isEmpty else { return }
        let cocoa = screen.cocoa(half)
        assist.offer(windows, in: cocoa, onPick: { [weak self] window in
            self?.fill(half, with: window)
        }, onCancel: onCancel)
    }

    /// Esc in Snap Assist: the window goes back to where it was before the
    /// snap (or before the snaps that carried it here), unless it has been
    /// moved since.
    private func undo(_ window: AXUIElement, id: CGWindowID, pid: pid_t, to frame: CGRect, snapped: CGRect) {
        guard let now = AXWindows.frame(of: window), SnapLogic.close(now, snapped) else { return }
        AXWindows.setFrame(window, frame, pid: pid)
        remembered[id] = nil
        log.info("Snap of window \(id) cancelled")
    }

    private func fill(_ half: CGRect, with window: SwitcherWindow) {
        guard let element = AXWindows.window(window.pid, id: window.id) else { return }
        let frame = AXWindows.frame(of: element)
        AXWindows.setFrame(element, half, pid: window.pid)
        if let frame { remembered[window.id] = (original: frame, snapped: AXWindows.frame(of: element) ?? half) }
        WindowSwitcher.focus(window)
        log.info("Filled the other half with window \(window.id)")
    }

    /// The windows on a screen, front to back, but `id`; and whether one of
    /// them fills `half` already.
    static func windows(on screen: SnapScreen, excluding id: CGWindowID, filling half: CGRect) -> (windows: [SwitcherWindow], taken: Bool) {
        guard let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return ([], false) }
        let own = ProcessInfo.processInfo.processIdentifier
        var apps: [pid_t: NSRunningApplication] = [:]
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
            apps[app.processIdentifier] = app
        }
        var windows: [SwitcherWindow] = []
        var taken = false
        for entry in info {
            guard let number = entry[kCGWindowNumber as String] as? CGWindowID, number != id,
                  let pid = entry[kCGWindowOwnerPID as String] as? pid_t, pid != own,
                  let app = apps[pid],
                  (entry[kCGWindowLayer as String] as? Int) == 0,
                  (entry[kCGWindowAlpha as String] as? Double ?? 1) > 0,
                  let dict = entry[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: dict as CFDictionary),
                  bounds.width >= 120, bounds.height >= 80,
                  screen.frame.contains(CGPoint(x: bounds.midX, y: bounds.midY)) else { continue }
            if SnapLogic.close(bounds, half) { taken = true }
            let title = entry[kCGWindowName as String] as? String ?? ""
            windows.append(SwitcherWindow(id: number, pid: pid, title: title, app: app.localizedName ?? "", icon: app.icon))
        }
        return (Array(windows.prefix(SnapAssist.maxWindows)), taken)
    }
}

extension SnapKeys {
    var flags: CGEventFlags {
        switch self {
        case .commandOption: [.maskCommand, .maskAlternate]
        case .controlOption: [.maskControl, .maskAlternate]
        case .controlCommand: [.maskControl, .maskCommand]
        }
    }
}

/// A screen in Accessibility's coordinates (top-left origin, from the top
/// left of the main screen), with its AppKit self for placing panels.
struct SnapScreen {
    let screen: NSScreen
    let frame: CGRect
    let visible: CGRect
    /// The main screen's height, to turn the coordinates over.
    let flipHeight: CGFloat

    /// Every screen, left to right.
    static func all() -> [SnapScreen] {
        guard let primary = NSScreen.screens.first else { return [] }
        let height = primary.frame.maxY
        return NSScreen.screens.map {
            SnapScreen(screen: $0, frame: flip($0.frame, height), visible: flip($0.visibleFrame, height), flipHeight: height)
        }
        .sorted { $0.frame.minX < $1.frame.minX }
    }

    /// The screen holding the window's middle, or the one it overlaps most.
    static func index(for frame: CGRect, in screens: [SnapScreen]) -> Int? {
        let middle = CGPoint(x: frame.midX, y: frame.midY)
        if let i = screens.firstIndex(where: { $0.frame.contains(middle) }) { return i }
        let areas = screens.map { s -> CGFloat in
            let r = s.frame.intersection(frame)
            return r.isNull ? 0 : r.width * r.height
        }
        guard let best = areas.indices.max(by: { areas[$0] < areas[$1] }), areas[best] > 0 else { return nil }
        return best
    }

    /// A rectangle in Accessibility's coordinates, in AppKit's.
    func cocoa(_ rect: CGRect) -> CGRect {
        Self.flip(rect, flipHeight)
    }

    private static func flip(_ r: CGRect, _ height: CGFloat) -> CGRect {
        CGRect(x: r.minX, y: height - r.maxY, width: r.width, height: r.height)
    }
}

/// Reading and moving other apps' windows through Accessibility.
enum AXWindows {
    static func focused(_ pid: pid_t) -> AXUIElement? {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.5)
        return element(app, kAXFocusedWindowAttribute)
    }

    static func window(_ pid: pid_t, id: CGWindowID) -> AXUIElement? {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.5)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &value) == .success,
              let windows = value as? [AXUIElement] else { return nil }
        return windows.first { AXWindowID.of($0) == id }
    }

    static func isFullScreen(_ window: AXUIElement) -> Bool {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(window, "AXFullScreen" as CFString, &value) == .success else { return false }
        return (value as? Bool) == true
    }

    static func frame(of window: AXUIElement) -> CGRect? {
        guard let position = axValue(window, kAXPositionAttribute), let size = axValue(window, kAXSizeAttribute) else { return nil }
        var point = CGPoint.zero
        var extent = CGSize.zero
        guard AXValueGetValue(position, .cgPoint, &point), AXValueGetValue(size, .cgSize, &extent) else { return nil }
        return CGRect(origin: point, size: extent)
    }

    /// Size, position, then size again: a window moving to a smaller screen
    /// may not take the whole size until it's there. An app's Enhanced User
    /// Interface (on while VoiceOver or some window tools run) animates every
    /// change, so it's off for the move.
    static func setFrame(_ window: AXUIElement, _ rect: CGRect, pid: pid_t) {
        let app = AXUIElementCreateApplication(pid)
        var enhanced: CFTypeRef?
        let wasEnhanced = AXUIElementCopyAttributeValue(app, "AXEnhancedUserInterface" as CFString, &enhanced) == .success && (enhanced as? Bool) == true
        if wasEnhanced { AXUIElementSetAttributeValue(app, "AXEnhancedUserInterface" as CFString, kCFBooleanFalse) }
        defer {
            if wasEnhanced { AXUIElementSetAttributeValue(app, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue) }
        }
        AXUIElementSetMessagingTimeout(window, 0.5)
        var size = rect.size
        var origin = rect.origin
        guard let sizeValue = AXValueCreate(.cgSize, &size), let originValue = AXValueCreate(.cgPoint, &origin) else { return }
        AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, sizeValue)
        AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, originValue)
        AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, sizeValue)
    }

    private static func element(_ parent: AXUIElement, _ attribute: String) -> AXUIElement? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(parent, attribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return unsafeBitCast(value, to: AXUIElement.self)
    }

    private static func axValue(_ window: AXUIElement, _ attribute: String) -> AXValue? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(window, attribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        return unsafeBitCast(value, to: AXValue.self)
    }
}

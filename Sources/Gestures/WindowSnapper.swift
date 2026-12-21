import AppKit
import ApplicationServices
import MacToolsCore

/// ⌥⌘← and ⌥⌘→ (or the keys set in Settings), as ⊞← and ⊞→ on Windows: the
/// front window takes the left or right half of its screen; the other arrow
/// puts it back as it was; the same arrow again carries it to the next
/// screen. After a snap the other half offers the other windows on that
/// screen to fill it (`SnapAssist`); Esc there undoes the snap. Dragging a
/// snapped window away with the mouse gives it its old size back.
///
/// Snaps, Snap Assist's fill and restores go through the app's own Window →
/// Move & Resize menu (macOS's tiling, fn⌃←, fn⌃→ and fn⌃R), so they animate
/// as macOS's do and macOS itself gives a dragged-off window its size back.
/// A window carried to another screen goes there at its old size first, so
/// that's the size it gets back there. Apps without that menu are set
/// through Accessibility, and MacTools follows the drag itself.
@MainActor
final class WindowSnapper {
    var keys: SnapKeys = .commandOption
    var assistOn = true

    /// Where a window was before MacTools snapped it, and where the snap left
    /// it: it's put back only while it's still where the snap left it.
    /// `restorable` is false for a window that was on a half already, which
    /// the other arrow carries across rather than puts back; Esc in Snap
    /// Assist still puts it back. `native` snaps were macOS's tiling.
    private struct Memory {
        let original: CGRect
        let snapped: CGRect
        let side: SnapSide
        let native: Bool
        let restorable: Bool
    }
    private var remembered: [CGWindowID: Memory] = [:]
    /// Windows whose tiling animation is still running: keys for them wait.
    private var settling: Set<CGWindowID> = []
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
        if event.getIntegerValueField(.keyboardEventAutorepeat) == 0 {
            Task { @MainActor [weak self] in await self?.snapFrontWindow(side) }
        }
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
                  let memory = remembered[id], memory.restorable, !memory.native,
                  SnapLogic.close(bounds, memory.snapped) else { return nil }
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

    private func snapFrontWindow(_ side: SnapSide) async {
        let panelWasOpen = assist.isOpen
        assist.close()
        // MacTools's own windows answer Accessibility on the main thread, which is busy here.
        guard let app = NSWorkspace.shared.frontmostApplication,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return }
        let pid = app.processIdentifier
        guard let window = AXWindows.focused(pid), !AXWindows.isFullScreen(window),
              let frame = AXWindows.frame(of: window) else { return }
        let id = AXWindowID.of(window)
        if let id, settling.contains(id) { return }
        let screens = SnapScreen.all()
        guard let index = SnapScreen.index(for: frame, in: screens) else { return }
        let memory = id.flatMap { remembered[$0] }
        let stillSnapped = memory.map { SnapLogic.close(frame, $0.snapped) } ?? false
        let canRestore = stillSnapped && memory?.restorable == true
        let snapped = stillSnapped ? memory?.side : SnapLogic.side(of: frame, in: screens[index].visible)

        switch SnapLogic.move(pressed: side, snapped: snapped, canRestore: canRestore, screen: index, screens: screens.count) {
        case .none:
            return
        case .restore:
            guard let memory, let id else { return }
            remembered[id] = nil
            await restore(id, pid: pid, memory: memory, from: frame, panelWasOpen: panelWasOpen)
            log.info("Restored window \(id)")
        case .snap(let to, let screenIndex):
            let screen = screens[screenIndex]
            let target = SnapLogic.half(to, of: screen.visible)
            guard let id else {
                AXWindows.setFrame(window, target, pid: pid)
                return
            }
            let original = (canRestore ? memory?.original : nil) ?? frame
            let restorable = canRestore || snapped == nil
            settling.insert(id)
            var start = frame
            if screenIndex != index {
                AXWindows.setFrame(window, SnapLogic.centered(original.size, in: screen.visible), pid: pid)
                start = AXWindows.frame(of: window) ?? start
            }
            let (actual, native) = await tile(to, id, pid: pid, from: start, fallback: target, panelWasOpen: panelWasOpen)
            settling.remove(id)
            remembered[id] = Memory(original: original, snapped: actual, side: to, native: native, restorable: restorable)
            log.info("Snapped window \(id) to the \(to == .left ? "left" : "right", privacy: .public) half of screen \(screenIndex)\(native ? "" : ", set directly", privacy: .public)")
            if assistOn {
                offer(to.other, on: screen, excluding: id) { [weak self] in
                    Task { @MainActor [weak self] in await self?.undo(id, pid: pid) }
                }
            }
        }
    }

    /// macOS's tiling for one half, with the window made key first (the menu
    /// acts on the key window); set directly when the app has no such item
    /// or it did nothing. Where the window ended up, and whether macOS did it.
    private func tile(_ side: SnapSide, _ id: CGWindowID, pid: pid_t, from start: CGRect, fallback: CGRect, panelWasOpen: Bool) async -> (CGRect, Bool) {
        await makeKey(id, pid: pid, panelWasOpen: panelWasOpen)
        if AXTile.press(side == .left ? .left : .right, pid: pid), let now = await settled(id, pid: pid, from: start) {
            return (now, true)
        }
        guard let window = AXWindows.window(pid, id: id) else { return (fallback, false) }
        await AXWindows.animate(window, from: start, to: fallback, pid: pid)
        return (AXWindows.frame(of: window) ?? fallback, false)
    }

    /// Back to the size before the snap: through macOS's Return to Previous
    /// Size when macOS snapped it, so it animates; else set directly.
    private func restore(_ id: CGWindowID, pid: pid_t, memory: Memory, from start: CGRect, panelWasOpen: Bool) async {
        settling.insert(id)
        defer { settling.remove(id) }
        if memory.native {
            await makeKey(id, pid: pid, panelWasOpen: panelWasOpen)
            if AXTile.press(.restore, pid: pid), await settled(id, pid: pid, from: start) != nil { return }
        }
        guard let window = AXWindows.window(pid, id: id) else { return }
        await AXWindows.animate(window, from: start, to: memory.original, pid: pid)
    }

    /// Makes the window its app's key window, with the app in front: after
    /// Snap Assist (a panel that takes the keys) closes, or for the window
    /// picked there.
    private func makeKey(_ id: CGWindowID, pid: pid_t, panelWasOpen: Bool) async {
        if panelWasOpen { try? await Task.sleep(for: .milliseconds(60)) }
        for _ in 0..<12 {
            if NSWorkspace.shared.frontmostApplication?.processIdentifier == pid,
               let focused = AXWindows.focused(pid), AXWindowID.of(focused) == id { return }
            AXUIElementSetAttributeValue(AXUIElementCreateApplication(pid), kAXFrontmostAttribute as CFString, kCFBooleanTrue)
            if let window = AXWindows.window(pid, id: id) {
                AXUIElementSetAttributeValue(window, kAXMainAttribute as CFString, kCFBooleanTrue)
                AXUIElementPerformAction(window, kAXRaiseAction as CFString)
            }
            try? await Task.sleep(for: .milliseconds(30))
        }
    }

    /// Waits out macOS's tiling animation: where the window settled, or nil
    /// if it didn't move.
    private func settled(_ id: CGWindowID, pid: pid_t, from start: CGRect) async -> CGRect? {
        var last: CGRect?
        var moved = false
        for step in 1...16 {
            try? await Task.sleep(for: .milliseconds(50))
            guard let window = AXWindows.window(pid, id: id), let now = AXWindows.frame(of: window) else { return nil }
            if now != start { moved = true }
            if moved, now == last { return now }
            if !moved, step >= 8 { return nil }
            last = now
        }
        return moved ? last : nil
    }

    /// Shows the other windows on the screen in its other half, unless a
    /// window fills that half already.
    private func offer(_ side: SnapSide, on screen: SnapScreen, excluding id: CGWindowID, onCancel: @escaping () -> Void) {
        let half = SnapLogic.half(side, of: screen.visible)
        let (windows, taken) = Self.windows(on: screen, excluding: id, filling: half)
        guard !taken, !windows.isEmpty else { return }
        let cocoa = screen.cocoa(half)
        assist.offer(windows, in: cocoa, onPick: { [weak self] window in
            Task { @MainActor [weak self] in await self?.fill(half, side: side, with: window) }
        }, onCancel: onCancel)
    }

    /// Esc in Snap Assist: the window glides back to where it was before the
    /// snap, unless it has been moved since. MacTools moves it itself rather
    /// than through Return to Previous Size, which put it back in one jump.
    private func undo(_ id: CGWindowID, pid: pid_t) async {
        for _ in 0..<20 where settling.contains(id) {
            try? await Task.sleep(for: .milliseconds(50))
        }
        guard !settling.contains(id), let memory = remembered[id],
              let window = AXWindows.window(pid, id: id),
              let now = AXWindows.frame(of: window), SnapLogic.close(now, memory.snapped) else { return }
        remembered[id] = nil
        settling.insert(id)
        await AXWindows.animate(window, from: now, to: memory.original, pid: pid)
        settling.remove(id)
        log.info("Snap of window \(id) cancelled")
    }

    /// The window picked in Snap Assist takes the other half, the same way
    /// as the first: through macOS's tiling, so a drag gives it its size back.
    private func fill(_ half: CGRect, side: SnapSide, with window: SwitcherWindow) async {
        guard !settling.contains(window.id),
              let element = AXWindows.window(window.pid, id: window.id),
              let frame = AXWindows.frame(of: element) else { return }
        WindowSwitcher.focus(window)
        settling.insert(window.id)
        let (actual, native) = await tile(side, window.id, pid: window.pid, from: frame, fallback: half, panelWasOpen: true)
        settling.remove(window.id)
        remembered[window.id] = Memory(original: frame, snapped: actual, side: side, native: native, restorable: true)
        log.info("Filled the other half with window \(window.id)\(native ? "" : ", set directly", privacy: .public)")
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

/// macOS's own tiling, through the frontmost app's Window → Move & Resize
/// menu: the items whose shortcuts are fn⌃←, fn⌃→ and fn⌃R. Pressing them
/// acts on the app's key window, animated, and macOS remembers the size it
/// had so a drag gives it back. Found once per app; apps without them (no
/// standard Window menu) get nothing and are moved directly.
@MainActor
enum AXTile {
    private static var items: [pid_t: [TileAction: AXUIElement]] = [:]

    static func press(_ action: TileAction, pid: pid_t) -> Bool {
        if let cached = items[pid] {
            guard let item = cached[action] else { return false }
            if AXUIElementPerformAction(item, kAXPressAction as CFString) == .success { return true }
        }
        let found = find(pid)
        items[pid] = found
        guard let item = found[action] else { return false }
        return AXUIElementPerformAction(item, kAXPressAction as CFString) == .success
    }

    /// Looks two menus deep, from the right where the Window menu is: in a
    /// submenu holding both the ← and → items.
    private static func find(_ pid: pid_t) -> [TileAction: AXUIElement] {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.5)
        guard let bar = AXTree.element(app, kAXMenuBarAttribute) else { return [:] }
        for top in AXTree.children(bar).reversed() {
            for menu in AXTree.children(top) {
                for entry in AXTree.children(menu) {
                    for submenu in AXTree.children(entry) {
                        var found: [TileAction: AXUIElement] = [:]
                        for item in AXTree.children(submenu) {
                            guard let action = SnapLogic.tileAction(
                                modifiers: AXTree.int(item, "AXMenuItemCmdModifiers"),
                                key: AXTree.int(item, "AXMenuItemCmdVirtualKey"),
                                glyph: AXTree.int(item, "AXMenuItemCmdGlyph"),
                                char: AXTree.string(item, "AXMenuItemCmdChar")
                            ), found[action] == nil else { continue }
                            found[action] = item
                        }
                        guard found[.left] != nil, found[.right] != nil else { continue }
                        if found[.restore] == nil { found[.restore] = restoreItem(in: menu) }
                        return found
                    }
                }
            }
        }
        return [:]
    }

    /// Return to Previous Size, if it isn't beside ← and →: anywhere in the
    /// same top menu, one submenu deep.
    private static func restoreItem(in menu: AXUIElement) -> AXUIElement? {
        for entry in AXTree.children(menu) {
            if isRestore(entry) { return entry }
            for submenu in AXTree.children(entry) {
                if let item = AXTree.children(submenu).first(where: isRestore) { return item }
            }
        }
        return nil
    }

    private static func isRestore(_ item: AXUIElement) -> Bool {
        SnapLogic.tileAction(
            modifiers: AXTree.int(item, "AXMenuItemCmdModifiers"),
            key: AXTree.int(item, "AXMenuItemCmdVirtualKey"),
            glyph: AXTree.int(item, "AXMenuItemCmdGlyph"),
            char: AXTree.string(item, "AXMenuItemCmdChar")
        ) == .restore
    }
}

enum AXTree {
    static func element(_ parent: AXUIElement, _ attribute: String) -> AXUIElement? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(parent, attribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return unsafeBitCast(value, to: AXUIElement.self)
    }

    static func children(_ element: AXUIElement) -> [AXUIElement] {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &value) == .success else { return [] }
        return value as? [AXUIElement] ?? []
    }

    static func int(_ element: AXUIElement, _ attribute: String) -> Int? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else { return nil }
        return (value as? NSNumber)?.intValue
    }

    static func string(_ element: AXUIElement, _ attribute: String) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else { return nil }
        return value as? String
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

    /// Glides a window from one frame to another over a quarter second,
    /// easing out, a step every frame or so; it lands exactly on `to`.
    @MainActor
    static func animate(_ window: AXUIElement, from: CGRect, to: CGRect, pid: pid_t, duration: Double = 0.25) async {
        let app = AXUIElementCreateApplication(pid)
        var enhanced: CFTypeRef?
        let wasEnhanced = AXUIElementCopyAttributeValue(app, "AXEnhancedUserInterface" as CFString, &enhanced) == .success && (enhanced as? Bool) == true
        if wasEnhanced { AXUIElementSetAttributeValue(app, "AXEnhancedUserInterface" as CFString, kCFBooleanFalse) }
        AXUIElementSetMessagingTimeout(window, 0.5)
        let clock = ContinuousClock()
        let start = clock.now
        while true {
            let elapsed = start.duration(to: clock.now)
            let t = min(Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18, duration) / duration
            guard t < 1 else { break }
            let rect = SnapLogic.between(from, to, at: SnapLogic.easeOut(t))
            var origin = rect.origin
            var size = rect.size
            if let originValue = AXValueCreate(.cgPoint, &origin), let sizeValue = AXValueCreate(.cgSize, &size) {
                AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, originValue)
                AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, sizeValue)
            }
            try? await Task.sleep(for: .milliseconds(10))
        }
        if wasEnhanced { AXUIElementSetAttributeValue(app, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue) }
        setFrame(window, to, pid: pid)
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

import AppKit
import ApplicationServices
import MacToolsCore
import SwiftUI

/// One window of another app, for the switcher.
struct SwitcherWindow: Identifiable, Equatable {
    let id: CGWindowID
    let pid: pid_t
    let title: String
    let app: String
    let icon: NSImage?

    static func == (a: Self, b: Self) -> Bool { a.id == b.id }
}

/// ⌘Tab: every window, not just every app, in place of macOS's app switcher, as
/// in AltTab. Hold ⌘ and press Tab to go forward (⇧ to go back, ← → work too),
/// let go of ⌘ to switch, Esc to cancel, or click a window; the mouse moving
/// over an icon selects it. Windows are in the order they were used
/// (`WindowHistory`), so a quick ⌘Tab switches to the previous window, and
/// another goes back, without showing anything; the panel only appears when ⌘
/// is held. The tap swallows the Tab, so the Dock never sees it.
@MainActor
final class WindowSwitcher {
    static let showDelay: TimeInterval = 0.12

    private let model = SwitcherModel()
    private var panel: NSPanel?
    /// The SwiftUI content inside the glass, measured to size the panel.
    private var host: NSView?
    private var showTimer: Timer?
    private var open = false
    private var swallowMouseUp = false
    private let log = Log.logger("switcher")

    /// True when the event belonged to the switcher and is swallowed.
    func handle(_ type: CGEventType, _ event: CGEvent, flags: CGEventFlags) -> Bool {
        if type == .flagsChanged {
            if open && !flags.contains(.maskCommand) { commit() }
            return false
        }
        let key = CGKeyCode(event.getIntegerValueField(.keyboardEventKeycode))
        if !open {
            guard key == KeyCode.tab, flags.subtracting(.maskShift) == .maskCommand else { return false }
            WindowHistory.shared.noteFront()
            let windows = SwitcherOrder.mostRecentFirst(Self.listWindows(), recent: WindowHistory.shared.recent, id: \.id)
            guard !windows.isEmpty else { return false }
            model.windows = windows
            model.cursor = SwitcherCursor(count: windows.count)
            model.strip = SwitcherStrip(count: windows.count, available: Self.availableWidth())
            if flags.contains(.maskShift) { model.cursor.previous(); model.cursor.previous() }
            open = true
            showTimer = Timer.scheduledTimer(withTimeInterval: Self.showDelay, repeats: false) { [weak self] _ in
                MainActor.assumeIsolated { self?.show() }
            }
            return true
        }
        switch key {
        case KeyCode.tab:
            if flags.contains(.maskShift) { model.cursor.previous() } else { model.cursor.next() }
        case KeyCode.right: model.cursor.next()
        case KeyCode.left: model.cursor.previous()
        case KeyCode.returnKey: commit()
        case KeyCode.escape: cancel()
        default: break
        }
        return true
    }

    /// A click while the switcher is open, at a point in the event tap's
    /// coordinates (top-left origin). The panel belongs to a background app and
    /// never becomes key, so it doesn't get clicks itself: the tap does, and
    /// swallows them. A click on an icon switches to its window, a click
    /// anywhere else closes the switcher. The matching mouse-up is swallowed too.
    func handleMouse(_ type: CGEventType, at point: CGPoint) -> Bool {
        if type == .leftMouseUp {
            defer { swallowMouseUp = false }
            return swallowMouseUp
        }
        guard open else { return false }
        swallowMouseUp = true
        guard let panel, panel.isVisible, let primary = NSScreen.screens.first else {
            cancel()
            return true
        }
        if let index = iconIndex(at: point, panel: panel, primary: primary) {
            pick(model.windows[index])
        } else {
            cancel()
        }
        return true
    }

    /// The mouse moved: as in macOS's own switcher, an icon under it becomes
    /// the selected one. Only real movement counts, so a panel that opens under
    /// a still mouse keeps its selection.
    func handleMove(at point: CGPoint) {
        guard open, let panel, panel.isVisible, let primary = NSScreen.screens.first,
              let index = iconIndex(at: point, panel: panel, primary: primary, rowOnly: true),
              index != model.cursor.index
        else { return }
        model.cursor.select(index)
    }

    /// The icon at a point in the tap's coordinates (top-left origin), or nil.
    /// `rowOnly` limits it to the band of the icons, not the label below.
    private func iconIndex(at point: CGPoint, panel: NSPanel, primary: NSScreen, rowOnly: Bool = false) -> Int? {
        let cocoa = CGPoint(x: point.x, y: primary.frame.maxY - point.y)
        guard panel.frame.contains(cocoa) else { return nil }
        if rowOnly {
            let top = panel.frame.maxY - SwitcherStrip.verticalPadding - (model.anyTitles ? SwitcherView.titleLine : 0)
            guard cocoa.y <= top, cocoa.y >= top - model.strip.cell else { return nil }
        }
        guard let index = model.strip.index(atX: cocoa.x - panel.frame.minX), model.windows.indices.contains(index) else { return nil }
        return index
    }

    func cancel() {
        open = false
        showTimer?.invalidate()
        showTimer = nil
        panel?.orderOut(nil)
    }

    private func commit() {
        let chosen = model.windows.indices.contains(model.cursor.index) ? model.windows[model.cursor.index] : nil
        cancel()
        if let chosen { Self.focus(chosen) }
    }

    private func pick(_ window: SwitcherWindow) {
        cancel()
        Self.focus(window)
    }

    private func show() {
        guard open else { return }
        let panel = self.panel ?? makePanel()
        self.panel = panel
        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        guard let screen else { return }
        model.strip = SwitcherStrip(count: model.windows.count, available: screen.visibleFrame.width - 80)
        let host = self.host
        host?.layoutSubtreeIfNeeded()
        let size = host?.fittingSize ?? CGSize(width: model.strip.width, height: 160)
        panel.setFrame(CGRect(x: screen.frame.midX - size.width / 2, y: screen.frame.midY - size.height / 2, width: size.width, height: size.height), display: true)
        panel.orderFrontRegardless()
    }

    private static func availableWidth() -> Double {
        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        return (screen?.visibleFrame.width ?? 1280) - 80
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(contentRect: CGRect(x: 0, y: 0, width: 600, height: 200), styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: true)
        panel.level = .popUpMenu
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        let host = NSHostingView(rootView: SwitcherView(model: model))
        host.sizingOptions = [.intrinsicContentSize]
        // Liquid Glass, like macOS's own panel, with no tint of its own, so it
        // is as clear or as frosted as the Liquid Glass slider in System
        // Settings → Appearance makes it.
        let bounds = panel.contentLayoutRect
        let glass = NSGlassEffectView(frame: bounds)
        glass.cornerRadius = SwitcherView.panelRadius
        glass.autoresizingMask = [.width, .height]
        host.frame = bounds
        host.autoresizingMask = [.width, .height]
        glass.contentView = host
        let shape = NSView(frame: bounds)
        shape.wantsLayer = true
        shape.layer?.cornerRadius = SwitcherView.panelRadius
        shape.layer?.cornerCurve = .continuous
        shape.layer?.masksToBounds = true
        shape.addSubview(glass)
        panel.contentView = shape
        self.host = host
        return panel
    }

    // MARK: - Windows

    /// Every normal window of a regular app, front to back, on any Space and
    /// minimised ones too. Titles come from the Screen Recording access MacTools
    /// already has. An app with several windows is checked against
    /// Accessibility and the Spaces, so a window it keeps unseen is left out
    /// (see `SwitcherFilter`); apps with one window skip that, to stay quick.
    static func listWindows() -> [SwitcherWindow] {
        guard let info = CGWindowListCopyWindowInfo([.optionAll, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return [] }
        let own = ProcessInfo.processInfo.processIdentifier
        var apps: [pid_t: NSRunningApplication] = [:]
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
            apps[app.processIdentifier] = app
        }
        var seen = Set<CGWindowID>()
        var candidates: [(window: SwitcherWindow, onScreen: Bool, size: CGSize)] = []
        for entry in info {
            guard
                let id = entry[kCGWindowNumber as String] as? CGWindowID,
                let pid = entry[kCGWindowOwnerPID as String] as? pid_t, pid != own,
                let app = apps[pid],
                (entry[kCGWindowLayer as String] as? Int) == 0,
                let title = entry[kCGWindowName as String] as? String, !title.isEmpty,
                let boundsDict = entry[kCGWindowBounds as String] as? NSDictionary,
                let bounds = CGRect(dictionaryRepresentation: boundsDict as CFDictionary),
                bounds.width >= 120, bounds.height >= 80,
                (entry[kCGWindowAlpha as String] as? Double ?? 1) > 0,
                seen.insert(id).inserted
            else { continue }
            let onScreen = entry[kCGWindowIsOnscreen as String] as? Bool ?? false
            candidates.append((SwitcherWindow(id: id, pid: pid, title: title, app: app.localizedName ?? "", icon: app.icon), onScreen, bounds.size))
        }
        var perApp: [pid_t: Int] = [:]
        for candidate in candidates { perApp[candidate.window.pid, default: 0] += 1 }
        var accessibility: [pid_t: Set<CGWindowID>?] = [:]
        var shown: [(pid: pid_t, title: String, size: CGSize)] = []
        let kept = candidates.compactMap { candidate -> SwitcherWindow? in
            let window = candidate.window
            guard perApp[window.pid, default: 0] > 1 else { return window }
            if accessibility[window.pid] == nil { accessibility[window.pid] = .some(accessibilityWindows(window.pid)) }
            let listed = accessibility[window.pid].flatMap { $0 }
            let inAccessibility = listed.map { $0.contains(window.id) }
            let onSomeSpace = candidate.onScreen ? true : WindowSpaces.isOnSomeSpace(window.id)
            let hidden = apps[window.pid]?.isHidden ?? false
            // A second window of one app with the same title and size is a copy
            // nobody sees: the front one is the one to switch to.
            let copy = shown.contains { $0.pid == window.pid && $0.title == window.title && $0.size == candidate.size }
            let shows = !copy && SwitcherFilter.shows(onScreen: candidate.onScreen, inAccessibility: inAccessibility, onSomeSpace: onSomeSpace, appHidden: hidden)
            let accessibilityText = inAccessibility.map { String($0) } ?? "unknown"
            let spaceText = onSomeSpace.map { String($0) } ?? "unknown"
            let verdict = shows ? "shown" : "left out"
            switcherLog.notice("\(window.app, privacy: .public) window \(window.id): on screen \(candidate.onScreen), Accessibility \(accessibilityText, privacy: .public), on a Space \(spaceText, privacy: .public), \(Int(candidate.size.width))x\(Int(candidate.size.height)), copy \(copy) -> \(verdict, privacy: .public)")
            guard shows else { return nil }
            shown.append((window.pid, window.title, candidate.size))
            return window
        }
        let summary = kept.map { "\($0.app) pid \($0.pid) window \($0.id)" }.joined(separator: ", ")
        switcherLog.notice("Listed \(kept.count) of \(candidates.count): \(summary, privacy: .public)")
        return kept
    }

    /// The windows Accessibility lists for an app, or nil when it can't say
    /// (no access, the app doesn't answer, or it lists none).
    private static func accessibilityWindows(_ pid: pid_t) -> Set<CGWindowID>? {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.1)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, "AXWindows" as CFString, &value) == .success,
              let windows = value as? [AXUIElement] else { return nil }
        let ids = Set(windows.compactMap { AXWindowID.of($0) })
        return ids.isEmpty ? nil : ids
    }

    /// Brings one window forward. The app is brought to the front with that
    /// window as its key window first, then the window is raised: activating
    /// the app last would put its previous key window back on top, so with two
    /// VS Code windows ⌘Tab would land on the wrong one.
    ///
    /// A window that isn't on screen (on another Space, such as a full-screen
    /// app's, or minimised) gets its app activated first: that is what makes
    /// macOS move to the Space the window is on. Bringing the window forward
    /// through SkyLight alone leaves you on the Space you're on, and
    /// Accessibility doesn't list windows on other Spaces, so it can't raise it
    /// either. The window itself is brought forward once the Space has moved.
    static func focus(_ window: SwitcherWindow) {
        WindowHistory.shared.touch(window.id)
        guard isOnScreen(window.id) else {
            let app = AXUIElementCreateApplication(window.pid)
            AXUIElementSetAttributeValue(app, "AXFrontmost" as CFString, kCFBooleanTrue)
            _ = NSRunningApplication(processIdentifier: window.pid)?.activate()
            switcherLog.notice("\(window.app, privacy: .public) window \(window.id) is off screen: app activated to move to its Space")
            let pid = window.pid, id = window.id
            DispatchQueue.main.asyncAfter(deadline: .now() + spaceMoveDelay) {
                MainActor.assumeIsolated { bringForward(pid: pid, id: id) }
            }
            return
        }
        bringForward(pid: window.pid, id: window.id)
    }

    /// How long macOS takes to slide to another Space before the window can be raised there.
    static let spaceMoveDelay: TimeInterval = 0.35

    private static func isOnScreen(_ id: CGWindowID) -> Bool {
        guard let info = CGWindowListCopyWindowInfo(.optionIncludingWindow, id) as? [[String: Any]],
              let entry = info.first
        else { return false }
        return entry[kCGWindowIsOnscreen as String] as? Bool ?? false
    }

    private static func bringForward(pid: pid_t, id: CGWindowID) {
        let app = AXUIElementCreateApplication(pid)
        var value: CFTypeRef?
        var element: AXUIElement?
        if AXUIElementCopyAttributeValue(app, "AXWindows" as CFString, &value) == .success, let windows = value as? [AXUIElement] {
            element = windows.first { AXWindowID.of($0) == id }
        }
        if let element {
            AXUIElementSetAttributeValue(element, "AXMinimized" as CFString, kCFBooleanFalse)
        }
        if !FrontWindow.bring(pid: pid, window: id) {
            AXUIElementSetAttributeValue(app, "AXFrontmost" as CFString, kCFBooleanTrue)
            _ = NSRunningApplication(processIdentifier: pid)?.activate()
        }
        if let element {
            AXUIElementSetAttributeValue(element, "AXMain" as CFString, kCFBooleanTrue)
            AXUIElementSetAttributeValue(app, "AXFocusedWindow" as CFString, element)
            AXUIElementPerformAction(element, "AXRaise" as CFString)
        }
    }
}

private let switcherLog = Log.logger("switcher")

/// Whether a window is on any Space: a window an app ordered out is on none.
/// Private calls AltTab uses too, looked up at run time; nil when missing.
enum WindowSpaces {
    private typealias Connection = @convention(c) () -> Int32
    private typealias CopySpaces = @convention(c) (Int32, Int32, CFArray) -> Unmanaged<CFArray>?
    private static let connection: Connection? = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGSMainConnectionID").map { unsafeBitCast($0, to: Connection.self) }
    private static let copySpaces: CopySpaces? = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGSCopySpacesForWindows").map { unsafeBitCast($0, to: CopySpaces.self) }
    private static let allSpaces: Int32 = 0x7

    static func isOnSomeSpace(_ id: CGWindowID) -> Bool? {
        guard let connection, let copySpaces,
              let spaces = copySpaces(connection(), allSpaces, [NSNumber(value: id)] as CFArray)?.takeRetainedValue()
        else { return nil }
        return CFArrayGetCount(spaces) > 0
    }
}

/// Makes an app frontmost with one given window as its key window, as AltTab
/// does: private SkyLight calls, looked up at run time. False when they are
/// missing, so the caller falls back to plain activation.
enum FrontWindow {
    private typealias ProcessForPID = @convention(c) (pid_t, UnsafeMutablePointer<ProcessSerialNumber>) -> OSStatus
    private typealias SetFront = @convention(c) (UnsafeMutablePointer<ProcessSerialNumber>, CGWindowID, UInt32) -> CGError
    private typealias PostEvent = @convention(c) (UnsafeMutablePointer<ProcessSerialNumber>, UnsafeMutablePointer<UInt8>) -> CGError
    nonisolated(unsafe) private static let skyLight = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY)
    private static let processForPID: ProcessForPID? = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "GetProcessForPID").map { unsafeBitCast($0, to: ProcessForPID.self) }
    private static let setFront: SetFront? = skyLight.flatMap { dlsym($0, "_SLPSSetFrontProcessWithOptions") }.map { unsafeBitCast($0, to: SetFront.self) }
    private static let postEvent: PostEvent? = skyLight.flatMap { dlsym($0, "SLPSPostEventRecordTo") }.map { unsafeBitCast($0, to: PostEvent.self) }
    private static let userGenerated: UInt32 = 0x200

    static func bring(pid: pid_t, window: CGWindowID) -> Bool {
        guard let processForPID, let setFront, let postEvent else { return false }
        var psn = ProcessSerialNumber()
        guard processForPID(pid, &psn) == noErr, setFront(&psn, window, userGenerated) == .success else { return false }
        var bytes = [UInt8](repeating: 0, count: 0xf8)
        bytes[0x04] = 0xf8
        bytes[0x3a] = 0x10
        withUnsafeBytes(of: window.littleEndian) { id in
            for (offset, byte) in id.enumerated() { bytes[0x3c + offset] = byte }
        }
        for offset in 0x20..<0x30 { bytes[offset] = 0xff }
        bytes[0x08] = 0x01
        _ = postEvent(&psn, &bytes)
        bytes[0x08] = 0x02
        _ = postEvent(&psn, &bytes)
        return true
    }
}

/// The CGWindowID behind an Accessibility window: a private call every window
/// switcher uses, looked up at run time.
enum AXWindowID {
    private typealias Fn = @convention(c) (AXUIElement, UnsafeMutablePointer<CGWindowID>) -> AXError
    private static let fn: Fn? = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "_AXUIElementGetWindow").map { unsafeBitCast($0, to: Fn.self) }

    static func of(_ element: AXUIElement) -> CGWindowID? {
        var id: CGWindowID = 0
        guard let fn, fn(element, &id) == .success else { return nil }
        return id
    }
}

@MainActor
@Observable
final class SwitcherModel {
    var windows: [SwitcherWindow] = []
    var cursor = SwitcherCursor(count: 0)
    var strip = SwitcherStrip(count: 1, available: 1200)

    /// Whether any listed app has more than one window, so labels need room for a title.
    var anyTitles: Bool {
        Set(windows.map(\.pid)).count < windows.count
    }

    func showsTitle(_ index: Int) -> Bool {
        SwitcherStrip.showsTitle(owners: windows.map(\.pid), index: index)
    }
}

/// Looks like macOS's own ⌘Tab: one row of large icons, the selected one on a
/// light rounded square, and only its label underneath, in the bottom margin.
/// The label is the app name, plus the window title when that app has several
/// windows open; only then does the panel grow to fit the second line.
struct SwitcherView: View {
    let model: SwitcherModel

    /// The panel is plain Liquid Glass in dark appearance (set up in
    /// `WindowSwitcher.makePanel`); macOS's Liquid Glass slider sets how clear it is.
    static let highlight = Color.white.opacity(0.22)
    static let highlightRadius: CGFloat = 32
    static let panelRadius: CGFloat = 56
    static let titleLine: CGFloat = 16

    var body: some View {
        let strip = model.strip
        // A title line under the name gets matching room above the icons.
        let extra = model.anyTitles ? Self.titleLine : 0
        let panel = RoundedRectangle(cornerRadius: Self.panelRadius, style: .continuous)
        VStack(spacing: 0) {
            HStack(spacing: SwitcherStrip.gap) {
                ForEach(Array(model.windows.enumerated()), id: \.element.id) { index, window in
                    icon(window, size: strip.icon)
                        .padding(SwitcherStrip.inset)
                        .background(
                            RoundedRectangle(cornerRadius: Self.highlightRadius * strip.icon / SwitcherStrip.fullIcon, style: .continuous)
                                .fill(index == model.cursor.index ? Self.highlight : Color.clear)
                        )
                }
            }
            .padding(.horizontal, SwitcherStrip.padding)
            .padding(.top, SwitcherStrip.verticalPadding + extra)

            label(strip: strip)
                .frame(width: strip.width, height: SwitcherStrip.verticalPadding + extra, alignment: .topLeading)
        }
        .frame(width: strip.width)
        .fixedSize()
        .clipShape(panel)
        .environment(\.colorScheme, .dark)
    }

    /// An app icon's picture leaves a clear margin around the artwork (824 of
    /// 1024 px); macOS's switcher fills its 104 pt with the artwork itself, so
    /// the picture is drawn that much larger and its margin spills over.
    static let iconArtwork: CGFloat = 824.0 / 1024.0

    @ViewBuilder
    private func icon(_ window: SwitcherWindow, size: Double) -> some View {
        if let icon = window.icon {
            Image(nsImage: icon).resizable().interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: size / Self.iconArtwork, height: size / Self.iconArtwork)
                .frame(width: size, height: size)
        } else {
            Image(systemName: "macwindow").resizable().foregroundStyle(.secondary)
                .aspectRatio(contentMode: .fit)
                .frame(width: size, height: size)
        }
    }

    @ViewBuilder
    private func label(strip: SwitcherStrip) -> some View {
        let index = model.cursor.index
        if model.windows.indices.contains(index) {
            let window = model.windows[index]
            let showsTitle = model.showsTitle(index)
            let text = max(
                Self.textWidth(window.app, .systemFont(ofSize: 11, weight: .semibold)),
                showsTitle ? Self.textWidth(window.title, .systemFont(ofSize: 10.5)) : 0
            )
            let width = min(text, strip.labelRoom(index: index))
            VStack(spacing: 1) {
                Text(window.app)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.96))
                if showsTitle {
                    Text(window.title)
                        .font(.system(size: 10.5))
                        .foregroundStyle(Color.white.opacity(0.6))
                }
            }
            .lineLimit(1)
            .truncationMode(.middle)
            .frame(width: width)
            // The name's capitals are centred 13 pt under the highlight, as measured.
            .offset(x: strip.labelCenter(index: index) - width / 2, y: 6.5)
        }
    }

    /// How wide a line of the label is, so it can sit centred under its icon.
    private static func textWidth(_ text: String, _ font: NSFont) -> Double {
        ceil((text as NSString).size(withAttributes: [.font: font]).width) + 2
    }
}

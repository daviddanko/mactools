import AppKit
import ApplicationServices

/// The windows used most recently, newest first, for ⌘Tab's order, as macOS
/// and Windows keep it: an app coming to the front adds its focused window,
/// and while it's in front Accessibility says when another of its windows
/// takes focus. The screen's front-to-back order alone isn't this: windows on
/// other screens or Spaces, and minimised ones, fall out of it.
@MainActor
final class WindowHistory {
    static let shared = WindowHistory()
    static let limit = 200

    private(set) var recent: [CGWindowID] = []
    private var activation: NSObjectProtocol?
    private var observer: AXObserver?

    func start() {
        guard activation == nil else { return }
        activation = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { note in
            let pid = (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.processIdentifier
            MainActor.assumeIsolated {
                if let pid { WindowHistory.shared.activated(pid) }
            }
        }
        if let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier { activated(pid) }
    }

    func stop() {
        if let activation { NSWorkspace.shared.notificationCenter.removeObserver(activation) }
        activation = nil
        unwatch()
    }

    /// The window in front now goes first, in case a change was missed.
    func noteFront() {
        guard let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier, pid != Self.ownPid else { return }
        touchFocused(pid)
    }

    func touch(_ id: CGWindowID) {
        recent.removeAll { $0 == id }
        recent.insert(id, at: 0)
        if recent.count > Self.limit { recent.removeLast(recent.count - Self.limit) }
    }

    private static let ownPid = ProcessInfo.processInfo.processIdentifier

    private func activated(_ pid: pid_t) {
        // MacTools's own windows answer Accessibility on the main thread, which is busy here.
        guard pid != Self.ownPid else { return }
        touchFocused(pid)
        watch(pid)
    }

    private func touchFocused(_ pid: pid_t) {
        if let window = AXWindows.focused(pid), let id = AXWindowID.of(window) { touch(id) }
    }

    /// Follows focus between the front app's own windows (a click, ⌘`).
    private func watch(_ pid: pid_t) {
        unwatch()
        var created: AXObserver?
        let callback: AXObserverCallback = { _, element, _, _ in
            guard let id = AXWindowID.of(element) else { return }
            MainActor.assumeIsolated { WindowHistory.shared.touch(id) }
        }
        guard AXObserverCreate(pid, callback, &created) == .success, let created else { return }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.5)
        guard AXObserverAddNotification(created, app, kAXFocusedWindowChangedNotification as CFString, nil) == .success else { return }
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(created), .defaultMode)
        observer = created
    }

    private func unwatch() {
        guard let observer else { return }
        CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .defaultMode)
        self.observer = nil
    }
}

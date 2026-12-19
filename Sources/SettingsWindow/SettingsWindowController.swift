import AppKit
import MacToolsCore
import Observation
import SwiftUI

@MainActor
public final class SettingsWindowController {
    static let width: CGFloat = 520
    private let model: SettingsModel
    private var window: SettingsPanel?
    private var host: NSView?
    private var keyObserver: (any NSObjectProtocol)?
    private var activationObserver: (any NSObjectProtocol)?
    private var activeObserver: (any NSObjectProtocol)?
    public var othersOpen: @MainActor () -> Bool = { false }
    private let log = Log.logger("settings")

    public var isVisible: Bool {
        window?.isVisible ?? false
    }

    public init(model: SettingsModel) {
        self.model = model
    }

    public func show() {
        model.refresh()
        let window = window ?? makeWindow()
        self.window = window
        if !window.isVisible {
            let screen = Self.screenUnderMouse()
            fitHeight(on: screen)
            center(window, on: screen)
        }
        NSApp.unhide(nil)
        window.level = .floating
        window.orderFrontRegardless()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        clearActiveObserver()
        Task { @MainActor [weak self, weak window] in
            if let window, window.isVisible, !window.isKeyWindow {
                window.makeKeyAndOrderFront(nil)
            }
            try? await Task.sleep(for: .milliseconds(300))
            if let window, window.isVisible {
                self?.log.info("Settings focus: app active \(NSApp.isActive, privacy: .public), window key \(window.isKeyWindow, privacy: .public)")
            }
        }
        if !NSApp.isActive {
            activeObserver = NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self, weak window] _ in
                MainActor.assumeIsolated {
                    if let window, window.isVisible, self?.othersOpen() == false {
                        window.makeKeyAndOrderFront(nil)
                    }
                    self?.clearActiveObserver()
                }
            }
        }
        log.info("Settings opened")
    }

    /// Settings changed outside the window, such as a mouse being connected.
    public func refresh() {
        model.refresh()
    }

    public func close() {
        guard let window, window.isVisible else { return }
        clearActiveObserver()
        model.windowClosed()
        window.orderOut(nil)
        window.level = .normal
        if !othersOpen() {
            NSApp.hide(nil)
        }
        log.info("Settings closed")
    }

    private func clearActiveObserver() {
        if let activeObserver {
            NotificationCenter.default.removeObserver(activeObserver)
        }
        activeObserver = nil
    }

    private func makeWindow() -> SettingsPanel {
        let host = NSHostingView(rootView: SettingsView(model: model) { [weak self] in self?.close() })
        let window = Self.glassPanel(hosting: host, width: Self.width)
        window.model = model
        window.onClose = { [weak self] in self?.close() }
        self.host = host
        trackSize()
        keyObserver = NotificationCenter.default.addObserver(forName: NSWindow.didBecomeKeyNotification, object: window, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.model.refresh()
            }
        }
        activationObserver = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak window] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            let isOther = app?.processIdentifier != ProcessInfo.processInfo.processIdentifier
            MainActor.assumeIsolated {
                if isOther {
                    window?.level = .normal
                }
            }
        }
        return window
    }

    static func glassPanel<Content: View>(hosting host: NSHostingView<Content>, width: CGFloat) -> SettingsPanel {
        host.sizingOptions = [.intrinsicContentSize]
        let size = CGSize(width: width, height: host.fittingSize.height)
        let window = SettingsPanel(size: size)
        let bounds = CGRect(origin: .zero, size: size)
        let glass = NSGlassEffectView(frame: bounds)
        glass.cornerRadius = 28
        glass.autoresizingMask = [.width, .height]
        host.frame = bounds
        host.autoresizingMask = [.width, .height]
        glass.contentView = host
        let shape = NSView(frame: bounds)
        shape.wantsLayer = true
        shape.layer?.cornerRadius = 28
        shape.layer?.cornerCurve = .continuous
        shape.layer?.masksToBounds = true
        shape.addSubview(glass)
        window.contentView = shape
        return window
    }

    private func trackSize() {
        let model = model
        withObservationTracking {
            _ = (model.loginStatus, model.loginFailed, model.extrasNeedAccess, model.settings.smoothScroll, model.settings.mice, model.connectedMice)
        } onChange: {
            Task { @MainActor [weak self] in
                self?.fitHeight()
                self?.trackSize()
            }
        }
    }

    /// The content's own height, but never taller than the screen: the sections
    /// scroll under the header when they don't fit.
    private func fitHeight(on screen: NSScreen? = nil) {
        guard let window, let host else { return }
        host.layoutSubtreeIfNeeded()
        var height = host.fittingSize.height
        if let visible = (screen ?? window.screen ?? NSScreen.main)?.visibleFrame {
            height = min(height, visible.height - 2 * Self.screenMargin)
        }
        let frame = window.frame
        guard abs(frame.height - height) > 0.5 else { return }
        var origin = CGPoint(x: frame.minX, y: frame.maxY - height)
        if window.isVisible, let visible = window.screen?.visibleFrame, origin.y < visible.minY + Self.screenMargin {
            origin.y = visible.minY + Self.screenMargin
        }
        window.setFrame(CGRect(origin: origin, size: CGSize(width: frame.width, height: height)), display: true, animate: window.isVisible)
    }

    private static let screenMargin: CGFloat = 12

    private static func screenUnderMouse() -> NSScreen? {
        let mouse = NSEvent.mouseLocation
        return NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
    }

    private func center(_ window: NSWindow, on screen: NSScreen?) {
        guard let visible = screen?.visibleFrame else {
            window.center()
            return
        }
        let size = window.frame.size
        window.setFrameOrigin(CGPoint(x: visible.midX - size.width / 2, y: visible.midY - size.height / 2))
    }
}

import AppKit
import MacToolsCore
import Imaging

public enum OverlayResult: Equatable {
    case cancelled
    case selected(CGRect)
    /// Selected with ⌥ held: copy the area's text, not the picture.
    case text(CGRect)
}

@MainActor
public final class OverlayController {
    private let panel: OverlayPanel
    private let view: OverlayView
    private let fadeDuration: TimeInterval
    private let onFinish: @MainActor (OverlayResult) -> Void
    private let log = Log.logger("overlay")
    private var finished = false
    private var previousApp: NSRunningApplication?

    public init(frame: Frame, strength: Int, fadeDuration: TimeInterval = 0.22, onFinish: @escaping @MainActor (OverlayResult) -> Void) {
        let started = Date()
        let backdropImage = Backdrop.render(frame.image, strength: strength, pixelsPerPoint: frame.pixelsPerPoint) ?? frame.image
        let renderMs = Int(Date().timeIntervalSince(started) * 1000)
        let panel = OverlayPanel(screenFrame: frame.screenFrame)
        let view = OverlayView(
            frame: CGRect(origin: .zero, size: frame.screenFrame.size),
            sharp: frame.image,
            backdropImage: backdropImage,
            contentsScale: frame.pixelsPerPoint
        )
        panel.contentView = view
        self.panel = panel
        self.view = view
        self.fadeDuration = fadeDuration
        self.onFinish = onFinish
        log.debug("Backdrop strength \(strength, privacy: .public) rendered in \(renderMs, privacy: .public) ms")
        view.onSelect = { [weak self] rect, text in self?.select(rect, text: text) }
        view.onCancel = { [weak self] in self?.finish(.cancelled) }
    }

    public func show() {
        if !NSApp.isActive {
            previousApp = NSWorkspace.shared.frontmostApplication
            NSApp.activate()
        }
        panel.acceptsMouseMovedEvents = true
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(view)
        panel.invalidateCursorRects(for: view)
        view.claimCursor()
        view.fadeIn(duration: fadeDuration)
        Task { @MainActor [weak self] in
            for delay in [0, 60, 200] {
                try? await Task.sleep(for: .milliseconds(delay))
                guard let self, !self.finished else { return }
                self.view.claimCursor()
            }
        }
    }

    public func close() {
        panel.orderOut(nil)
        guard let previousApp else { return }
        self.previousApp = nil
        NSApp.yieldActivation(to: previousApp)
        previousApp.activate()
    }

    private func select(_ rect: CGRect, text: Bool) {
        guard !finished else { return }
        finished = true
        view.flash(rect)
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(110))
            self?.onFinish(text ? .text(rect) : .selected(rect))
        }
    }

    private func finish(_ result: OverlayResult) {
        guard !finished else { return }
        finished = true
        onFinish(result)
    }
}

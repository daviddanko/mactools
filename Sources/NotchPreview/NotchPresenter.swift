import AppKit
import MacToolsCore
import PreviewAPI
import SwiftUI

@MainActor
public final class NotchPresenter: PreviewPresenter {
    static let shadowMargin: CGFloat = 30
    static let tickInterval: TimeInterval = 1.0 / 30
    static let closeDelay: Duration = .milliseconds(300)

    private let timeSource: any TimeSource
    private let log = Log.logger("preview")
    private var gate = PresentationGate()
    private var panel: IslandPanel?
    private var model: IslandModel?
    private var ticker: Timer?
    private var countdown: PreviewTimer?
    private var fly: FlyAnimation?

    public init(timeSource: any TimeSource = SystemTimeSource()) {
        self.timeSource = timeSource
    }

    public func present(
        _ content: PreviewContent,
        seconds: TimeInterval,
        on screen: ScreenInfo,
        open: @escaping @MainActor () -> Void,
        dismissed: @escaping @MainActor () -> Void
    ) {
        dismiss()
        let id = gate.begin()
        let layout = IslandLayout.make(for: screen, thumbnailAspect: Self.aspect(of: content))
        let model = IslandModel(content: content, layout: layout)
        model.onOpen = { [weak self] in
            guard let self, self.gate.isCurrent(id) else { return }
            self.log.info("Preview opened")
            self.end()
            open()
        }
        model.onDismiss = { [weak self] in
            guard let self, self.gate.isCurrent(id) else { return }
            self.log.info("Preview dismissed")
            self.end()
            dismissed()
        }

        let frame = Self.panelFrame(for: layout)
        let panel = IslandPanel(frame: frame)
        let hosting = IslandHostingView(rootView: IslandView(model: model))
        hosting.frame = CGRect(origin: .zero, size: frame.size)
        hosting.islandSize = layout.open.size
        hosting.onHover = { [weak self] inside in
            guard let self, self.gate.isCurrent(id) else { return }
            model.hovering = inside
            self.countdown?.setPaused(inside, at: self.timeSource.now)
        }
        panel.contentView = hosting
        self.panel = panel
        self.model = model
        panel.orderFrontRegardless()
        syncHover(id: id)
        log.info("Preview presented for \(seconds, privacy: .public) s, notch \(layout.hasNotch, privacy: .public)")

        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(16))
            guard let self, self.gate.isCurrent(id) else { return }
            model.isOpen = true
            self.startFly(content, layout: layout, screen: screen, id: id) {
                self.contentArrived(id: id, seconds: seconds, dismissed: dismissed)
            }
        }
    }

    public func dismiss() {
        guard panel != nil else { return }
        end()
    }

    private func startFly(_ content: PreviewContent, layout: IslandLayout, screen: ScreenInfo, id: Int, arrived: @escaping @MainActor () -> Void) {
        guard case .copied(let thumbnail, let from) = content,
              !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            arrived()
            return
        }
        let fly = FlyAnimation(image: thumbnail, from: from, to: layout.thumbnailSlot, on: screen)
        self.fly = fly
        fly.run { [weak self] in
            guard let self, self.gate.isCurrent(id) else { return }
            self.fly = nil
            arrived()
        }
    }

    private func contentArrived(id: Int, seconds: TimeInterval, dismissed: @escaping @MainActor () -> Void) {
        guard gate.isCurrent(id), let model else { return }
        model.thumbnailVisible = true
        syncHover(id: id)
        startCountdown(id: id, seconds: seconds, dismissed: dismissed)
    }

    private func startCountdown(id: Int, seconds: TimeInterval, dismissed: @escaping @MainActor () -> Void) {
        var countdown = PreviewTimer(duration: seconds, start: timeSource.now)
        if model?.hovering == true {
            countdown.setPaused(true, at: timeSource.now)
        }
        self.countdown = countdown
        ticker?.invalidate()
        let ticker = Timer(timeInterval: Self.tickInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.tick(id: id, dismissed: dismissed)
            }
        }
        RunLoop.main.add(ticker, forMode: .common)
        self.ticker = ticker
    }

    private func syncHover(id: Int) {
        guard gate.isCurrent(id), let model else { return }
        let inside = NSMouseInRect(NSEvent.mouseLocation, model.layout.open, false)
        guard inside != model.hovering else { return }
        model.hovering = inside
        countdown?.setPaused(inside, at: timeSource.now)
    }

    private func tick(id: Int, dismissed: @escaping @MainActor () -> Void) {
        guard gate.isCurrent(id), let countdown, let model else { return }
        let now = timeSource.now
        model.fraction = countdown.fraction(at: now)
        if countdown.isExpired(at: now) {
            log.info("Preview timed out")
            end()
            dismissed()
        }
    }

    private func end() {
        gate.end()
        fly?.cancel()
        fly = nil
        ticker?.invalidate()
        ticker = nil
        countdown = nil
        model?.isOpen = false
        model?.hovering = false
        let closing = panel
        panel = nil
        model = nil
        Task { @MainActor in
            try? await Task.sleep(for: Self.closeDelay)
            closing?.orderOut(nil)
        }
    }

    static func aspect(of content: PreviewContent) -> CGFloat {
        switch content {
        case .copied(let thumbnail, _):
            thumbnail.height > 0 ? CGFloat(thumbnail.width) / CGFloat(thumbnail.height) : 1
        case .message:
            1
        }
    }

    static func panelFrame(for layout: IslandLayout) -> CGRect {
        guard !layout.hasNotch else { return layout.open }
        return CGRect(
            x: layout.open.minX - shadowMargin,
            y: layout.open.minY - shadowMargin,
            width: layout.open.width + shadowMargin * 2,
            height: layout.open.height + shadowMargin
        )
    }
}

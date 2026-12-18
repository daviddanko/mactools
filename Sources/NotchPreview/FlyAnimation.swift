import AppKit
import PreviewAPI
import QuartzCore

@MainActor
final class FlyAnimation {
    static let duration: CFTimeInterval = 0.45
    static let timing = CAMediaTimingFunction(controlPoints: 0.32, 0.72, 0, 1)
    static let level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 2)

    private let panel: NSPanel
    private let imageLayer = CALayer()
    private let shadowLayer = CALayer()
    private let from: CGRect
    private let to: CGRect
    private var finished = false

    init(image: CGImage, from: CGRect, to: CGRect, on screen: ScreenInfo) {
        let origin = screen.frame.origin
        self.from = from.offsetBy(dx: -origin.x, dy: -origin.y)
        self.to = to.offsetBy(dx: -origin.x, dy: -origin.y)
        panel = NSPanel(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = Self.level
        panel.animationBehavior = .none
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.setFrame(screen.frame, display: false)

        let root = CALayer()
        let view = NSView(frame: CGRect(origin: .zero, size: screen.frame.size))
        view.layer = root
        view.wantsLayer = true
        root.frame = view.bounds

        shadowLayer.backgroundColor = NSColor.black.cgColor
        shadowLayer.shadowColor = NSColor.black.cgColor
        shadowLayer.shadowOpacity = 0.45
        shadowLayer.shadowRadius = 20
        shadowLayer.shadowOffset = CGSize(width: 0, height: -12)
        imageLayer.contents = image
        imageLayer.contentsGravity = .resizeAspectFill
        imageLayer.masksToBounds = true
        for layer in [shadowLayer, imageLayer] {
            layer.frame = self.from
            layer.cornerRadius = 4
            root.addSublayer(layer)
        }
        panel.contentView = view
    }

    func run(completion: @escaping @MainActor () -> Void) {
        panel.orderFrontRegardless()
        CATransaction.begin()
        CATransaction.setCompletionBlock { [weak self] in
            MainActor.assumeIsolated {
                guard let self, !self.finished else { return }
                self.cancel()
                completion()
            }
        }
        for layer in [shadowLayer, imageLayer] {
            animate(layer)
        }
        CATransaction.commit()
    }

    func cancel() {
        finished = true
        panel.orderOut(nil)
    }

    private func animate(_ layer: CALayer) {
        let group = CAAnimationGroup()
        group.animations = [
            Self.basic("position", from: CGPoint(x: from.midX, y: from.midY), to: CGPoint(x: to.midX, y: to.midY)),
            Self.basic("bounds", from: CGRect(origin: .zero, size: from.size), to: CGRect(origin: .zero, size: to.size)),
            Self.basic("cornerRadius", from: 4, to: 6),
        ]
        group.duration = Self.duration
        group.timingFunction = Self.timing
        CATransaction.setDisableActions(true)
        layer.position = CGPoint(x: to.midX, y: to.midY)
        layer.bounds = CGRect(origin: .zero, size: to.size)
        layer.cornerRadius = 6
        layer.add(group, forKey: "fly")
    }

    private static func basic(_ keyPath: String, from: Any, to: Any) -> CABasicAnimation {
        let animation = CABasicAnimation(keyPath: keyPath)
        animation.fromValue = from
        animation.toValue = to
        return animation
    }
}

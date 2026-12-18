import AppKit
import SwiftUI

@MainActor
final class IslandPanel: NSPanel {
    static let level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)

    init(frame: CGRect) {
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = Self.level
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        isMovable = false
        becomesKeyOnlyIfNeeded = true
        isReleasedWhenClosed = false
        acceptsMouseMovedEvents = true
        setFrame(frame, display: false)
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class IslandHostingView<Content: View>: NSHostingView<Content> {
    var islandSize: CGSize = .zero {
        didSet { updateTrackingAreas() }
    }
    var onHover: (@MainActor (Bool) -> Void)?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas where area.owner === self && area.userInfo?["island"] != nil {
            removeTrackingArea(area)
        }
        guard islandSize.width > 0, islandSize.height > 0 else { return }
        let x = (bounds.width - islandSize.width) / 2
        let y = isFlipped ? 0 : bounds.height - islandSize.height
        let rect = CGRect(x: x, y: y, width: islandSize.width, height: islandSize.height)
        addTrackingArea(NSTrackingArea(rect: rect, options: [.mouseEnteredAndExited, .activeAlways], owner: self, userInfo: ["island": true]))
    }

    override func mouseEntered(with event: NSEvent) {
        if event.trackingArea?.userInfo?["island"] != nil {
            onHover?(true)
        } else {
            super.mouseEntered(with: event)
        }
    }

    override func mouseExited(with event: NSEvent) {
        if event.trackingArea?.userInfo?["island"] != nil {
            onHover?(false)
        } else {
            super.mouseExited(with: event)
        }
    }
}

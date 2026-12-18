import AppKit

@MainActor
public struct ActionContext {
    public let window: NSWindow?
    public let anchor: NSView?
    public let pixelsPerPoint: CGFloat

    public init(window: NSWindow?, anchor: NSView? = nil, pixelsPerPoint: CGFloat = 1) {
        self.window = window
        self.anchor = anchor
        self.pixelsPerPoint = pixelsPerPoint
    }
}

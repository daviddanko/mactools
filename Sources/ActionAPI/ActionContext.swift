import AppKit

@MainActor
public struct ActionContext {
    public let window: NSWindow?
    public let pixelsPerPoint: CGFloat

    public init(window: NSWindow?, pixelsPerPoint: CGFloat = 1) {
        self.window = window
        self.pixelsPerPoint = pixelsPerPoint
    }
}

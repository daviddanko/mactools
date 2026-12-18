import CoreGraphics

public struct Frame: @unchecked Sendable {
    public let image: CGImage
    public let pointSize: CGSize
    public let displayID: CGDirectDisplayID
    public let screenFrame: CGRect

    public init(image: CGImage, pointSize: CGSize, displayID: CGDirectDisplayID, screenFrame: CGRect) {
        self.image = image
        self.pointSize = pointSize
        self.displayID = displayID
        self.screenFrame = screenFrame
    }

    public func globalRect(_ viewRect: CGRect) -> CGRect {
        viewRect.offsetBy(dx: screenFrame.minX, dy: screenFrame.minY)
    }

    public var pixelsPerPoint: CGFloat {
        pointSize.width > 0 ? CGFloat(image.width) / pointSize.width : 1
    }
}

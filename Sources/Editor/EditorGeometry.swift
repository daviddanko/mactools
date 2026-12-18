import CoreGraphics

public struct EditorLayout: Equatable, Sendable {
    public let windowFrame: CGRect
    public let imageRect: CGRect
}

public enum EditorGeometry {
    public static let toolbarHeight: CGFloat = 64
    public static let stageTop: CGFloat = 14
    public static let stagePadding: CGFloat = 22
    /// Narrowest window: room for the centred tools with the close button
    /// clear of them on the left. Small captures get a small editor.
    public static let minimumWidth: CGFloat = 340
    public static let screenPercent: CGFloat = 88

    public static func layout(imagePoints: CGSize, visibleFrame: CGRect) -> EditorLayout {
        let chromeWidth = stagePadding * 2
        let chromeHeight = toolbarHeight + stageTop + stagePadding
        let availableWidth = visibleFrame.width * screenPercent / 100 - chromeWidth
        let availableHeight = visibleFrame.height * screenPercent / 100 - chromeHeight
        var scale: CGFloat = 1
        if imagePoints.width > 0, imagePoints.height > 0 {
            scale = min(1, availableWidth / imagePoints.width, availableHeight / imagePoints.height)
        }
        let imageSize = CGSize(width: imagePoints.width * scale, height: imagePoints.height * scale)
        let windowSize = CGSize(width: max(minimumWidth, imageSize.width + chromeWidth), height: imageSize.height + chromeHeight)
        let windowFrame = CGRect(
            x: visibleFrame.midX - windowSize.width / 2,
            y: visibleFrame.midY - windowSize.height / 2,
            width: windowSize.width,
            height: windowSize.height
        )
        let imageRect = CGRect(
            x: (windowSize.width - imageSize.width) / 2,
            y: stagePadding,
            width: imageSize.width,
            height: imageSize.height
        )
        return EditorLayout(windowFrame: windowFrame, imageRect: imageRect)
    }

    public static func imagePixel(for viewPoint: CGPoint, viewSize: CGSize, imagePixels: CGSize) -> CGPoint {
        guard viewSize.width > 0, viewSize.height > 0 else { return .zero }
        return CGPoint(
            x: viewPoint.x / viewSize.width * imagePixels.width,
            y: (viewSize.height - viewPoint.y) / viewSize.height * imagePixels.height
        )
    }
}

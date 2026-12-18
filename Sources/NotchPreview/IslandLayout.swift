import CoreGraphics
import PreviewAPI

public struct IslandLayout: Equatable, Sendable {
    public static let defaultNotchWidth: CGFloat = 188
    public static let openWidth: CGFloat = 380
    public static let notchContentTop: CGFloat = 32
    public static let notchInset: CGFloat = 14
    public static let pillHeight: CGFloat = 56
    public static let pillGap: CGFloat = 8
    public static let thumbnailHeight: CGFloat = 40

    public let hasNotch: Bool
    public let closed: CGRect
    public let open: CGRect
    public let thumbnailSlot: CGRect

    public static func make(for screen: ScreenInfo, thumbnailAspect: CGFloat) -> IslandLayout {
        let frame = screen.frame
        let thumbWidth = thumbnailWidth(aspect: thumbnailAspect)
        if screen.safeAreaTop > 0 {
            let notchWidth: CGFloat
            if let left = screen.auxiliaryLeftWidth, let right = screen.auxiliaryRightWidth {
                notchWidth = max(0, frame.width - left - right)
            } else {
                notchWidth = defaultNotchWidth
            }
            let closed = CGRect(x: frame.midX - notchWidth / 2, y: frame.maxY - screen.safeAreaTop, width: notchWidth, height: screen.safeAreaTop)
            let top = max(notchContentTop, screen.safeAreaTop)
            let height = top + thumbnailHeight + notchInset
            let open = CGRect(x: frame.midX - openWidth / 2, y: frame.maxY - height, width: openWidth, height: height)
            let slot = CGRect(x: open.minX + notchInset, y: open.maxY - top - thumbnailHeight, width: thumbWidth, height: thumbnailHeight)
            return IslandLayout(hasNotch: true, closed: closed, open: open, thumbnailSlot: slot)
        }
        let open = CGRect(x: frame.midX - openWidth / 2, y: frame.maxY - screen.menuBarHeight - pillGap - pillHeight, width: openWidth, height: pillHeight)
        let closed = CGRect(x: open.minX, y: open.maxY, width: openWidth, height: 0)
        let slot = CGRect(x: open.minX + 8, y: open.maxY - 8 - thumbnailHeight, width: thumbWidth, height: thumbnailHeight)
        return IslandLayout(hasNotch: false, closed: closed, open: open, thumbnailSlot: slot)
    }

    public static func thumbnailWidth(aspect: CGFloat) -> CGFloat {
        min(72, max(24, (thumbnailHeight * aspect).rounded()))
    }
}

import AppKit

/// The menu bar icon: three blades fanned from one pivot, drawn on an 18 pt
/// grid with y pointing down, as in the app icon's design.
enum LogoMark {
    static let pivot = CGPoint(x: 5, y: 13)
    static let tips = [CGPoint(x: 6.9, y: 2.2), CGPoint(x: 12.1, y: 4.6), CGPoint(x: 15.3, y: 9.2)]
    static let pivotRadius: CGFloat = 2.4

    static func menuBarImage() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.setStrokeColor(NSColor.black.cgColor)
            context.setFillColor(NSColor.black.cgColor)
            context.setLineWidth(1.8)
            context.setLineCap(.round)
            for tip in tips {
                context.move(to: pivot)
                context.addLine(to: tip)
            }
            context.strokePath()
            context.fillEllipse(in: CGRect(x: pivot.x - pivotRadius, y: pivot.y - pivotRadius, width: pivotRadius * 2, height: pivotRadius * 2))
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "MacTools"
        return image
    }
}

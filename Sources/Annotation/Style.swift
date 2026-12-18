import CoreGraphics
import Foundation

public struct StyleColor: Codable, Sendable, Hashable {
    public var red: Double
    public var green: Double
    public var blue: Double
    public var alpha: Double

    public init(red: Double, green: Double, blue: Double, alpha: Double = 1) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }

    public init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xff) / 255,
            green: Double((hex >> 8) & 0xff) / 255,
            blue: Double(hex & 0xff) / 255
        )
    }

    public var cgColor: CGColor {
        CGColor(srgbRed: red, green: green, blue: blue, alpha: alpha)
    }
}

/// Every mark is drawn the same way: one bright red, 2.5 pt wide.
public struct Style: Sendable, Equatable {
    /// A full-strength red, brighter than the old #E5534B, which looked washed out.
    public static let red = StyleColor(hex: 0xFF2A1F)
    public static let width: CGFloat = 2.5

    public var pixelsPerPoint: CGFloat

    public init(pixelsPerPoint: CGFloat) {
        self.pixelsPerPoint = pixelsPerPoint
    }

    public var color: StyleColor { Self.red }

    public var lineWidth: CGFloat {
        Self.width * pixelsPerPoint
    }
}

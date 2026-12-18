import CoreGraphics
import Foundation

public protocol Annotation: Sendable {
    var id: UUID { get }
    var bounds: CGRect { get }
    func draw(in context: CGContext, source: CGImage)
}

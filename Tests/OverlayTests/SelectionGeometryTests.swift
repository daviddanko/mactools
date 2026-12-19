import CoreGraphics
import Testing
@testable import Overlay

@Suite struct SelectionGeometryTests {
    @Test func rectNormalisesAnyDirection() {
        #expect(SelectionGeometry.rect(from: CGPoint(x: 50, y: 80), to: CGPoint(x: 10, y: 20), in: CGRect(x: 0, y: 0, width: 100, height: 100)) == CGRect(x: 10, y: 20, width: 40, height: 60))
    }

    @Test func rectClampsToBounds() {
        #expect(SelectionGeometry.rect(from: CGPoint(x: 90, y: 90), to: CGPoint(x: 140, y: -5), in: CGRect(x: 0, y: 0, width: 100, height: 100)) == CGRect(x: 90, y: 0, width: 10, height: 90))
    }

    @Test func rectFullyOutsideIsZero() {
        #expect(SelectionGeometry.rect(from: CGPoint(x: 120, y: 120), to: CGPoint(x: 140, y: 150), in: CGRect(x: 0, y: 0, width: 100, height: 100)) == .zero)
    }

    @Test func tinySelectionIsNotUsable() {
        #expect(!SelectionGeometry.isUsable(CGRect(x: 0, y: 0, width: 3.9, height: 200)))
        #expect(!SelectionGeometry.isUsable(.zero))
        #expect(SelectionGeometry.isUsable(CGRect(x: 0, y: 0, width: 4, height: 4)))
    }

    @Test func textRectReachesAboveAndBelowTheDrag() {
        #expect(SelectionGeometry.textRect(from: CGPoint(x: 60, y: 50), to: CGPoint(x: 10, y: 50), reach: 8, in: CGRect(x: 0, y: 0, width: 100, height: 100)) == CGRect(x: 10, y: 42, width: 50, height: 16))
        #expect(SelectionGeometry.textRect(from: CGPoint(x: 10, y: 4), to: CGPoint(x: 30, y: 20), reach: 8, in: CGRect(x: 0, y: 0, width: 100, height: 100)) == CGRect(x: 10, y: 0, width: 20, height: 28))
    }
}

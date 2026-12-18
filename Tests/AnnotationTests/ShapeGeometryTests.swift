import CoreGraphics
import Testing
@testable import Annotation

@Suite struct ShapeGeometryTests {
    @Test func boxNormalises() {
        #expect(ShapeGeometry.box(from: CGPoint(x: 10, y: 10), to: CGPoint(x: 40, y: 30), square: false) == CGRect(x: 10, y: 10, width: 30, height: 20))
        #expect(ShapeGeometry.box(from: CGPoint(x: 40, y: 30), to: CGPoint(x: 10, y: 10), square: false) == CGRect(x: 10, y: 10, width: 30, height: 20))
    }

    @Test func squareKeepsDragDirection() {
        #expect(ShapeGeometry.box(from: CGPoint(x: 10, y: 10), to: CGPoint(x: 40, y: 30), square: true) == CGRect(x: 10, y: 10, width: 30, height: 30))
        #expect(ShapeGeometry.box(from: CGPoint(x: 40, y: 30), to: CGPoint(x: 10, y: 10), square: true) == CGRect(x: 10, y: 0, width: 30, height: 30))
    }

    @Test func snapToNearest45() {
        let p = ShapeGeometry.snap45(from: .zero, to: CGPoint(x: 10, y: 9))
        #expect(abs(p.x - p.y) < 0.0001 && abs(p.x - 9.5131) < 0.001)
        let q = ShapeGeometry.snap45(from: .zero, to: CGPoint(x: 3, y: -10))
        #expect(abs(q.x) < 0.0001 && abs(q.y + 10.4403) < 0.001)
    }

    @Test func arrowHasFortyDegreeWingsFromTheTip() throws {
        let a = try #require(ShapeGeometry.arrow(from: .zero, to: CGPoint(x: 100, y: 0), width: 5, minimumHead: 28))
        #expect(a.headLength == 28 && a.tip == CGPoint(x: 100, y: 0))
        #expect(abs(a.shaftEnd.x - 97.5) < 0.0001 && a.shaftEnd.y == 0)
        #expect(abs(a.left.x - 76.0508) < 0.001 && abs(abs(a.left.y) - 17.9981) < 0.001)
        #expect(abs(a.left.x - a.right.x) < 0.0001 && abs(a.left.y + a.right.y) < 0.0001)
    }

    @Test func arrowWingsFollowASnappedDirection() throws {
        let a = try #require(ShapeGeometry.arrow(from: .zero, to: CGPoint(x: 0, y: 100), width: 4, minimumHead: 20))
        #expect(abs(a.left.y - a.right.y) < 0.0001 && a.left.y < a.shaftEnd.y)
    }

    @Test func arrowPathEndsAtTheDrawnTip() throws {
        let a = try #require(ShapeGeometry.arrow(from: .zero, to: CGPoint(x: 100, y: 0), width: 5, minimumHead: 28))
        let path = ShapeGeometry.arrowPath(from: .zero, a)
        #expect(path.boundingBox.minX == 0)
        #expect(path.boundingBox.maxX <= 97.5001)
    }

    @Test func shortArrowHeadIsCapped() throws {
        #expect(try #require(ShapeGeometry.arrow(from: .zero, to: CGPoint(x: 20, y: 0), width: 5, minimumHead: 28)).headLength == 20)
    }

    @Test func zeroLengthArrowIsNil() {
        #expect(ShapeGeometry.arrow(from: .zero, to: CGPoint(x: 0.5, y: 0), width: 5, minimumHead: 28) == nil)
    }

    @Test func shiftFollowsTheLatestUpdate() {
        var shape = Shape(kind: .rectangle, start: .zero, end: CGPoint(x: 40, y: 20), constrained: true, color: Style.red, width: 2, pixelsPerPoint: 1)
        #expect(shape.box.size == CGSize(width: 40, height: 40))
        shape.constrained = false
        #expect(shape.box.size == CGSize(width: 40, height: 20))
    }

    @Test func minimumsScaleWithPixelsPerPoint() {
        let shape = Shape(kind: .arrow, start: .zero, end: .zero, constrained: false, color: Style.red, width: 2, pixelsPerPoint: 2)
        #expect(shape.minimumHead == 28 && shape.minimumDrag == 6)
    }
}

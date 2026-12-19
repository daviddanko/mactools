import CoreGraphics
import Testing
@testable import Gestures

@Suite struct SnapLogicTests {
    let visible = CGRect(x: 0, y: 25, width: 1511, height: 957)

    @Test func halvesSplitTheVisibleArea() {
        let left = SnapLogic.half(.left, of: visible)
        let right = SnapLogic.half(.right, of: visible)
        #expect(left == CGRect(x: 0, y: 25, width: 755, height: 957))
        #expect(right == CGRect(x: 755, y: 25, width: 756, height: 957))
    }

    @Test func aFrameNearlyFillingAHalfCounts() {
        let terminal = CGRect(x: 0, y: 25, width: 749, height: 950)
        #expect(SnapLogic.side(of: terminal, in: visible) == .left)
        #expect(SnapLogic.side(of: CGRect(x: 200, y: 100, width: 800, height: 600), in: visible) == nil)
    }

    @Test func movesAsOnWindows() {
        #expect(SnapLogic.move(pressed: .left, snapped: nil, canRestore: false, screen: 0, screens: 1) == .snap(.left, screen: 0))
        #expect(SnapLogic.move(pressed: .right, snapped: .left, canRestore: true, screen: 0, screens: 1) == .restore)
        #expect(SnapLogic.move(pressed: .right, snapped: .left, canRestore: false, screen: 0, screens: 1) == .snap(.right, screen: 0))
        #expect(SnapLogic.move(pressed: .left, snapped: .left, canRestore: true, screen: 0, screens: 1) == .none)
        #expect(SnapLogic.move(pressed: .right, snapped: .right, canRestore: true, screen: 0, screens: 2) == .snap(.left, screen: 1))
        #expect(SnapLogic.move(pressed: .left, snapped: .left, canRestore: true, screen: 1, screens: 2) == .snap(.right, screen: 0))
    }

    @Test func columnsKeepCardsLarge() {
        #expect(SnapLogic.columns(count: 1, in: CGSize(width: 700, height: 900)) == 1)
        #expect(SnapLogic.columns(count: 2, in: CGSize(width: 700, height: 900)) == 1)
        #expect(SnapLogic.columns(count: 6, in: CGSize(width: 700, height: 900)) == 2)
        #expect(SnapLogic.columns(count: 3, in: CGSize(width: 1400, height: 400)) == 3)
    }
}

import CoreGraphics
import PreviewAPI
import Testing
@testable import NotchPreview

@Suite struct IslandLayoutTests {
    let mac = ScreenInfo(displayID: 1, frame: CGRect(x: 0, y: 0, width: 1512, height: 982), safeAreaTop: 32, auxiliaryLeftWidth: 662, auxiliaryRightWidth: 662, menuBarHeight: 32)

    @Test func notchIsland() {
        let l = IslandLayout.make(for: mac, thumbnailAspect: 2)
        #expect(l.hasNotch)
        #expect(l.closed == CGRect(x: 662, y: 950, width: 188, height: 32))
        #expect(l.open == CGRect(x: 566, y: 896, width: 380, height: 86))
        #expect(l.thumbnailSlot == CGRect(x: 580, y: 910, width: 72, height: 40))
    }

    @Test func thumbnailBottomGapEqualsLeftGap() {
        for top: CGFloat in [32, 38] {
            var s = mac
            s.safeAreaTop = top
            let l = IslandLayout.make(for: s, thumbnailAspect: 1)
            #expect(l.thumbnailSlot.minY - l.open.minY == l.thumbnailSlot.minX - l.open.minX)
            #expect(l.thumbnailSlot.maxY == s.frame.maxY - top)
        }
    }

    @Test func pillGapsAreEqual() {
        let ext = ScreenInfo(displayID: 2, frame: CGRect(x: 0, y: 0, width: 1920, height: 1080), safeAreaTop: 0, auxiliaryLeftWidth: nil, auxiliaryRightWidth: nil, menuBarHeight: 24)
        let l = IslandLayout.make(for: ext, thumbnailAspect: 1)
        #expect(l.thumbnailSlot.minY - l.open.minY == l.thumbnailSlot.minX - l.open.minX)
        #expect(l.open.maxY - l.thumbnailSlot.maxY == l.thumbnailSlot.minX - l.open.minX)
    }

    @Test func notchWithoutAuxiliaryAreasUsesDefaultWidth() {
        var s = mac
        s.auxiliaryLeftWidth = nil
        #expect(IslandLayout.make(for: s, thumbnailAspect: 1).closed.width == 188)
    }

    @Test func pillBelowMenuBar() {
        let ext = ScreenInfo(displayID: 2, frame: CGRect(x: 0, y: 0, width: 1920, height: 1080), safeAreaTop: 0, auxiliaryLeftWidth: nil, auxiliaryRightWidth: nil, menuBarHeight: 24)
        let l = IslandLayout.make(for: ext, thumbnailAspect: 0.25)
        #expect(!l.hasNotch)
        #expect(l.open == CGRect(x: 770, y: 992, width: 380, height: 56))
        #expect(l.closed == CGRect(x: 770, y: 1048, width: 380, height: 0))
        #expect(l.thumbnailSlot == CGRect(x: 778, y: 1000, width: 24, height: 40))
    }

    @Test func secondDisplayUsesItsOrigin() {
        let right = ScreenInfo(displayID: 3, frame: CGRect(x: 1512, y: -200, width: 1920, height: 1080), safeAreaTop: 0, auxiliaryLeftWidth: nil, auxiliaryRightWidth: nil, menuBarHeight: 24)
        #expect(IslandLayout.make(for: right, thumbnailAspect: 1).open == CGRect(x: 2282, y: 792, width: 380, height: 56))
    }

    @Test func thumbnailWidthClamps() {
        #expect(IslandLayout.thumbnailWidth(aspect: 10) == 72)
        #expect(IslandLayout.thumbnailWidth(aspect: 0.1) == 24)
        #expect(IslandLayout.thumbnailWidth(aspect: 1.5) == 60)
    }
}

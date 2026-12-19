import Testing
@testable import Gestures

private func pts(_ n: Int, dx: Float = 0) -> [ThreeFingerTap.Point] {
    (0..<n).map { ThreeFingerTap.Point(x: 0.3 + Float($0) * 0.1 + dx, y: 0.5) }
}

@Suite struct ThreeFingerTapTests {
    @Test func quickStillTapCounts() {
        var tap = ThreeFingerTap()
        #expect(!tap.frame(pts(2), at: 0))
        #expect(!tap.frame(pts(3), at: 0.02))
        #expect(!tap.frame(pts(3), at: 0.1))
        #expect(tap.frame([], at: 0.15))
    }

    @Test func slowTapDoesNot() {
        var tap = ThreeFingerTap()
        _ = tap.frame(pts(3), at: 0)
        #expect(!tap.frame([], at: 0.5))
    }

    @Test func swipeDoesNot() {
        var tap = ThreeFingerTap()
        _ = tap.frame(pts(3), at: 0)
        _ = tap.frame(pts(3, dx: 0.1), at: 0.1)
        #expect(!tap.frame([], at: 0.15))
    }

    @Test func twoOrFourFingersDoNot() {
        var tap = ThreeFingerTap()
        _ = tap.frame(pts(2), at: 0)
        #expect(!tap.frame([], at: 0.1))
        _ = tap.frame(pts(4), at: 1)
        #expect(!tap.frame([], at: 1.1))
    }

    @Test func pressedTouchDoesNotAddAClick() {
        var tap = ThreeFingerTap()
        _ = tap.frame(pts(3), at: 0)
        tap.pressed = true
        #expect(!tap.frame([], at: 0.1))
        _ = tap.frame(pts(3), at: 1)
        #expect(tap.frame([], at: 1.1), "the flag clears with the lift")
    }
}

@Suite struct SpaceScrollGateTests {
    @Test func directionFollowsTheWheel() {
        var gate = SpaceScrollGate()
        #expect(gate.step(delta: 1, at: 0) == .left)
        #expect(gate.step(delta: -1, at: 1) == .right)
    }

    @Test func cooldownsHold() {
        var gate = SpaceScrollGate()
        #expect(gate.step(delta: 1, at: 0) == .left)
        #expect(gate.step(delta: 1, at: 0.3) == nil)
        #expect(gate.step(delta: 1, at: 0.41) == .left)
        #expect(gate.step(delta: 3, at: 0.57) == .left, "a hard flick only waits 0.15 s")
    }

    @Test func spinningTheWheelRunsThroughSpaces() {
        var gate = SpaceScrollGate()
        var steps = 0
        // 30 small notches a second for a second, each delta 1.
        for i in 0..<30 where gate.step(delta: 1, at: Double(i) / 30, notch: true) != nil { steps += 1 }
        #expect(steps >= 6, "a spun wheel isn't held to 0.4 s per Space")
        var glide = SpaceScrollGate()
        steps = 0
        for i in 0..<30 where glide.step(delta: 1, at: Double(i) / 30) != nil { steps += 1 }
        #expect(steps <= 3, "a glide's many small events still wait 0.4 s")
    }

    @Test func driftIsIgnored() {
        var gate = SpaceScrollGate()
        #expect(gate.step(delta: 0.1, at: 0) == nil)
        #expect(gate.step(delta: 1, at: 0.01) == .left, "drift doesn't start the cooldown")
    }
}

@Suite struct SwitcherOrderTests {
    @Test func recentWindowsComeFirstNewestFirst() {
        // On screen front to back: 5, 7, 9, 3. Used last: 9, then 3.
        let ordered = SwitcherOrder.mostRecentFirst([5, 7, 9, 3] as [UInt32], recent: [9, 3], id: { $0 })
        #expect(ordered == [9, 3, 5, 7])
    }

    @Test func historyOfClosedWindowsIsIgnored() {
        let ordered = SwitcherOrder.mostRecentFirst([1, 2] as [UInt32], recent: [8, 2, 8], id: { $0 })
        #expect(ordered == [2, 1])
    }
}

@Suite struct SwitcherCursorTests {
    @Test func startsOnThePreviousWindowAndWraps() {
        var c = SwitcherCursor(count: 3)
        #expect(c.index == 1)
        c.next(); #expect(c.index == 2)
        c.next(); #expect(c.index == 0)
        c.previous(); #expect(c.index == 2)
        #expect(SwitcherCursor(count: 1).index == 0)
    }

    @Test func hoverSelectsOnlyAnExistingItem() {
        var c = SwitcherCursor(count: 3)
        c.select(2); #expect(c.index == 2)
        c.select(3); #expect(c.index == 2)
        c.select(-1); #expect(c.index == 2)
    }
}

@Suite struct SwitcherStripTests {
    @Test func fewWindowsGetFullIcons() {
        let strip = SwitcherStrip(count: 3, available: 1400)
        #expect(strip.icon == SwitcherStrip.fullIcon)
        #expect(strip.width == 3 * 120 + 2 * 14 + 2 * 28)
    }

    @Test func clickFindsTheIconUnderIt() {
        let strip = SwitcherStrip(count: 3, available: 1400)
        // Icons at 28–148, 162–282, 296–416 of a 444 pt panel.
        #expect(strip.index(atX: 10) == nil)
        #expect(strip.index(atX: 30) == 0)
        #expect(strip.index(atX: 150) == 0)
        #expect(strip.index(atX: 160) == 1)
        #expect(strip.index(atX: 400) == 2)
        #expect(strip.index(atX: 430) == nil)
    }

    @Test func sixAppsMatchTheNativePanel() {
        #expect(SwitcherStrip(count: 6, available: 1400).width == 846)
    }

    @Test func manyWindowsShrinkToFit() {
        let strip = SwitcherStrip(count: 20, available: 1400)
        #expect(strip.icon < SwitcherStrip.fullIcon)
        #expect(strip.width <= 1400)
    }

    @Test func iconsNeverShrinkBelowTheMinimum() {
        #expect(SwitcherStrip(count: 200, available: 1000).icon == SwitcherStrip.minIcon)
    }

    @Test func everyLabelIsCentredUnderItsIcon() {
        let strip = SwitcherStrip(count: 8, available: 1400)
        let first = SwitcherStrip.padding + strip.cell / 2
        #expect(strip.labelCenter(index: 0) == first)
        #expect(strip.labelCenter(index: 7) == strip.width - first)
        #expect(strip.labelCenter(index: 4) == SwitcherStrip.padding + 4 * (strip.cell + SwitcherStrip.gap) + strip.cell / 2)
    }

    @Test func labelsAtTheEndsAreCutToFitCentred() {
        let strip = SwitcherStrip(count: 8, available: 1400)
        let first = SwitcherStrip.padding + strip.cell / 2
        let edge = 2 * (first - SwitcherStrip.labelMargin)
        #expect(strip.labelRoom(index: 0) == edge)
        #expect(strip.labelRoom(index: 7) == edge)
        #expect(strip.labelRoom(index: 4) == SwitcherStrip.labelWidth)
        // A cut label still stays inside the panel, clear of the corners.
        #expect(strip.labelCenter(index: 0) - strip.labelRoom(index: 0) / 2 == SwitcherStrip.labelMargin)
    }

    @Test func titleOnlyWhenTheAppHasSeveralWindows() {
        let owners = [1, 2, 1, 3]
        #expect(SwitcherStrip.showsTitle(owners: owners, index: 0))
        #expect(SwitcherStrip.showsTitle(owners: owners, index: 2))
        #expect(!SwitcherStrip.showsTitle(owners: owners, index: 1))
        #expect(!SwitcherStrip.showsTitle(owners: owners, index: 9))
    }
}

@Suite struct SwitcherFilterTests {
    @Test func aWindowAccessibilityListsIsShown() {
        #expect(SwitcherFilter.shows(onScreen: true, inAccessibility: true, onSomeSpace: true, appHidden: false))
        #expect(SwitcherFilter.shows(onScreen: false, inAccessibility: true, onSomeSpace: false, appHidden: false))
    }

    @Test func anInvisibleWindowIsHidden() {
        #expect(!SwitcherFilter.shows(onScreen: true, inAccessibility: false, onSomeSpace: true, appHidden: false))
        #expect(!SwitcherFilter.shows(onScreen: false, inAccessibility: false, onSomeSpace: false, appHidden: false))
    }

    @Test func aWindowOnAnotherSpaceIsShown() {
        #expect(SwitcherFilter.shows(onScreen: false, inAccessibility: false, onSomeSpace: true, appHidden: false))
    }

    @Test func unknownAnswersShowTheWindow() {
        #expect(SwitcherFilter.shows(onScreen: true, inAccessibility: nil, onSomeSpace: nil, appHidden: false))
        #expect(SwitcherFilter.shows(onScreen: false, inAccessibility: false, onSomeSpace: nil, appHidden: false))
        #expect(SwitcherFilter.shows(onScreen: false, inAccessibility: false, onSomeSpace: false, appHidden: true))
        #expect(SwitcherFilter.shows(onScreen: false, inAccessibility: nil, onSomeSpace: true, appHidden: false))
        #expect(SwitcherFilter.shows(onScreen: false, inAccessibility: nil, onSomeSpace: nil, appHidden: false))
    }

    @Test func plexHiddenWindowWithNoAccessibilityAnswerIsLeftOut() {
        #expect(!SwitcherFilter.shows(onScreen: false, inAccessibility: nil, onSomeSpace: false, appHidden: false))
    }
}

@Suite struct ScrollGlideTests {
    private func play(_ glide: inout ScrollGlide, frames: Int = 240) -> (x: Int, y: Int) {
        var total = (x: 0, y: 0)
        for _ in 0..<frames {
            let step = glide.step(1.0 / 120)
            total.x += Int(step.x)
            total.y += Int(step.y)
        }
        return total
    }

    @Test func oneNotchGlidesItsWholeDistanceThenStops() {
        var glide = ScrollGlide()
        glide.add(dx: 0, dy: 1, at: 0)
        let first = glide.step(1.0 / 120)
        #expect(first.y > 0 && Double(first.y) < glide.pixelsPerNotch / 2)
        var rest = glide
        let total = Int(first.y) + play(&rest).y
        #expect(total == Int(glide.pixelsPerNotch))
        #expect(rest.isIdle)
    }

    @Test func fastNotchesSpeedUp() {
        var slow = ScrollGlide()
        slow.add(dx: 0, dy: -1, at: 0)
        slow.add(dx: 0, dy: -1, at: 1)
        var fast = ScrollGlide()
        fast.add(dx: 0, dy: -1, at: 0)
        fast.add(dx: 0, dy: -1, at: 0.03)
        #expect(play(&fast).y < play(&slow).y)
        #expect(play(&slow).y == 0)
    }

    @Test func turningBackDropsWhatsLeft() {
        var glide = ScrollGlide()
        glide.add(dx: 0, dy: 1, at: 0)
        glide.add(dx: 0, dy: 1, at: 0.02)
        glide.add(dx: 0, dy: -1, at: 0.04)
        #expect(play(&glide).y == -Int(glide.pixelsPerNotch))
    }

    @Test func speedSetsTheDistanceAndSurvivesStop() {
        #expect(ScrollGlide().pixelsPerNotch == 90, "Mac Mouse Fix's Medium speed at Smoothness High")
        var glide = ScrollGlide(speed: 8)
        #expect(glide.pixelsPerNotch == 144)
        glide.add(dx: 0, dy: 1, at: 0)
        #expect(play(&glide).y == 144)
        glide.stop()
        #expect(glide.speed == 8)
        glide.speed = 2
        glide.add(dx: 0, dy: 1, at: 1)
        #expect(play(&glide).y == 36)
    }

    @Test func speedUpRisesWithNotchesPerSecondToTwice() {
        #expect(ScrollGlide.boost(gap: 1) == 1)
        #expect(ScrollGlide.boost(gap: ScrollGlide.slowGap) == 1)
        #expect(ScrollGlide.boost(gap: ScrollGlide.fastGap) == ScrollGlide.maxBoost)
        #expect(ScrollGlide.boost(gap: 0.001) == ScrollGlide.maxBoost)
        let middle = ScrollGlide.boost(gap: 0.03)
        #expect(middle > 1 && middle < ScrollGlide.maxBoost)
        #expect(ScrollGlide.boost(gap: 0.02) > middle)
    }

    @Test func linesAreATenthOfThePixelsRoundedAwayFromZero() {
        var glide = ScrollGlide()
        glide.add(dx: 0, dy: -1, at: 0)
        var pixels = 0, lines: Int64 = 0
        var first: ScrollGlide.Frame?
        for _ in 0..<240 {
            let frame = glide.step(1.0 / 120)
            if first == nil, !frame.isEmpty { first = frame }
            pixels += Int(frame.y)
            lines += frame.linesY
        }
        #expect(pixels == -90)
        #expect(lines == -9, "the lines add up to the pixels over the glide")
        #expect(first.map { $0.linesY <= -1 } == true, "the first frame gives at least one line")
    }

    @Test func theGapIsAveragedOverTheLastThreeAsMacMouseFixDoes() {
        var n = ScrollGlide.Notches()
        #expect(n.add(direction: 1, at: 0).gap == nil)
        // Primed with 0.16: the second notch averages 0.16 and 0.04.
        #expect(abs(n.add(direction: 1, at: 0.04).gap! - 0.1) < 1e-9)
        #expect(abs(n.add(direction: 1, at: 0.06).gap! - (0.16 + 0.04 + 0.02) / 3) < 1e-9)
        #expect(abs(n.add(direction: 1, at: 0.08).gap! - (0.04 + 0.02 + 0.02) / 3) < 1e-9)
        #expect(n.add(direction: -1, at: 0.1).gap == nil, "turning back starts again")
    }

    @Test func aNotchAfterAPauseGoesTheBaseDistance() {
        var glide = ScrollGlide()
        glide.add(dx: 0, dy: 1, at: 0)
        _ = play(&glide)
        glide.add(dx: 0, dy: 1, at: 0.5)
        #expect(play(&glide).y == 90)
    }

    @Test func flicksInARowSpeedUpAsFastScroll() {
        #expect(ScrollGlide.fastScroll(flicks: 0) == 1)
        #expect(ScrollGlide.fastScroll(flicks: 1) == 1)
        #expect(abs(ScrollGlide.fastScroll(flicks: 2) - 1.33) < 1e-9)
        #expect(abs(ScrollGlide.fastScroll(flicks: 3) - 2.0) < 0.01)
        #expect(ScrollGlide.fastScroll(flicks: 4) > 3.3)
        // Flicks of four notches 20 ms apart, a flick every 250 ms.
        var n = ScrollGlide.Notches()
        var counted: [Int] = []
        for flick in 0..<4 {
            for notch in 0..<4 {
                let r = n.add(direction: 1, at: Double(flick) * 0.25 + Double(notch) * 0.02)
                if notch == 0 { counted.append(r.flicks) }
            }
        }
        #expect(counted == [0, 1, 2, 3])
        // A slow pause breaks the run.
        #expect(n.add(direction: 1, at: 2.5).flicks == 0)
    }

    @Test func sidewaysWorksToo() {
        var glide = ScrollGlide()
        glide.add(dx: 3, dy: 0, at: 0)
        let total = play(&glide)
        #expect(total.x == Int(glide.pixelsPerNotch) && total.y == 0)
    }
}


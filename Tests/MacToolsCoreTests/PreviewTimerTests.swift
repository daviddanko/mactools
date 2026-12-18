import Foundation
import Testing
@testable import MacToolsCore

@Suite struct PreviewTimerTests {
    let t0 = Date(timeIntervalSince1970: 1000)

    @Test func countsDown() {
        let t = PreviewTimer(duration: 5, start: t0)
        #expect(t.remaining(at: t0.addingTimeInterval(2)) == 3)
        #expect(t.fraction(at: t0.addingTimeInterval(2)) == 0.6)
        #expect(!t.isExpired(at: t0.addingTimeInterval(4.99)))
        #expect(t.isExpired(at: t0.addingTimeInterval(5)))
    }

    @Test func pauseFreezesRemaining() {
        var t = PreviewTimer(duration: 5, start: t0)
        t.setPaused(true, at: t0.addingTimeInterval(1))
        #expect(t.remaining(at: t0.addingTimeInterval(30)) == 4)
        t.setPaused(false, at: t0.addingTimeInterval(30))
        #expect(t.remaining(at: t0.addingTimeInterval(32)) == 2)
    }

    @Test func repeatedPausesAccumulate() {
        var t = PreviewTimer(duration: 5, start: t0)
        t.setPaused(true, at: t0.addingTimeInterval(1))
        t.setPaused(false, at: t0.addingTimeInterval(3))
        t.setPaused(true, at: t0.addingTimeInterval(4))
        t.setPaused(false, at: t0.addingTimeInterval(10))
        #expect(t.remaining(at: t0.addingTimeInterval(11)) == 2)
    }

    @Test func pausingTwiceKeepsFirstPause() {
        var t = PreviewTimer(duration: 5, start: t0)
        t.setPaused(true, at: t0.addingTimeInterval(1))
        t.setPaused(true, at: t0.addingTimeInterval(3))
        t.setPaused(false, at: t0.addingTimeInterval(3))
        #expect(t.remaining(at: t0.addingTimeInterval(3)) == 4)
    }

    @Test func fractionClamps() {
        let t = PreviewTimer(duration: 5, start: t0)
        #expect(t.fraction(at: t0.addingTimeInterval(9)) == 0)
        #expect(t.fraction(at: t0.addingTimeInterval(-1)) == 1)
    }
}

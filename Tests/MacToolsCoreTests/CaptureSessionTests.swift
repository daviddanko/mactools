import Testing
@testable import MacToolsCore

@Suite struct CaptureSessionTests {
    @Test func fullHappyPath() {
        var s = CaptureSession()
        #expect(s.phase == .idle)
        #expect(s.handle(.shortcut) == [.startCapture])
        #expect(s.phase == .capturing)
        #expect(s.handle(.frameReady) == [.showOverlay])
        #expect(s.phase == .selecting)
        #expect(s.handle(.selectionMade) == [.closeOverlay, .copyAndPreview])
        #expect(s.phase == .previewing)
        #expect(s.handle(.previewOpened) == [.openEditor])
        #expect(s.phase == .editing)
        #expect(s.handle(.editorClosed) == [])
        #expect(s.phase == .idle)
    }

    @Test func cancelAndTimeoutReturnToIdle() {
        var s = CaptureSession()
        _ = s.handle(.shortcut)
        _ = s.handle(.frameReady)
        #expect(s.handle(.selectionCancelled) == [.closeOverlay])
        #expect(s.phase == .idle)
        _ = s.handle(.shortcut)
        _ = s.handle(.frameReady)
        _ = s.handle(.selectionMade)
        #expect(s.handle(.previewTimedOut) == [])
        #expect(s.phase == .idle)
        _ = s.handle(.shortcut)
        _ = s.handle(.frameReady)
        _ = s.handle(.selectionMade)
        #expect(s.handle(.previewDismissed) == [])
        #expect(s.phase == .idle)
    }

    @Test func shortcutWhileBusyIsIgnored() {
        var s = CaptureSession()
        _ = s.handle(.shortcut)
        #expect(s.handle(.shortcut) == [])
        #expect(s.phase == .capturing)
        _ = s.handle(.frameReady)
        #expect(s.handle(.shortcut) == [])
        #expect(s.phase == .selecting)
        _ = s.handle(.selectionMade)
        _ = s.handle(.previewOpened)
        #expect(s.handle(.shortcut) == [])
        #expect(s.phase == .editing)
    }

    @Test func failedCaptureReturnsToIdle() {
        var s = CaptureSession()
        _ = s.handle(.shortcut)
        #expect(s.handle(.captureFailed) == [.reportFailure])
        #expect(s.phase == .idle)
        #expect(s.handle(.shortcut) == [.startCapture])
    }

    @Test func newShortcutReplacesPreview() {
        var s = CaptureSession()
        _ = s.handle(.shortcut)
        _ = s.handle(.frameReady)
        _ = s.handle(.selectionMade)
        #expect(s.handle(.shortcut) == [.dismissPreview, .startCapture])
        #expect(s.phase == .capturing)
    }

    @Test func strayEventsAreIgnored() {
        var s = CaptureSession()
        #expect(s.handle(.frameReady) == [])
        #expect(s.phase == .idle)
        _ = s.handle(.shortcut)
        _ = s.handle(.frameReady)
        #expect(s.handle(.editorClosed) == [])
        #expect(s.phase == .selecting)
    }
}

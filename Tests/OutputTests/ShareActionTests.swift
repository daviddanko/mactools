import ActionAPI
import AppKit
import Testing
@testable import Output

@MainActor
final class PickerRecorder {
    private(set) var picker: NSSharingServicePicker?
    private(set) var anchor: NSView?

    func record(_ picker: NSSharingServicePicker, _ anchor: NSView) {
        self.picker = picker
        self.anchor = anchor
    }

    func waitForPicker() async -> NSSharingServicePicker {
        while picker == nil {
            await Task.yield()
        }
        return picker!
    }
}

@Suite struct ShareActionTests {
    @MainActor private func make() -> (ShareAction, PickerRecorder) {
        let recorder = PickerRecorder()
        let action = ShareAction { picker, anchor in
            recorder.record(picker, anchor)
        }
        return (action, recorder)
    }

    @MainActor private func service() -> NSSharingService {
        NSSharingService(title: "T", image: NSImage(), alternateImage: nil) {}
    }

    @MainActor private func start(_ action: ShareAction) -> Task<ActionResult, Never> {
        let context = ActionContext(window: nil, anchor: NSView(), pixelsPerPoint: 1)
        return Task { @MainActor in
            await action.perform(image: TestImage.solid(width: 6, height: 3), context: context)
        }
    }

    @Test @MainActor func noAnchorStays() async {
        let (action, recorder) = make()
        let result = await action.perform(image: TestImage.solid(width: 6, height: 3), context: ActionContext(window: nil))
        #expect(result == .stay)
        #expect(recorder.picker == nil)
    }

    @Test @MainActor func dismissStays() async {
        let (action, recorder) = make()
        let task = start(action)
        let picker = await recorder.waitForPicker()
        #expect(recorder.anchor != nil)
        action.sharingServicePicker(picker, didChoose: nil)
        #expect(await task.value == .stay)
    }

    @Test @MainActor func sharedCloses() async {
        let (action, recorder) = make()
        let task = start(action)
        let picker = await recorder.waitForPicker()
        let service = self.service()
        action.sharingServicePicker(picker, didChoose: service)
        #expect(action.sharingServicePicker(picker, delegateFor: service) === action)
        action.sharingService(service, didShareItems: [])
        #expect(await task.value == .close)
    }

    @Test @MainActor func failedStays() async {
        let (action, recorder) = make()
        let task = start(action)
        let picker = await recorder.waitForPicker()
        let service = self.service()
        action.sharingServicePicker(picker, didChoose: service)
        action.sharingService(service, didFailToShareItems: [], error: CocoaError(.userCancelled))
        #expect(await task.value == .stay)
    }

    @Test @MainActor func cancelResumesAPendingShare() async {
        let (action, recorder) = make()
        let task = start(action)
        _ = await recorder.waitForPicker()
        action.cancel()
        #expect(await task.value == .stay)
        action.sharingService(service(), didShareItems: [])
    }

    @Test @MainActor func secondPerformReplacesAStuckShare() async {
        let (action, recorder) = make()
        let first = start(action)
        let stuck = await recorder.waitForPicker()
        action.sharingServicePicker(stuck, didChoose: service())
        let second = start(action)
        #expect(await first.value == .stay)
        while recorder.picker === stuck {
            await Task.yield()
        }
        let service = self.service()
        action.sharingServicePicker(recorder.picker!, didChoose: service)
        action.sharingService(service, didShareItems: [])
        #expect(await second.value == .close)
    }

    @Test @MainActor func serviceWindowIsTheEditor() async {
        let (action, recorder) = make()
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 50, height: 50), styleMask: [.borderless], backing: .buffered, defer: true)
        let context = ActionContext(window: window, anchor: NSView(), pixelsPerPoint: 1)
        let task = Task { @MainActor in
            await action.perform(image: TestImage.solid(width: 6, height: 3), context: context)
        }
        let picker = await recorder.waitForPicker()
        let service = self.service()
        action.sharingServicePicker(picker, didChoose: service)
        var scope = NSSharingService.SharingContentScope.item
        let source = withUnsafeMutablePointer(to: &scope) { pointer in
            action.sharingService(service, sourceWindowForShareItems: [], sharingContentScope: pointer)
        }
        #expect(source === window)
        action.cancel()
        #expect(await task.value == .stay)
    }

    @Test @MainActor func imageHasPointSize() throws {
        let image = try #require(ShareAction.item(for: TestImage.solid(width: 40, height: 20), pixelsPerPoint: 2))
        #expect(image.size == CGSize(width: 20, height: 10))
    }
}

import AppKit
import PreviewAPI

extension ScreenInfo {
    @MainActor
    init?(displayID: CGDirectDisplayID) {
        guard let screen = NSScreen.screens.first(where: { $0.displayID == displayID }) else { return nil }
        self.init(screen: screen)
    }

    @MainActor
    static func containing(_ point: CGPoint) -> ScreenInfo? {
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(point, $0.frame, false) }) ?? NSScreen.main else { return nil }
        return ScreenInfo(screen: screen)
    }

    @MainActor
    init?(screen: NSScreen) {
        guard let displayID = screen.displayID else { return nil }
        self.init(
            displayID: displayID,
            frame: screen.frame,
            safeAreaTop: screen.safeAreaInsets.top,
            auxiliaryLeftWidth: screen.auxiliaryTopLeftArea?.width,
            auxiliaryRightWidth: screen.auxiliaryTopRightArea?.width,
            menuBarHeight: max(0, screen.frame.maxY - screen.visibleFrame.maxY)
        )
    }
}

extension NSScreen {
    var displayID: CGDirectDisplayID? {
        deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
    }
}

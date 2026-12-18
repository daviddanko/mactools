import AppKit
import CaptureAPI
import MacToolsCore
import Imaging
import ScreenCaptureKit

@MainActor
public final class ScreenCaptureKitCapturer: ScreenCapturer {
    private static let requestedKey = "capture.permissionRequested"

    private let excludingBundleID: String
    private let defaults: UserDefaults
    private let log = Log.logger("capture")

    public init(excludingBundleID: String, defaults: UserDefaults = .standard) {
        self.excludingBundleID = excludingBundleID
        self.defaults = defaults
    }

    public var permission: CapturePermission {
        CGPreflightScreenCaptureAccess() ? .granted : .notGranted
    }

    public func requestPermission() {
        _ = CGRequestScreenCaptureAccess()
    }

    public func requestPermissionOnce() {
        guard permission != .granted, !defaults.bool(forKey: Self.requestedKey) else { return }
        defaults.set(true, forKey: Self.requestedKey)
        requestPermission()
    }

    public func captureDisplay(containing point: CGPoint) async throws -> Frame {
        guard permission == .granted else {
            if defaults.bool(forKey: Self.requestedKey) {
                throw CaptureError.permissionDenied
            }
            defaults.set(true, forKey: Self.requestedKey)
            requestPermission()
            throw CaptureError.permissionRequested
        }
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(point, $0.frame, false) }) ?? NSScreen.main,
              let displayID = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID else {
            throw CaptureError.displayNotFound
        }
        let screenFrame = screen.frame
        let scale = screen.backingScaleFactor
        let started = Date()
        do {
            let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
            let contentMs = Self.milliseconds(since: started)
            guard let display = content.displays.first(where: { $0.displayID == displayID }) else {
                throw CaptureError.displayNotFound
            }
            let own = content.applications.filter { $0.bundleIdentifier == excludingBundleID }
            let filter = SCContentFilter(display: display, excludingApplications: own, exceptingWindows: [])
            let configuration = SCStreamConfiguration()
            configuration.width = Int(CGFloat(display.width) * scale)
            configuration.height = Int(CGFloat(display.height) * scale)
            configuration.showsCursor = false
            let imageStarted = Date()
            let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration)
            log.debug("Captured \(image.width, privacy: .public)×\(image.height, privacy: .public) px: content \(contentMs, privacy: .public) ms, image \(Self.milliseconds(since: imageStarted), privacy: .public) ms")
            return Frame(image: image, pointSize: screenFrame.size, displayID: displayID, screenFrame: screenFrame)
        } catch let error as CaptureError {
            throw error
        } catch {
            log.error("Capture failed: \(String(describing: error), privacy: .public)")
            throw CaptureError.failed(error.localizedDescription)
        }
    }

    private static func milliseconds(since date: Date) -> Int {
        Int(Date().timeIntervalSince(date) * 1000)
    }
}

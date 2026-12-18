import CoreGraphics
import Imaging

public enum CapturePermission: Sendable, Equatable {
    case granted
    case notGranted
}

public enum CaptureError: Error, Equatable {
    case permissionRequested
    case permissionDenied
    case displayNotFound
    case failed(String)
}

@MainActor
public protocol ScreenCapturer: AnyObject {
    var permission: CapturePermission { get }
    func requestPermission()
    func captureDisplay(containing point: CGPoint) async throws -> Frame
}

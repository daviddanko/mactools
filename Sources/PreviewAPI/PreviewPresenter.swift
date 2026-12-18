import CoreGraphics
import Foundation

public enum PreviewContent: @unchecked Sendable {
    case copied(thumbnail: CGImage, from: CGRect)
    case message(title: String, detail: String, actionTitle: String?)
}

@MainActor
public protocol PreviewPresenter: AnyObject {
    func present(
        _ content: PreviewContent,
        seconds: TimeInterval,
        on screen: ScreenInfo,
        open: @escaping @MainActor () -> Void,
        dismissed: @escaping @MainActor () -> Void
    )
    func dismiss()
}

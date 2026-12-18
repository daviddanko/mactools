import CoreGraphics
import Observation
import PreviewAPI

@MainActor
@Observable
final class IslandModel {
    let content: PreviewContent
    let layout: IslandLayout
    var isOpen = false
    var thumbnailVisible = false
    var hovering = false
    var fraction: Double = 1
    @ObservationIgnored var onOpen: (@MainActor () -> Void)?
    @ObservationIgnored var onDismiss: (@MainActor () -> Void)?

    init(content: PreviewContent, layout: IslandLayout) {
        self.content = content
        self.layout = layout
    }

    var opensOnClick: Bool {
        switch content {
        case .copied: true
        case .message(_, _, let action): action != nil
        }
    }

    var slotOffset: CGSize {
        CGSize(
            width: layout.thumbnailSlot.minX - layout.open.minX,
            height: layout.open.maxY - layout.thumbnailSlot.maxY
        )
    }
}

import AppKit
import SwiftUI

struct ShareAnchorView: NSViewRepresentable {
    let model: EditorModel

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        model.shareAnchor = view
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        model.shareAnchor = nsView
    }
}

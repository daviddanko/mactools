import SwiftUI

struct SelectTextButton: View {
    let model: EditorModel

    var body: some View {
        let model = model
        ToolbarIconButton(model: model, tip: .selectText(model.liveTextPhase), symbol: "text.viewfinder", isOn: model.isSelectingText, isEnabled: true) {
            model.fromToolbar { model.toggleSelectText() }
        }
        .overlay(alignment: .bottomTrailing) {
            if model.liveTextPhase == .analysing {
                ProgressView()
                    .controlSize(.mini)
                    .padding(1)
                    .allowsHitTesting(false)
            }
        }
    }
}

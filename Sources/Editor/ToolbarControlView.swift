import SwiftUI

struct ToolbarControlView: View {
    let model: EditorModel
    let control: ToolbarControl

    var body: some View {
        switch control {
        case .selectText:
            SelectTextButton(model: model)
        }
    }
}

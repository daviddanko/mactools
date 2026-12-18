import SwiftUI

struct ToolbarControlView: View {
    let model: EditorModel
    let control: ToolbarControl

    var body: some View {
        let model = model
        switch control {
        case .selectText:
            SelectTextButton(model: model)
        case .undo:
            ToolbarIconButton(model: model, tip: .undo, symbol: "arrow.uturn.backward", isOn: false, isEnabled: model.canUndo) {
                model.fromToolbar { model.onCommand?(.undo) }
            }
        case .redo:
            ToolbarIconButton(model: model, tip: .redo, symbol: "arrow.uturn.forward", isOn: false, isEnabled: model.canRedo) {
                model.fromToolbar { model.onCommand?(.redo) }
            }
        case .share:
            ToolbarIconButton(model: model, tip: .share, symbol: "square.and.arrow.up", isOn: false, isEnabled: true) {
                model.fromToolbar { model.onCommand?(.share) }
            }
            .background(ShareAnchorView(model: model))
        case .save:
            ToolbarIconButton(model: model, tip: .save, symbol: "square.and.arrow.down", isOn: false, isEnabled: true) {
                model.fromToolbar { model.onCommand?(.save) }
            }
        case .copy:
            CopyButton(model: model)
                .padding(.leading, 6)
        }
    }
}

struct CopyButton: View {
    let model: EditorModel

    var body: some View {
        let model = model
        Button {
            model.fromToolbar { model.onCommand?(.copy) }
        } label: {
            Text("Copy")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .fixedSize()
                .padding(.horizontal, 16)
                .frame(height: 30)
                .background(Capsule().fill(Color.accentColor))
                .overlay(Capsule().fill(Color.white.opacity(model.hovered == ToolbarTip.copy.id ? 0.14 : 0)))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .toolbarTip(model, .copy)
    }
}

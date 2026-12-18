import SwiftUI
import ToolAPI

struct ToolbarView: View {
    let model: EditorModel

    var body: some View {
        let model = model
        HStack(spacing: 2) {
            content
        }
        .padding(.leading, 18)
        .padding(.trailing, 14)
        .frame(maxWidth: .infinity, minHeight: 64, maxHeight: 64)
        .background(Color.clear.contentShape(Rectangle()).gesture(WindowDragGesture()))
        .background {
            Rectangle()
                .fill(Color.white.opacity(0.06))
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(Color.white.opacity(0.08))
                        .frame(height: 1)
                }
                .allowsHitTesting(false)
        }
        .environment(\.colorScheme, .dark)
    }

    @ViewBuilder
    private var content: some View {
        let model = model
        Button {
            model.fromToolbar { model.onCommand?(.close) }
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 7, weight: .bold))
                .foregroundStyle(Color.white.opacity(0.8))
                .frame(width: 16, height: 16)
                .background(Circle().fill(Color.white.opacity(model.hovered == ToolbarTip.close.id ? 0.36 : 0.22)))
                .frame(width: 26, height: 26)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .toolbarTip(model, .close)
        .padding(.trailing, 12)

        ForEach(ToolbarLayout.items(model.tools), id: \.self) { item in
            switch item {
            case .tool(let id):
                ToolButton(model: model, id: id)
            case .control(let control):
                ToolbarControlView(model: model, control: control)
            case .divider:
                ToolbarSeparator()
            case .space:
                Spacer(minLength: 12)
            }
        }
    }
}

struct ToolButton: View {
    let model: EditorModel
    let id: ToolID

    var body: some View {
        let model = model
        if let descriptor = model.descriptor(id) {
            ToolbarIconButton(model: model, tip: .tool(descriptor), symbol: descriptor.symbol, isOn: model.currentTool == id && !model.isSelectingText, isEnabled: true) {
                model.fromToolbar { model.selectTool(id) }
            }
        }
    }
}

struct ToolbarSeparator: View {
    var body: some View {
        Rectangle()
            .fill(Color.white.opacity(0.16))
            .frame(width: 1, height: 26)
            .padding(.horizontal, 10)
    }
}

extension View {
    func toolbarTip(_ model: EditorModel, _ tip: ToolbarTip) -> some View {
        onHover { inside in
            if inside {
                model.hoverBegan(tip)
            } else {
                model.hoverEnded(tip.id)
            }
        }
    }
}

enum Highlight {
    static let selectedIcon = Color(.sRGB, red: 0x9C / 255, green: 0xCB / 255, blue: 1, opacity: 1)

    static func opacity(on: Bool, hovered: Bool) -> Double {
        (on ? 0.1 : 0) + (hovered ? 0.07 : 0)
    }

    static func selectedOpacity(hovered: Bool) -> Double {
        hovered ? 0.36 : 0.28
    }

    static func tile(selected: Bool, open: Bool, hovered: Bool) -> Color {
        if selected {
            return Color(.sRGB, red: 0x0A / 255, green: 0x84 / 255, blue: 1, opacity: selectedOpacity(hovered: hovered))
        }
        return Color.white.opacity(opacity(on: open, hovered: hovered))
    }
}

struct ToolbarIconButton: View {
    let model: EditorModel
    let tip: ToolbarTip
    let symbol: String
    let isOn: Bool
    let isEnabled: Bool
    var isPlain = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .regular))
                .foregroundStyle(isOn ? Highlight.selectedIcon : Color.white.opacity(0.84))
                .frame(minWidth: 38, minHeight: 36)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(isPlain ? Color.clear : Highlight.tile(selected: isOn, open: false, hovered: isEnabled && model.hovered == tip.id)))
                .contentShape(Rectangle())
        }
        .buttonStyle(ToolbarPressStyle())
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.3)
        .toolbarTip(model, tip)
    }
}

struct ToolbarPressStyle: ButtonStyle {
    var cornerRadius: CGFloat = 10

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).fill(Color.white.opacity(configuration.isPressed ? 0.14 : 0)))
    }
}

import AppKit
import SwiftUI
import ToolAPI

/// Takes the click that brings an inactive editor forward, so a drag on the
/// toolbar moves the window on the first try instead of only focusing it.
final class ToolbarHostingView: NSHostingView<ToolbarView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

struct ToolbarView: View {
    let model: EditorModel

    var body: some View {
        HStack(spacing: 2) {
            tools
        }
        .frame(maxWidth: .infinity, minHeight: 64, maxHeight: 64)
        .overlay(alignment: .leading) {
            closeButton
                .padding(.leading, 18)
        }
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
        .allowsWindowActivationEvents(true)
    }

    /// The macOS window close button's red.
    static let closeRed = Color(.sRGB, red: 0xFF / 255, green: 0x5F / 255, blue: 0x57 / 255, opacity: 1)

    private var closeButton: some View {
        let model = model
        return Button {
            model.fromToolbar { model.onCommand?(.close) }
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 7, weight: .bold))
                .foregroundStyle(Color.black.opacity(0.6))
                .frame(width: 16, height: 16)
                .background(Circle().fill(Self.closeRed).brightness(model.hovered == ToolbarTip.close.id ? 0.08 : 0))
                .frame(width: 26, height: 26)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .toolbarTip(model, .close)
    }

    private var tools: some View {
        let model = model
        return ForEach(ToolbarLayout.items(model.tools), id: \.self) { item in
            switch item {
            case .tool(let id):
                ToolButton(model: model, id: id)
            case .control(let control):
                ToolbarControlView(model: model, control: control)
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

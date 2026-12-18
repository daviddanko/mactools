import AppKit
import SwiftUI

struct TipView: View {
    let tip: ToolbarTip

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 10) {
                Text(tip.title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.95))
                Spacer(minLength: 0)
                if let keys = tip.keys {
                    Keycap(text: keys)
                }
            }
            if let detail = tip.detail {
                Text(detail)
                    .font(.system(size: 11))
                    .foregroundStyle(Color.white.opacity(0.62))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .frame(width: TipController.width, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(white: 0.2).opacity(0.94)))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.white.opacity(0.12), lineWidth: 0.5))
        .environment(\.colorScheme, .dark)
    }
}

@MainActor
final class TipController {
    static let width: CGFloat = 232
    private var panel: NSPanel?

    func show(_ tip: ToolbarTip, below window: NSWindow, toolbarHeight: CGFloat) {
        let host = NSHostingView(rootView: TipView(tip: tip))
        let size = host.fittingSize
        host.frame = CGRect(origin: .zero, size: size)
        let panel = self.panel ?? makePanel()
        panel.contentView = host
        let frame = window.frame
        let x = min(max(NSEvent.mouseLocation.x - size.width / 2, frame.minX + 8), frame.maxX - size.width - 8)
        let top = frame.maxY - toolbarHeight + 2
        panel.setFrame(CGRect(x: x, y: top - size.height, width: size.width, height: size.height), display: true)
        if panel.parent !== window {
            panel.parent?.removeChildWindow(panel)
            window.addChildWindow(panel, ordered: .above)
        }
        panel.orderFront(nil)
        self.panel = panel
    }

    func hide() {
        guard let panel else { return }
        panel.parent?.removeChildWindow(panel)
        panel.orderOut(nil)
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.level = .floating
        panel.animationBehavior = .none
        panel.isReleasedWhenClosed = false
        panel.appearance = NSAppearance(named: .darkAqua)
        return panel
    }
}

struct Keycap: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(Color.white.opacity(0.5))
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 5)
            .frame(minWidth: 18, minHeight: 16)
            .background(RoundedRectangle(cornerRadius: 4, style: .continuous).stroke(Color.white.opacity(0.3), lineWidth: 1))
    }
}

import PreviewAPI
import SwiftUI

enum IslandStyle {
    static let spring = Animation.spring(response: 0.5, dampingFraction: 0.78)
    static let contentIn = Animation.easeOut(duration: 0.25).delay(0.15)
    static let contentOut = Animation.easeOut(duration: 0.15)
    static let secondary = Color.white.opacity(0.62)
    static let notchRadius: CGFloat = 26
}

struct IslandView: View {
    let model: IslandModel

    var body: some View {
        let model = model
        let layout = model.layout
        let size = model.isOpen ? layout.open.size : layout.closed.size
        let shape = UnevenRoundedRectangle(
            cornerRadii: RectangleCornerRadii(
                topLeading: layout.hasNotch ? 0 : size.height / 2,
                bottomLeading: layout.hasNotch ? min(IslandStyle.notchRadius, size.height / 2) : size.height / 2,
                bottomTrailing: layout.hasNotch ? min(IslandStyle.notchRadius, size.height / 2) : size.height / 2,
                topTrailing: layout.hasNotch ? 0 : size.height / 2
            ),
            style: .continuous
        )
        VStack(spacing: 0) {
            ZStack(alignment: .topLeading) {
                IslandContent(model: model)
                    .frame(width: layout.open.width, height: layout.open.height, alignment: .topLeading)
                    .opacity(model.isOpen ? 1 : 0)
                    .animation(model.isOpen ? IslandStyle.contentIn : IslandStyle.contentOut, value: model.isOpen)
            }
            .frame(width: size.width, height: size.height, alignment: .top)
            .clipShape(shape)
            .background(
                shape
                    .fill(.black)
                    .overlay {
                        if !layout.hasNotch {
                            shape.stroke(Color.white.opacity(0.15), lineWidth: 0.5)
                        }
                    }
                    .shadow(color: .black.opacity(layout.hasNotch ? 0 : 0.45), radius: 20, y: 10)
            )
            .opacity(layout.hasNotch || model.isOpen ? 1 : 0)
            .contentShape(shape)
            .onTapGesture {
                if model.opensOnClick {
                    model.onOpen?()
                }
            }
            .animation(IslandStyle.spring, value: model.isOpen)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .environment(\.colorScheme, .dark)
    }
}

struct IslandContent: View {
    let model: IslandModel

    var body: some View {
        let offset = model.slotOffset
        HStack(spacing: 12) {
            switch model.content {
            case .copied(let thumbnail, _):
                Image(decorative: thumbnail, scale: 1)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: model.layout.thumbnailSlot.width, height: model.layout.thumbnailSlot.height)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .opacity(model.thumbnailVisible ? 1 : 0)
                TextPair(title: "Copied to clipboard", detail: "Click to mark up")
            case .message(let title, let detail, let action):
                TextPair(title: title, detail: detail)
                if let action {
                    Text(action)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(.white))
                        .onTapGesture { model.onOpen?() }
                }
            }
            CountdownControl(model: model)
        }
        .frame(height: model.layout.thumbnailSlot.height)
        .padding(.leading, offset.width)
        .padding(.trailing, offset.width)
        .padding(.top, offset.height)
    }
}

struct TextPair: View {
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(.white)
            Text(detail)
                .font(.system(size: 11.5))
                .foregroundStyle(IslandStyle.secondary)
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct CountdownControl: View {
    let model: IslandModel

    var body: some View {
        ZStack {
            if model.hovering {
                Button {
                    model.onDismiss?()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Color.black.opacity(0.6))
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(Color(.sRGB, red: 0xFF / 255, green: 0x5F / 255, blue: 0x57 / 255, opacity: 1)))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
            } else {
                Circle()
                    .stroke(Color.white.opacity(0.15), lineWidth: 2.4)
                Circle()
                    .trim(from: 0, to: model.fraction)
                    .stroke(Color.white, style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
        }
        .frame(width: 22, height: 22)
        .padding(2)
    }
}

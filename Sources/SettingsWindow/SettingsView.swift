import MacToolsCore
import SwiftUI

struct SettingsView: View {
    let model: SettingsModel
    let onClose: @MainActor () -> Void

    /// From macOS 27.3 the extras are allowed under System & App Protection
    /// Override, no longer Accessibility.
    static let accessHelp = ProcessInfo.processInfo.isOperatingSystemAtLeast(OperatingSystemVersion(majorVersion: 27, minorVersion: 3, patchVersion: 0))
        ? "Allow MacTools in System & App Protection Override."
        : "Allow MacTools in Accessibility."

    /// The header stays put; the rest scrolls when the window is capped to a short screen.
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                CloseButton(action: onClose)
                Text("MacTools Settings")
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
            }
            .padding(.horizontal, 18)
            .frame(height: 60)

            ScrollView(.vertical) {
                sections
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .font(.system(size: 13))
        .foregroundStyle(Color.white.opacity(0.92))
        .frame(width: SettingsWindowController.width, alignment: .leading)
        .frame(maxHeight: .infinity, alignment: .top)
        .environment(\.colorScheme, .dark)
    }

    private var sections: some View {
        let model = model
        return VStack(alignment: .leading, spacing: 0) {
            SettingsSection(title: "General") {
                SettingsRow {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Capture shortcut")
                        SettingsHelp(text: "Needs ⌘, ⌃ or ⌥. Turn off macOS shortcuts it clashes with.")
                    }
                } trailing: {
                    VStack(alignment: .trailing, spacing: 4) {
                        ShortcutButton(model: model)
                        Text(model.shortcutError ?? " ")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Color.red.opacity(0.9))
                            .lineLimit(1)
                    }
                    .frame(width: 180, alignment: .trailing)
                }
                SettingsDivider()
                SettingsRow {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Launch at login")
                        if model.loginStatus == .requiresApproval {
                            HStack(spacing: 6) {
                                SettingsHelp(text: "Allow it in Login Items.")
                                Button("Open") { model.openLoginItems() }
                                    .controlSize(.small)
                            }
                        }
                        if model.loginFailed {
                            SettingsHelp(text: "Couldn't change it.")
                        }
                    }
                } trailing: {
                    Toggle("", isOn: Binding(get: { model.loginStatus == .enabled || model.loginStatus == .requiresApproval }, set: { model.setLaunchAtLogin($0) }))
                        .toggleStyle(.switch)
                        .labelsHidden()
                }
            }

            SettingsSection(title: "Selection") {
                SettingsRow {
                    Text("Frost")
                } trailing: {
                    SettingsSlider(value: model.settings.frost, range: AppSettings.frostRange, suffix: "") { model.setFrost($0) }
                }
            }

            SettingsSection(title: "Preview") {
                SettingsRow {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Shows for")
                        SettingsHelp(text: "Hover to keep it. Copied either way.")
                    }
                } trailing: {
                    SettingsSlider(value: model.settings.previewSeconds, range: AppSettings.previewRange, suffix: " s") { model.setPreviewSeconds($0) }
                }
            }

            SettingsSection(title: "Extras") {
                ExtraToggle(title: "Middle click", help: "Three-finger click or tap.", isOn: model.settings.middleClick) { model.setMiddleClick($0) }
                SettingsDivider()
                ExtraToggle(title: "⌃ + scroll switches Spaces", help: "One Space per notch.", isOn: model.settings.spaceScroll) { model.setSpaceScroll($0) }
                SettingsDivider()
                ExtraToggle(title: "⌘Tab shows every window", help: "Windows, not apps. Click one to switch.", isOn: model.settings.windowSwitcher) { model.setWindowSwitcher($0) }
                SettingsDivider()
                ExtraToggle(title: "Smooth scrolling", help: "Mouse wheel only. The trackpad is unchanged.", isOn: model.settings.smoothScroll) { model.setSmoothScroll($0) }
                if model.settings.smoothScroll {
                    SettingsDivider()
                    SettingsRow {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Scroll speed")
                            SettingsHelp(text: "How far one notch goes.")
                        }
                    } trailing: {
                        SettingsSlider(value: model.settings.scrollSpeed, range: AppSettings.scrollSpeedRange, suffix: "") { model.setScrollSpeed($0) }
                    }
                }
                if model.extrasNeedAccess {
                    SettingsDivider()
                    SettingsRow {
                        SettingsHelp(text: Self.accessHelp)
                    } trailing: {
                        Button("Open") { model.openAccessibilitySettings() }
                            .controlSize(.small)
                    }
                }
            }

            SettingsSection(title: "Reverse scrolling") {
                if model.settings.mice.isEmpty {
                    SettingsRow {
                        SettingsHelp(text: "Connect a mouse to set it. Each mouse is remembered.")
                    } trailing: {
                        EmptyView()
                    }
                }
                ForEach(Array(model.settings.mice.enumerated()), id: \.element.id) { index, mouse in
                    if index > 0 { SettingsDivider() }
                    MouseRow(model: model, mouse: mouse, connected: model.connectedMice.contains(mouse.id))
                }
            }

            SettingsSection(title: "Menu bar") {
                SettingsRow {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Show menu bar icon")
                        SettingsHelp(text: "Reopen MacTools to get it back.")
                    }
                } trailing: {
                    Toggle("", isOn: Binding(get: { model.settings.showMenuBarIcon }, set: { model.setShowMenuBarIcon($0) }))
                        .toggleStyle(.switch)
                        .labelsHidden()
                }
            }

            HStack(spacing: 8) {
                Text(model.footer)
                if !model.screenRecordingAllowed {
                    Button("Open System Settings") { model.openScreenRecordingSettings() }
                        .controlSize(.small)
                }
            }
            .font(.system(size: 11.5))
            .foregroundStyle(Color.white.opacity(0.5))
            .padding(.horizontal, 22)
            .padding(.top, 14)
            .padding(.bottom, 18)
        }
        .frame(width: SettingsWindowController.width, alignment: .leading)
    }
}

struct CloseButton: View {
    let action: @MainActor () -> Void

    var body: some View {
        Button(action: action) {
            CloseMark()
                .stroke(Color(white: 0.12).opacity(0.9), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                .frame(width: 8, height: 8)
                .frame(width: 26, height: 26)
                .background(Circle().fill(Color(white: 0.92).opacity(0.85)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
    }
}

struct CloseMark: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        return path
    }
}

struct SettingsSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased())
                .font(.system(size: 11, weight: .semibold))
                .kerning(0.4)
                .foregroundStyle(Color.white.opacity(0.45))
                .padding(.horizontal, 22)
                .padding(.top, 14)
            VStack(spacing: 0) {
                content
            }
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white.opacity(0.06)))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.white.opacity(0.1), lineWidth: 0.5))
            .padding(.horizontal, 14)
        }
    }
}

struct SettingsRow<Leading: View, Trailing: View>: View {
    @ViewBuilder let leading: Leading
    @ViewBuilder let trailing: Trailing

    var body: some View {
        HStack(spacing: 12) {
            leading
                .frame(maxWidth: .infinity, alignment: .leading)
            trailing
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .frame(minHeight: 46)
    }
}

struct SettingsDivider: View {
    var body: some View {
        Rectangle()
            .fill(Color.white.opacity(0.08))
            .frame(height: 0.5)
    }
}

struct SettingsHelp: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 11.5))
            .foregroundStyle(Color.white.opacity(0.5))
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct SettingsSlider: View {
    let value: Int
    let range: ClosedRange<Int>
    let suffix: String
    let onChange: @MainActor (Int) -> Void

    var body: some View {
        let onChange = onChange
        HStack(spacing: 10) {
            Slider(value: Binding(get: { Double(value) }, set: { onChange(Int($0.rounded())) }), in: Double(range.lowerBound)...Double(range.upperBound), step: 1)
                .frame(width: 150)
            Text("\(value)\(suffix)")
                .monospacedDigit()
                .frame(width: 34, alignment: .trailing)
        }
    }
}

struct ShortcutButton: View {
    let model: SettingsModel

    var body: some View {
        let model = model
        Button {
            model.beginRecording()
        } label: {
            Text(model.isRecording ? "Press keys…" : model.settings.shortcut.displayString)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Color.white.opacity(model.isRecording ? 1 : 0.92))
                .padding(.horizontal, 12)
                .frame(minWidth: 96, minHeight: 28)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(model.isRecording ? Color.accentColor : Color.white.opacity(0.08)))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.white.opacity(model.isRecording ? 0.25 : 0.14), lineWidth: 1))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct ExtraToggle: View {
    let title: String
    let help: String
    let isOn: Bool
    let set: @MainActor (Bool) -> Void

    var body: some View {
        SettingsRow {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                SettingsHelp(text: help)
            }
        } trailing: {
            Toggle("", isOn: Binding(get: { isOn }, set: { set($0) }))
                .toggleStyle(.switch)
                .labelsHidden()
        }
    }
}

/// One remembered mouse: reverse its wheel or not, and forget it while it's away.
struct MouseRow: View {
    let model: SettingsModel
    let mouse: MouseSetting
    let connected: Bool

    var body: some View {
        let model = model
        let id = mouse.id
        SettingsRow {
            VStack(alignment: .leading, spacing: 2) {
                Text(mouse.name)
                SettingsHelp(text: connected ? "Connected. The trackpad is unchanged." : "Not connected")
            }
        } trailing: {
            HStack(spacing: 10) {
                if !connected {
                    Button("Forget") { model.forgetMouse(id) }
                        .controlSize(.small)
                }
                Toggle("", isOn: Binding(get: { mouse.reverse }, set: { model.setReverse($0, mouse: id) }))
                    .toggleStyle(.switch)
                    .labelsHidden()
            }
        }
    }
}

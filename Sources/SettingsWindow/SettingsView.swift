import AppKit
import MacToolsCore
import SwiftUI

/// The panels' own colour over their Liquid Glass: in Dark Mode a dark grey,
/// in Light Mode a light one, that lets only a hint of what's behind through,
/// as in System Settings, so text stays easy to read on any wallpaper. With
/// Reduce Transparency on it is solid. (Read from NSWorkspace, not SwiftUI's
/// environment: the Command Line Tools have no SwiftUI macro plugins.)
enum PanelStyle {
    static let fill = Color(nsColor: NSColor(name: nil) { appearance in
        let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let alpha: CGFloat = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency ? 1 : 0.88
        return dark
            ? NSColor(srgbRed: 0.115, green: 0.115, blue: 0.125, alpha: alpha)
            : NSColor(srgbRed: 0.955, green: 0.955, blue: 0.96, alpha: alpha)
    })

    static let sidebar = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor.black.withAlphaComponent(0.14)
            : NSColor.black.withAlphaComponent(0.035)
    })
}

/// The pages in the sidebar.
enum SettingsPage: String, CaseIterable, Identifiable {
    case general, capture, clipboard, switcher, mouse

    var id: Self { self }

    var title: String {
        switch self {
        case .general: "General"
        case .capture: "Capture"
        case .clipboard: "Clipboard"
        case .switcher: "Windows"
        case .mouse: "Mouse & Trackpad"
        }
    }

    var symbol: String {
        switch self {
        case .general: "gearshape.fill"
        case .capture: "camera.viewfinder"
        case .clipboard: "doc.on.clipboard.fill"
        case .switcher: "rectangle.stack.fill"
        case .mouse: "computermouse.fill"
        }
    }

    var tint: Color {
        switch self {
        case .general: Color(white: 0.52)
        case .capture: .blue
        case .clipboard: .green
        case .switcher: .red
        case .mouse: .orange
        }
    }
}

/// A Liquid Glass panel with a sidebar of pages, as in System Settings: the
/// window's own buttons sit at the top of the sidebar, the version at its
/// foot; the page scrolls on its own when it's taller than the window.
struct SettingsView: View {
    let model: SettingsModel

    /// The page shown, kept in the model: `@State` is a macro in this SDK, and
    /// the Command Line Tools that build MacTools have no plugin for it.
    private var page: SettingsPage { model.page }

    static let sidebarWidth: CGFloat = 206
    static let height: CGFloat = 500
    /// As tall as the title bar with its toolbar, so the window buttons sit
    /// in the middle of it.
    static let headerHeight: CGFloat = 52

    /// From macOS 27.3 the extras are allowed under System & App Protection
    /// Override, no longer Accessibility.
    static let accessName = ProcessInfo.processInfo.isOperatingSystemAtLeast(OperatingSystemVersion(majorVersion: 27, minorVersion: 3, patchVersion: 0))
        ? "System & App Protection Override"
        : "Accessibility"

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Rectangle()
                .fill(Color.primary.opacity(0.08))
                .frame(width: 0.5)
            content
        }
        .font(.system(size: 13))
        .foregroundStyle(Color.primary.opacity(0.92))
        .frame(width: SettingsWindowController.width)
        .frame(minHeight: 0, idealHeight: Self.height, maxHeight: .infinity, alignment: .top)
        .background(PanelStyle.fill)
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 2) {
            // Room for the window's own buttons.
            Color.clear
                .frame(height: Self.headerHeight)

            ForEach(SettingsPage.allCases) { item in
                SidebarItem(page: item, selected: item == page, warning: warns(item)) { model.page = item }
            }
            .padding(.horizontal, 10)

            Spacer(minLength: 0)

            Text("MacTools \(model.version)")
                .font(.system(size: 11))
                .foregroundStyle(Color.primary.opacity(0.4))
                .padding(.horizontal, 20)
                .padding(.bottom, 18)
        }
        .frame(width: Self.sidebarWidth)
        .frame(maxHeight: .infinity, alignment: .top)
        .dragsWindow()
        .background(PanelStyle.sidebar)
    }

    /// An orange dot on a page that needs a permission before it works.
    private func warns(_ page: SettingsPage) -> Bool {
        let s = model.settings
        switch page {
        case .general: return !model.screenRecordingAllowed || model.extrasNeedAccess || model.clipboardNeedsAccess
        case .capture: return false
        case .clipboard: return model.clipboardNeedsAccess
        case .switcher: return model.extrasNeedAccess && (s.windowSwitcher || s.snapHalves)
        case .mouse: return model.extrasNeedAccess && (s.middleClick || s.spaceScroll || s.smoothScroll || s.sideButtons || s.mice.contains(where: \.reverses))
        }
    }

    // MARK: - Pages

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(page.title)
                .font(.system(size: 20, weight: .bold))
                .padding(.horizontal, 26)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: Self.headerHeight)
                .dragsWindow()

            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 20) {
                    pageContent
                }
                .padding(.horizontal, 18)
                .padding(.top, 2)
                .padding(.bottom, 22)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private var pageContent: some View {
        switch page {
        case .general: general
        case .capture: capture
        case .clipboard: clipboard
        case .switcher: switcher
        case .mouse: mouse
        }
    }

    @ViewBuilder
    private var general: some View {
        let model = model
        SettingsSection {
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
            SettingsDivider()
            ExtraToggle(title: "Show menu bar icon", help: "When hidden, open MacTools again to get to Settings.", isOn: model.settings.showMenuBarIcon) { model.setShowMenuBarIcon($0) }
        }

        SettingsSection(title: "Finder") {
            ExtraToggle(title: "Cut and paste files", help: "⌘X a file, then ⌘V where it should go: it moves, as on Windows.", isOn: model.settings.finderCut) { model.setFinderCut($0) }
        }

        SettingsSection(title: "Permissions") {
            PermissionRow(title: "Screen Recording", help: "To see the screen when you capture.", allowed: model.screenRecordingAllowed) {
                model.openScreenRecordingSettings()
            }
            if model.extrasNeedAccess || model.clipboardNeedsAccess {
                SettingsDivider()
                PermissionRow(title: Self.accessName, help: "For pasting from the clipboard history, cutting files, the switcher, middle click and scrolling.", allowed: false) {
                    model.openAccessibilitySettings()
                }
            }
        }
    }

    @ViewBuilder
    private var capture: some View {
        let model = model
        SettingsSection {
            SettingsRow {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Shortcut")
                    SettingsHelp(text: "Needs ⌘, ⌃ or ⌥. Turn off macOS shortcuts it clashes with.")
                }
            } trailing: {
                VStack(alignment: .trailing, spacing: 4) {
                    ShortcutButton(model: model, kind: .capture)
                    if let error = model.error(for: .capture) {
                        Text(error)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Color.red.opacity(0.9))
                            .lineLimit(1)
                    }
                }
            }
        }

        SettingsSection(title: "Selection") {
            SettingsRow {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Frost")
                    SettingsHelp(text: "How frosted the screen around your selection is.")
                }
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
    }

    @ViewBuilder
    private var clipboard: some View {
        let model = model
        let clip = model.settings.clipboard
        if model.clipboardNeedsAccess {
            AccessBanner { model.openAccessibilitySettings() }
        }
        SettingsSection {
            ExtraToggle(title: "Clipboard history", help: "Remembers what you copy. Passwords that apps mark as private are left out.", isOn: clip.enabled) { model.setClipboardEnabled($0) }
            if clip.enabled {
                SettingsDivider()
                SettingsRow {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Shortcut")
                        SettingsHelp(text: "Opens the history on the screen you're working on.")
                    }
                } trailing: {
                    VStack(alignment: .trailing, spacing: 4) {
                        ShortcutButton(model: model, kind: .clipboard)
                        if let error = model.error(for: .clipboard) {
                            Text(error)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(Color.red.opacity(0.9))
                                .lineLimit(1)
                        }
                    }
                }
            }
        }

        if clip.enabled {
            SettingsSection(title: "Pasting", footer: "Type to search; ⌥⌫ deletes a word, ⌘⌫ deletes the item under the mouse. ↩ pastes, ⇧↩ pastes the other way, and a double-click pastes as plain text. Click an item to see all of it; right-click to pin or delete it.") {
                ExtraToggle(title: "Update history after action", help: "Move an item to the top of the history after a copy or paste action.", isOn: clip.moveToTop) { model.setMoveToTop($0) }
                SettingsDivider()
                ExtraToggle(title: "Prefer pasting as plain text", help: "Use the default paste shortcut for plain-text paste actions.", isOn: clip.preferPlainText) { model.setPreferPlainText($0) }
            }

            SettingsSection(title: "History") {
                SettingsRow {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Keep for")
                        SettingsHelp(text: "Older items are deleted.")
                    }
                } trailing: {
                    SettingsSlider(value: clip.keepMonths, range: ClipboardSettings.keepRange, suffix: "", valueWidth: 72, format: { $0 == 1 ? "1 month" : "\($0) months" }) { model.setKeepMonths($0) }
                }
                SettingsDivider()
                SettingsRow {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Clear history")
                        SettingsHelp(text: model.clipboardSummary)
                    }
                } trailing: {
                    Button("Clear…") { model.confirmClear = true }
                        .controlSize(.small)
                        .disabled(model.clipboardCount == 0)
                        .confirmationDialog("Clear the clipboard history?", isPresented: Binding(get: { model.confirmClear }, set: { model.confirmClear = $0 })) {
                            Button("Clear History", role: .destructive) { model.clearClipboardHistory() }
                        } message: {
                            Text("Every item is deleted except the pinned ones.")
                        }
                }
            }
        }
    }

    @ViewBuilder
    private var switcher: some View {
        let model = model
        if warns(.switcher) {
            AccessBanner { model.openAccessibilitySettings() }
        }
        SettingsSection(title: "Switcher") {
            ExtraToggle(title: "⌘Tab shows every window", help: "Windows, not apps. Click one, or let go of ⌘, to switch.", isOn: model.settings.windowSwitcher) { model.setWindowSwitcher($0) }
        }

        SettingsSection(title: "Look") {
            SettingsRow {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Glass")
                    SettingsHelp(text: "As clear as the Liquid Glass slider in System Settings → Appearance makes it.")
                }
            } trailing: {
                Button("Open Appearance") { model.openAppearanceSettings() }
                    .controlSize(.small)
            }
        }

        let keys = model.settings.snapKeys.symbols
        SettingsSection(title: "Snapping", footer: model.settings.snapHalves ? "\(keys)← or \(keys)→ fills that half of the screen; the other arrow, or dragging it away, puts the window back as it was; the same arrow again moves it to the next screen. Windows slide into place as with fn⌃← and fn⌃→." : nil) {
            ExtraToggle(title: "Snap windows to halves", help: "As ⊞← and ⊞→ on Windows.", isOn: model.settings.snapHalves) { model.setSnapHalves($0) }
            if model.settings.snapHalves {
                SettingsDivider()
                SettingsRow {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Shortcut")
                        SettingsHelp(text: "Held with ← or →. ⌥⌘ takes it from apps that switch tabs with it.")
                    }
                } trailing: {
                    Picker("", selection: Binding(get: { model.settings.snapKeys }, set: { model.setSnapKeys($0) })) {
                        ForEach(SnapKeys.allCases, id: \.self) { keys in
                            Text("\(keys.symbols) ← →").tag(keys)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .fixedSize()
                }
                SettingsDivider()
                ExtraToggle(title: "Suggest a window for the other half", help: "The other windows on the screen show in the empty half; click one to fill it.", isOn: model.settings.snapAssist) { model.setSnapAssist($0) }
            }
        }
    }

    @ViewBuilder
    private var mouse: some View {
        let model = model
        if warns(.mouse) {
            AccessBanner { model.openAccessibilitySettings() }
        }
        SettingsSection(title: "Scrolling") {
            ExtraToggle(title: "Smooth scrolling", help: "Each notch of a mouse wheel glides.", isOn: model.settings.smoothScroll) { model.setSmoothScroll($0) }
            if model.settings.smoothScroll {
                SettingsDivider()
                SettingsRow {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Speed")
                        SettingsHelp(text: "How far one notch goes.")
                    }
                } trailing: {
                    SettingsSlider(value: model.settings.scrollSpeed, range: AppSettings.scrollSpeedRange, suffix: "") { model.setScrollSpeed($0) }
                }
            }
            SettingsDivider()
            ExtraToggle(title: "⌃ + scroll switches Spaces", help: "One Space per notch. Follows each mouse's reverse setting below.", isOn: model.settings.spaceScroll) { model.setSpaceScroll($0) }
        }

        let shown = model.settings.mice.filter { !$0.hidden }
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                SectionTitle(text: "Reverse scrolling")
                Spacer(minLength: 0)
                HiddenMiceMenu(model: model)
            }
            SettingsSection(footer: "Each mouse is remembered; with two connected, the newer one counts. A keyboard that shows up here can be hidden from its ··· menu, and shown again from the ··· above. The trackpad keeps macOS's setting.") {
                if shown.isEmpty {
                    SettingsRow {
                        SettingsHelp(text: model.settings.mice.isEmpty ? "Connect a mouse to set it." : "All hidden. Show them again from ··· above.")
                    } trailing: {
                        EmptyView()
                    }
                }
                ForEach(Array(shown.enumerated()), id: \.element.id) { index, mouse in
                    if index > 0 { SettingsDivider() }
                    MouseRow(model: model, mouse: mouse, connected: model.connectedMice.contains(mouse.id))
                }
            }
        }

        SettingsSection(title: "Buttons") {
            ExtraToggle(title: "Side buttons go back and forward", help: "The two thumb buttons, in browsers, Finder and other apps.", isOn: model.settings.sideButtons) { model.setSideButtons($0) }
        }

        SettingsSection(title: "Trackpad") {
            ExtraToggle(title: "Middle click", help: "Three-finger click or tap.", isOn: model.settings.middleClick) { model.setMiddleClick($0) }
        }
    }
}

// MARK: - Parts

struct SidebarItem: View {
    let page: SettingsPage
    let selected: Bool
    let warning: Bool
    let action: @MainActor () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: page.symbol)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(Color.white)  // on the coloured tile in both modes
                    .frame(width: 24, height: 24)
                    .background(RoundedRectangle(cornerRadius: 6.5, style: .continuous).fill(page.tint.gradient))
                Text(page.title)
                    .font(.system(size: 13, weight: selected ? .semibold : .regular))
                    .foregroundStyle(Color.primary.opacity(selected ? 1 : 0.85))
                Spacer(minLength: 0)
                if warning {
                    Circle()
                        .fill(Color.orange)
                        .frame(width: 7, height: 7)
                }
            }
            .padding(.horizontal, 8)
            .frame(height: 36)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(selected ? Color.primary.opacity(0.13) : Color.clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// A permission MacTools needs: a check mark when it's allowed, a button to
/// System Settings when it isn't.
struct PermissionRow: View {
    let title: String
    let help: String
    let allowed: Bool
    let open: @MainActor () -> Void

    var body: some View {
        let open = open
        SettingsRow {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                SettingsHelp(text: help)
            }
        } trailing: {
            if allowed {
                Label("Allowed", systemImage: "checkmark.circle.fill")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.green.opacity(0.9))
            } else {
                Button("Allow…") { open() }
                    .controlSize(.small)
            }
        }
    }
}

/// On a page whose features are on but can't work yet.
struct AccessBanner: View {
    let open: @MainActor () -> Void

    var body: some View {
        let open = open
        HStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 15))
                .foregroundStyle(Color.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text("Needs your permission")
                    .font(.system(size: 13, weight: .semibold))
                SettingsHelp(text: "Allow MacTools in \(SettingsView.accessName).")
            }
            Spacer(minLength: 0)
            Button("Open") { open() }
                .controlSize(.small)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.orange.opacity(0.14)))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.orange.opacity(0.32), lineWidth: 0.5))
    }
}

extension View {
    /// Lets this view's empty space drag the window, also on the click that
    /// brings an inactive window forward. Controls on top keep their clicks.
    /// A borderless panel's own background drag misses the page's scroll
    /// view and anything SwiftUI draws, so the window seemed stuck at times.
    func dragsWindow() -> some View {
        background(
            Color.clear
                .contentShape(Rectangle())
                .gesture(WindowDragGesture())
                .allowsWindowActivationEvents(true)
        )
    }
}

/// A rounded card of rows, with an optional title above and note below.
struct SettingsSection<Content: View>: View {
    var title: String? = nil
    var footer: String? = nil
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            if let title {
                SectionTitle(text: title)
            }
            VStack(spacing: 0) {
                content
            }
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.primary.opacity(0.07)))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.5))
            if let footer {
                SettingsHelp(text: footer)
                    .padding(.horizontal, 8)
            }
        }
    }
}

struct SectionTitle: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(Color.primary.opacity(0.55))
            .padding(.horizontal, 8)
    }
}

/// The ··· by the mouse list's title: shows a hidden device again.
struct HiddenMiceMenu: View {
    let model: SettingsModel

    var body: some View {
        let model = model
        let hidden = model.settings.mice.filter(\.hidden)
        Menu {
            if hidden.isEmpty {
                Text("Nothing hidden")
            } else {
                Section("Hidden") {
                    ForEach(hidden) { mouse in
                        Button("Show \(mouse.name)") { model.setHidden(false, mouse: mouse.id) }
                    }
                }
                if hidden.count > 1 {
                    Divider()
                    Button("Show All") { model.showAllMice() }
                }
            }
        } label: {
            HStack(spacing: 5) {
                if !hidden.isEmpty {
                    Text("\(hidden.count) hidden")
                        .font(.system(size: 11.5))
                }
                Image(systemName: "ellipsis.circle")
            }
            .foregroundStyle(Color.primary.opacity(0.6))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .padding(.horizontal, 8)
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
        .padding(.vertical, 10)
        .frame(minHeight: 44)
    }
}

struct SettingsDivider: View {
    var body: some View {
        Rectangle()
            .fill(Color.primary.opacity(0.08))
            .frame(height: 0.5)
            .padding(.horizontal, 14)
    }
}

struct SettingsHelp: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 11.5))
            .foregroundStyle(Color.primary.opacity(0.5))
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct SettingsSlider: View {
    let value: Int
    let range: ClosedRange<Int>
    let suffix: String
    var valueWidth: CGFloat = 30
    /// Writes the value out in full, in place of number and suffix.
    var format: ((Int) -> String)? = nil
    let onChange: @MainActor (Int) -> Void

    var body: some View {
        let onChange = onChange
        HStack(spacing: 10) {
            Slider(value: Binding(get: { Double(value) }, set: { onChange(Int($0.rounded())) }), in: Double(range.lowerBound)...Double(range.upperBound), step: 1)
                .frame(width: 140)
            Text(format?(value) ?? "\(value)\(suffix)")
                .monospacedDigit()
                .frame(width: valueWidth, alignment: .trailing)
        }
    }
}

struct ShortcutButton: View {
    let model: SettingsModel
    let kind: ShortcutKind

    var body: some View {
        let model = model
        let kind = kind
        let recording = model.recording == kind
        Button {
            model.beginRecording(kind)
        } label: {
            Text(recording ? "Press keys…" : model.shortcut(kind).displayString)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(recording ? Color.white : Color.primary.opacity(0.92))
                .padding(.horizontal, 12)
                .frame(minWidth: 96, minHeight: 28)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(recording ? Color.accentColor : Color.primary.opacity(0.08)))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(recording ? Color.white.opacity(0.25) : Color.primary.opacity(0.14), lineWidth: 1))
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

/// One remembered mouse: reverse its wheel or not; hide it, or forget it while it's away.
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
                HStack(spacing: 5) {
                    Circle()
                        .fill(connected ? Color.green : Color.primary.opacity(0.3))
                        .frame(width: 6, height: 6)
                    SettingsHelp(text: connected ? "Connected" : "Not connected")
                }
            }
        } trailing: {
            HStack(spacing: 10) {
                Toggle("", isOn: Binding(get: { mouse.reverse }, set: { model.setReverse($0, mouse: id) }))
                    .toggleStyle(.switch)
                    .labelsHidden()
                Menu {
                    Button("Hide") { model.setHidden(true, mouse: id) }
                    if !connected {
                        Button("Forget") { model.forgetMouse(id) }
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .foregroundStyle(Color.primary.opacity(0.6))
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
            }
        }
    }
}

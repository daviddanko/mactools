import AppKit
import MacToolsCore
import SwiftUI

@MainActor
public final class PermissionGuideController {
    private let isAllowed: @MainActor () -> Bool
    private let openSettings: @MainActor () -> Void
    private let relaunch: @MainActor () -> Void
    private var window: SettingsPanel?
    private var timer: Timer?
    private var activationObserver: (any NSObjectProtocol)?
    private let log = Log.logger("settings")
    public var othersOpen: @MainActor () -> Bool = { false }

    public var isVisible: Bool {
        window?.isVisible ?? false
    }

    public init(isAllowed: @escaping @MainActor () -> Bool, openSettings: @escaping @MainActor () -> Void, relaunch: @escaping @MainActor () -> Void) {
        self.isAllowed = isAllowed
        self.openSettings = openSettings
        self.relaunch = relaunch
    }

    public func show() {
        let window = window ?? makeWindow()
        self.window = window
        if let visible = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame {
            let size = window.frame.size
            window.setFrameOrigin(CGPoint(x: visible.midX - size.width / 2, y: visible.midY - size.height / 2))
        }
        NSApp.unhide(nil)
        window.level = .floating
        window.orderFrontRegardless()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.isAllowed() else { return }
                self.log.notice("Screen Recording allowed, guide closed")
                self.close()
            }
        }
        log.notice("Screen Recording guide shown")
    }

    public func close() {
        timer?.invalidate()
        timer = nil
        guard let window, window.isVisible else { return }
        window.orderOut(nil)
        window.level = .normal
        if !othersOpen() {
            NSApp.hide(nil)
        }
    }

    private func makeWindow() -> SettingsPanel {
        let view = PermissionGuideView(
            onOpenSettings: { [weak self] in self?.openSettings() },
            onRelaunch: { [weak self] in self?.relaunch() },
            onClose: { [weak self] in self?.close() }
        )
        let window = SettingsWindowController.glassPanel(hosting: NSHostingView(rootView: view), width: PermissionGuideView.width)
        window.onClose = { [weak self] in self?.close() }
        activationObserver = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak window] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            let isOther = app?.processIdentifier != ProcessInfo.processInfo.processIdentifier
            MainActor.assumeIsolated {
                if isOther {
                    window?.level = .normal
                }
            }
        }
        return window
    }
}

struct PermissionGuideView: View {
    static let width: CGFloat = 440
    let onOpenSettings: @MainActor () -> Void
    let onRelaunch: @MainActor () -> Void
    let onClose: @MainActor () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                CloseButton(action: onClose)
                Text("Allow Screen Recording")
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
            }
            .padding(.horizontal, 18)
            .frame(height: 60)
            .dragsWindow()

            SettingsHelp(text: "MacTools needs it to see the screen when you capture. It records nothing in the background and sends nothing anywhere.")
                .padding(.horizontal, 22)
                .padding(.bottom, 14)

            VStack(spacing: 0) {
                GuideStep(number: 1, text: "Open Screen & System Audio Recording in System Settings.") {
                    Button("Open System Settings", action: onOpenSettings)
                        .controlSize(.small)
                }
                SettingsDivider()
                GuideStep(number: 2, text: "Turn on MacTools in the list.") { EmptyView() }
                SettingsDivider()
                GuideStep(number: 3, text: "Choose Quit & Reopen when macOS asks, or relaunch here.") {
                    Button("Relaunch MacTools", action: onRelaunch)
                        .controlSize(.small)
                }
            }
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white.opacity(0.06)))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.white.opacity(0.1), lineWidth: 0.5))
            .padding(.horizontal, 14)
            .padding(.bottom, 18)
        }
        .font(.system(size: 13))
        .foregroundStyle(Color.white.opacity(0.92))
        .frame(width: Self.width, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .background(PanelStyle.fill)
        .environment(\.colorScheme, .dark)
    }
}

struct GuideStep<Trailing: View>: View {
    let number: Int
    let text: String
    @ViewBuilder let trailing: Trailing

    var body: some View {
        SettingsRow {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("\(number)")
                    .font(.system(size: 12, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(Color.white.opacity(0.5))
                Text(text)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } trailing: {
            trailing
        }
    }
}

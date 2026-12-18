import AppKit
import MacToolsCore
import UniformTypeIdentifiers

@MainActor
final class InstallCleanup {
    private let log = Log.logger("install")
    private var then: @MainActor () -> Void = {}

    func run(then: @escaping @MainActor () -> Void = {}) {
        self.then = then
        let bundlePath = Bundle.main.bundleURL.path
        if InstallCheck.isRunningFromImage(bundlePath: bundlePath) {
            schedule { $0.askToMove() }
            return
        }
        let home = Self.realHome()
        guard InstallCheck.isInstalled(bundlePath: bundlePath, home: home) else { return then() }
        let named = Self.volumes()
        guard named.contains(where: { $0.name == InstallCheck.volumeName }) else { return then() }
        let images = Self.imagePaths()
        let volumes = named.map { MountedVolume(url: $0.url, name: $0.name, imageURL: images[$0.url.path]) }
        guard case .cleanUp(let matching) = InstallCheck.action(bundlePath: bundlePath, home: home, volumes: volumes) else { return then() }
        log.notice("Disk image found")
        schedule { $0.offerCleanUp(matching) }
    }

    private func schedule(_ work: @escaping @MainActor (InstallCleanup) -> Void) {
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(600))
            guard let self else { return }
            work(self)
        }
    }

    private func askToMove() {
        let alert = NSAlert()
        alert.messageText = "Move MacTools to Applications first"
        alert.informativeText = "Drag MacTools from its window to Applications, then open it from there. This copy quits now."
        alert.addButton(withTitle: "OK")
        NSApp.activate()
        alert.runModal()
        log.notice("Running from the disk image; quitting")
        NSApp.terminate(nil)
    }

    private func offerCleanUp(_ volumes: [MountedVolume]) {
        let present = volumes.compactMap(\.imageURL).filter { FileManager.default.fileExists(atPath: $0.path) }
        let alert = NSAlert()
        alert.messageText = "MacTools is installed"
        alert.informativeText = present.isEmpty
            ? "Eject the MacTools disk image?"
            : "Eject the MacTools disk image and move the downloaded \(present[0].lastPathComponent) to the Trash? You'll pick the file once to confirm."
        alert.addButton(withTitle: "Clean Up")
        alert.addButton(withTitle: "Not Now")
        NSApp.activate()
        guard alert.runModal() == .alertFirstButtonReturn else {
            log.notice("Cleanup skipped")
            NSApp.hide(nil)
            then()
            return
        }
        for image in present {
            trash(image)
        }
        var ejected = true
        for volume in volumes {
            do {
                try NSWorkspace.shared.unmountAndEjectDevice(at: volume.url)
            } catch {
                ejected = false
                log.error("Cleanup failed: eject")
            }
        }
        if ejected {
            log.notice("Cleaned up")
        }
        NSApp.hide(nil)
        then()
    }

    private func trash(_ image: URL) {
        let panel = NSOpenPanel()
        panel.directoryURL = image.deletingLastPathComponent()
        panel.allowedContentTypes = [.diskImage]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Move to Trash"
        panel.message = "Select \(image.lastPathComponent) and click Move to Trash."
        guard panel.runModal() == .OK, let chosen = panel.url else {
            log.notice("Cleanup: Trash skipped")
            return
        }
        guard chosen.standardizedFileURL == image.standardizedFileURL else {
            log.notice("Cleanup: a different file was chosen; Trash skipped")
            return
        }
        let log = self.log
        Task { @MainActor in
            do {
                _ = try await NSWorkspace.shared.recycle([chosen])
            } catch {
                log.error("Cleanup failed: trash")
            }
        }
    }

    private static func volumes() -> [(url: URL, name: String)] {
        let urls = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: [.volumeNameKey], options: [.skipHiddenVolumes]) ?? []
        return urls.compactMap { url in
            guard let name = try? url.resourceValues(forKeys: [.volumeNameKey]).volumeName else { return nil }
            return (url, name)
        }
    }

    private static func imagePaths() -> [String: URL] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/hdiutil")
        process.arguments = ["info", "-plist"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            return [:]
        }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return process.terminationStatus == 0 ? InstallCheck.imagePaths(hdiutilInfo: data) : [:]
    }

    private static func realHome() -> String {
        guard let entry = getpwuid(getuid()), let dir = entry.pointee.pw_dir else { return NSHomeDirectory() }
        return String(cString: dir)
    }
}

import AppKit
import ApplicationServices
import CoreGraphics

/// Puts a history item back on the pasteboard and presses ⌘V in the app in
/// front. Pressing keys in another app needs the same permission as the
/// extras (Accessibility, or System & App Protection Override from 27.3);
/// without it the item is still on the clipboard to paste by hand.
@MainActor
enum Paster {
    /// The tag MacTools's own event tap lets through (see Gestures' `Synth`).
    static let tag: Int64 = 0x436C_6970
    static let vKey: CGKeyCode = 9

    static var allowed: Bool {
        CGPreflightPostEventAccess() || AXIsProcessTrusted()
    }

    /// Asks macOS for the permission (macOS shows its prompt once at most).
    static func requestAccess() {
        _ = CGRequestPostEventAccess()
    }

    /// `plain` leaves formatting out: only the text goes, and files go as their paths.
    static func write(_ item: ClipItem, plain: Bool, files: (String) -> URL, to pasteboard: NSPasteboard = .general) {
        pasteboard.clearContents()
        switch item.kind {
        case .text:
            let entry = NSPasteboardItem()
            entry.setString(item.text, forType: .string)
            if !plain {
                if let name = item.rtfFile, let data = try? Data(contentsOf: files(name)) { entry.setData(data, forType: .rtf) }
                if let name = item.htmlFile, let data = try? Data(contentsOf: files(name)) { entry.setData(data, forType: .html) }
            }
            pasteboard.writeObjects([entry])
        case .image:
            guard let name = item.imageFile, let png = try? Data(contentsOf: files(name)) else { return }
            let entry = NSPasteboardItem()
            entry.setData(png, forType: .png)
            // TIFF only if an app asks for it: converting a big image takes a
            // moment, and most apps take the PNG.
            let provider = TIFFProvider(png: png)
            TIFFProvider.current = provider
            _ = entry.setDataProvider(provider, forTypes: [.tiff])
            pasteboard.writeObjects([entry])
        case .files:
            if plain {
                pasteboard.setString(item.text, forType: .string)
            } else {
                pasteboard.writeObjects(item.paths.map { URL(fileURLWithPath: $0) as NSURL })
            }
        }
    }

    /// Puts a copy back as it was read.
    static func write(_ copied: Copied, to pasteboard: NSPasteboard) {
        pasteboard.clearContents()
        switch copied.kind {
        case .text:
            let entry = NSPasteboardItem()
            entry.setString(copied.text, forType: .string)
            if let rtf = copied.rtf { entry.setData(rtf, forType: .rtf) }
            if let html = copied.html { entry.setData(html, forType: .html) }
            pasteboard.writeObjects([entry])
        case .image:
            guard let image = copied.image else { return }
            let entry = NSPasteboardItem()
            if image.starts(with: [0x89, 0x50, 0x4E, 0x47]) {
                entry.setData(image, forType: .png)
                let provider = TIFFProvider(png: image)
                TIFFProvider.current = provider
                _ = entry.setDataProvider(provider, forTypes: [.tiff])
            } else {
                entry.setData(image, forType: .tiff)
            }
            pasteboard.writeObjects([entry])
        case .files:
            pasteboard.writeObjects(copied.text.split(separator: "\n").map { URL(fileURLWithPath: String($0)) as NSURL })
        }
    }

    /// ⌘V, as if typed, with only ⌘ held whatever keys are still down.
    static func pressPaste() {
        let source = CGEventSource(stateID: .combinedSessionState)
        guard let down = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: false) else { return }
        for event in [down, up] {
            event.flags = .maskCommand
            event.setIntegerValueField(.eventSourceUserData, value: tag)
            event.post(tap: .cghidEventTap)
        }
    }
}

/// Makes the TIFF of a pasted image when an app asks for one. Kept alive
/// until the next paste replaces it. AppKit may call it on any thread.
final class TIFFProvider: NSObject, NSPasteboardItemDataProvider, @unchecked Sendable {
    nonisolated(unsafe) static var current: TIFFProvider?
    private let png: Data

    init(png: Data) {
        self.png = png
    }

    func pasteboard(_ pasteboard: NSPasteboard?, item: NSPasteboardItem, provideDataForType type: NSPasteboard.PasteboardType) {
        guard type == .tiff, let tiff = NSBitmapImageRep(data: png)?.tiffRepresentation else { return }
        item.setData(tiff, forType: .tiff)
    }
}

/// Where the history opens: on the screen of the window in front, so it
/// shows where you're working; the screen under the mouse if there's none.
@MainActor
enum ActiveScreen {
    static func current() -> NSScreen? {
        frontWindowScreen() ?? mouseScreen() ?? NSScreen.main
    }

    static func mouseScreen() -> NSScreen? {
        let mouse = NSEvent.mouseLocation
        return NSScreen.screens.first { $0.frame.contains(mouse) }
    }

    /// The front app's top window, from the window list (bounds need no
    /// permission). Window list coordinates start at the top left of the
    /// main screen; AppKit's at its bottom left.
    private static func frontWindowScreen() -> NSScreen? {
        guard let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier,
              pid != ProcessInfo.processInfo.processIdentifier,
              let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]],
              let primary = NSScreen.screens.first else { return nil }
        for info in list {
            guard (info[kCGWindowOwnerPID as String] as? Int32) == pid,
                  (info[kCGWindowLayer as String] as? Int) == 0,
                  let dict = info[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: dict as CFDictionary),
                  bounds.width > 50, bounds.height > 50 else { continue }
            let center = CGPoint(x: bounds.midX, y: primary.frame.maxY - bounds.midY)
            if let screen = NSScreen.screens.first(where: { $0.frame.contains(center) }) { return screen }
            // Mostly off screen: the screen it overlaps most.
            let flipped = CGRect(x: bounds.minX, y: primary.frame.maxY - bounds.maxY, width: bounds.width, height: bounds.height)
            return NSScreen.screens.max { area($0.frame.intersection(flipped)) < area($1.frame.intersection(flipped)) }
        }
        return nil
    }

    private static func area(_ r: CGRect) -> CGFloat {
        r.isNull ? 0 : r.width * r.height
    }
}

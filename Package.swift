// swift-tools-version:6.2
import PackageDescription

let package = Package(
    name: "MacTools",
    platforms: [.macOS(.v26)],
    products: [
        .executable(name: "MacTools", targets: ["MacTools"])
    ],
    targets: [
        .target(name: "MacToolsCore"),
        .target(name: "Imaging", dependencies: ["MacToolsCore"]),
        .target(name: "CaptureAPI", dependencies: ["Imaging", "MacToolsCore"]),
        .target(name: "CarbonHotkey", dependencies: ["CaptureAPI", "MacToolsCore"]),
        .target(name: "ScreenCaptureKitCapture", dependencies: ["CaptureAPI", "Imaging", "MacToolsCore"]),
        .target(name: "Overlay", dependencies: ["Imaging", "MacToolsCore"]),
        .target(name: "Annotation", dependencies: ["Imaging"]),
        .target(name: "ToolAPI", dependencies: ["Annotation", "MacToolsCore"]),
        .target(name: "StandardTools", dependencies: ["ToolAPI", "Annotation", "Imaging"]),
        .target(name: "ActionAPI", dependencies: ["Imaging"]),
        .target(name: "Output", dependencies: ["ActionAPI", "Imaging", "MacToolsCore"]),
        .target(name: "Editor", dependencies: ["ToolAPI", "ActionAPI", "Annotation", "Imaging", "MacToolsCore"]),
        .target(name: "PreviewAPI", dependencies: ["MacToolsCore"]),
        .target(name: "NotchPreview", dependencies: ["PreviewAPI", "MacToolsCore"]),
        .target(name: "SettingsWindow", dependencies: ["MacToolsCore"]),
        .target(name: "Gestures", dependencies: ["MacToolsCore"]),
        .target(name: "Clipboard", dependencies: ["Imaging", "MacToolsCore"]),
        .executableTarget(
            name: "MacTools",
            dependencies: ["MacToolsCore", "Imaging", "CaptureAPI", "CarbonHotkey", "ScreenCaptureKitCapture", "Overlay", "Output", "PreviewAPI", "NotchPreview", "Annotation", "ToolAPI", "StandardTools", "ActionAPI", "Editor", "SettingsWindow", "Gestures", "Clipboard"]
        ),
        .testTarget(name: "MacToolsCoreTests", dependencies: ["MacToolsCore"]),
        .testTarget(name: "ImagingTests", dependencies: ["Imaging", "MacToolsCore"]),
        .testTarget(name: "CarbonHotkeyTests", dependencies: ["CarbonHotkey", "CaptureAPI", "MacToolsCore"]),
        .testTarget(name: "OverlayTests", dependencies: ["Overlay"]),
        .testTarget(name: "OutputTests", dependencies: ["Output", "ActionAPI", "Imaging"]),
        .testTarget(name: "AnnotationTests", dependencies: ["Annotation", "Imaging"]),
        .testTarget(name: "ToolsTests", dependencies: ["StandardTools", "ToolAPI", "Annotation"]),
        .testTarget(name: "EditorTests", dependencies: ["Editor", "ActionAPI", "MacToolsCore", "StandardTools", "ToolAPI", "Annotation"]),
        .testTarget(name: "PreviewAPITests", dependencies: ["PreviewAPI"]),
        .testTarget(name: "NotchPreviewTests", dependencies: ["NotchPreview", "PreviewAPI"]),
        .testTarget(name: "SettingsWindowTests", dependencies: ["SettingsWindow", "MacToolsCore"]),
        .testTarget(name: "GesturesTests", dependencies: ["Gestures"]),
        .testTarget(name: "ClipboardTests", dependencies: ["Clipboard", "Imaging", "MacToolsCore"]),
    ]
)

import Foundation
import Testing
@testable import MacToolsCore

@Suite struct InstallCheckTests {
    let image = MountedVolume(url: URL(fileURLWithPath: "/Volumes/MacTools"), name: "MacTools", imageURL: URL(fileURLWithPath: "/Users/x/Downloads/MacTools-0.11.0.dmg"))

    @Test func cleanUpFromApplications() {
        #expect(InstallCheck.action(bundlePath: "/Applications/MacTools.app", home: "/Users/x", volumes: [image]) == .cleanUp([image]))
    }

    @Test func cleanUpFromUserApplications() {
        #expect(InstallCheck.action(bundlePath: "/Users/x/Applications/MacTools.app", home: "/Users/x", volumes: [image]) == .cleanUp([image]))
    }

    @Test func runningFromTheImageAsksToMove() {
        #expect(InstallCheck.action(bundlePath: "/private/var/folders/hr/abc/T/AppTranslocation/79B5/d/MacTools.app", home: "/Users/x", volumes: [image]) == .moveToApplications)
        #expect(InstallCheck.action(bundlePath: "/Volumes/MacTools/MacTools.app", home: "/Users/x", volumes: []) == .moveToApplications)
        #expect(InstallCheck.action(bundlePath: "/Volumes/MacTools 1/MacTools.app", home: "/Users/x", volumes: []) == .moveToApplications)
    }

    @Test func otherDrivesAreNotTheImage() {
        #expect(InstallCheck.action(bundlePath: "/Volumes/Data/Apps/MacTools.app", home: "/Users/x", volumes: []) == .none)
        #expect(InstallCheck.action(bundlePath: "/Volumes/MacToolsX/MacTools.app", home: "/Users/x", volumes: []) == .none)
    }

    @Test func foreignVolumeIsIgnored() {
        let stick = MountedVolume(url: URL(fileURLWithPath: "/Volumes/MacTools"), name: "MacTools", imageURL: nil)
        let other = MountedVolume(url: URL(fileURLWithPath: "/Volumes/Other"), name: "Other", imageURL: URL(fileURLWithPath: "/Users/x/Downloads/Other.dmg"))
        #expect(InstallCheck.action(bundlePath: "/Applications/MacTools.app", home: "/Users/x", volumes: [stick, other]) == .none)
    }

    @Test func allMatchingVolumesAreCleaned() {
        let second = MountedVolume(url: URL(fileURLWithPath: "/Volumes/MacTools 1"), name: "MacTools", imageURL: URL(fileURLWithPath: "/Users/x/Downloads/MacTools-0.10.0.dmg"))
        #expect(InstallCheck.action(bundlePath: "/Applications/MacTools.app", home: "/Users/x", volumes: [image, second]) == .cleanUp([image, second]))
    }

    @Test func elsewhereDoesNothing() {
        #expect(InstallCheck.action(bundlePath: "/Users/x/Desktop/MacTools.app", home: "/Users/x", volumes: [image]) == .none)
        #expect(InstallCheck.action(bundlePath: "/Applications/MacTools.app", home: "/Users/x", volumes: []) == .none)
    }

    @Test func hdiutilInfoMapsMountPoints() throws {
        let info: [String: Any] = ["images": [
            ["image-path": "/Users/x/Downloads/MacTools-0.11.0.dmg", "system-entities": [["dev-entry": "/dev/disk4"], ["dev-entry": "/dev/disk4s1", "mount-point": "/Volumes/MacTools"]]],
            ["image-path": "/Users/x/Other.dmg", "system-entities": [["dev-entry": "/dev/disk5"]]],
        ]]
        let data = try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
        #expect(InstallCheck.imagePaths(hdiutilInfo: data) == ["/Volumes/MacTools": URL(fileURLWithPath: "/Users/x/Downloads/MacTools-0.11.0.dmg")])
        #expect(InstallCheck.imagePaths(hdiutilInfo: Data("nonsense".utf8)).isEmpty)
    }
}

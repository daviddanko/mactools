import Foundation
import Testing
@testable import Output

@Suite struct SaveNameTests {
    @Test func makeUsesLocalTime() throws {
        let zone = try #require(TimeZone(identifier: "Europe/Bratislava"))
        #expect(SaveName.make(date: Date(timeIntervalSince1970: 1_797_494_701), timeZone: zone) == "MacTools 2026-12-17 at 09.05.01")
    }

    @Test func uniqueKeepsAFreeName() {
        let folder = URL(fileURLWithPath: "/tmp/x")
        #expect(SaveName.unique("shot", ext: "png", in: folder, exists: { _ in false }).lastPathComponent == "shot.png")
    }

    @Test func uniqueNumbersATakenName() {
        let folder = URL(fileURLWithPath: "/tmp/x")
        let taken: Set<String> = ["shot.png", "shot 2.png"]
        #expect(SaveName.unique("shot", ext: "png", in: folder, exists: { taken.contains($0.lastPathComponent) }).lastPathComponent == "shot 3.png")
    }
}

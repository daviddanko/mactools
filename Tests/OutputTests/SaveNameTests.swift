import Foundation
import Imaging
import Testing
@testable import Output

@Suite struct SaveNameTests {
    @Test func makeUsesLocalTime() throws {
        let zone = try #require(TimeZone(identifier: "Europe/Bratislava"))
        #expect(SaveName.make(date: Date(timeIntervalSince1970: 1_797_494_701), timeZone: zone) == "MacTools 2026-12-17 at 09.05.01")
    }

    @Test func renamedSwapsOnlyTheExtension() {
        #expect(SaveName.renamed("MacTools 2026-12-17 at 09.05.01.png", to: .jpeg) == "MacTools 2026-12-17 at 09.05.01.jpg")
        #expect(SaveName.renamed("shot.JPEG", to: .png) == "shot.png")
        #expect(SaveName.renamed("shot.jpg", to: .jpeg) == "shot.jpg")
    }

    @Test func renamedAddsAMissingExtension() {
        #expect(SaveName.renamed("notes", to: .jpeg) == "notes.jpg")
        #expect(SaveName.renamed("v1.2", to: .png) == "v1.2.png")
    }
}

import Testing
@testable import MacToolsCore

@Test func readsVersionAndCommit() {
    let info = BuildInfo(infoDictionary: ["CFBundleShortVersionString": "0.1.0", "MacToolsCommit": "abc1234"])
    #expect(info == BuildInfo(version: "0.1.0", commit: "abc1234"))
    #expect(info.displayString == "0.1.0 (abc1234)")
}

@Test func missingDictionaryFallsBack() {
    #expect(BuildInfo(infoDictionary: nil).displayString == "dev (unknown)")
}

@Test func emptyOrWrongTypedValuesFallBack() {
    #expect(BuildInfo(infoDictionary: ["CFBundleShortVersionString": "", "MacToolsCommit": 42]) == BuildInfo(version: "dev", commit: "unknown"))
}

@Test func logSubsystem() {
    #expect(Log.subsystem == "io.github.daviddanko.mactools")
}

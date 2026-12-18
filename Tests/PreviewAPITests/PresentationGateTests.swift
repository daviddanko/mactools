import Testing
@testable import PreviewAPI

@Suite struct PresentationGateTests {
    @Test func staleCallbacksAreDropped() {
        var gate = PresentationGate()
        let first = gate.begin()
        let second = gate.begin()
        #expect(!gate.isCurrent(first))
        #expect(gate.isCurrent(second))
    }

    @Test func endClearsCurrent() {
        var gate = PresentationGate()
        let id = gate.begin()
        gate.end()
        #expect(!gate.isCurrent(id))
    }
}
